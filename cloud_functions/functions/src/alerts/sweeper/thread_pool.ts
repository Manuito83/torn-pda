import * as admin from "firebase-admin";
import { FieldValue, Timestamp } from "firebase-admin/firestore";
import { logger } from "firebase-functions/v2";
import { Worker, parentPort } from "worker_threads";
import type { PassContext, ProfileCheck, ProfileResult } from "../pass";
import type { KeyTracking } from "../../players/key_failures";
import { PassEffects, passEffects, playerHash } from "../effects";
import { apnsProvider } from "../../live_activities/apns";
import type { Subscriber } from "../subscriber";

const TIMESTAMP = "__sweeperTimestamp";
const REMOVE = "__sweeperDelete";
const CLOSE_WAIT_MS = 5000;
const PLAYER_WAIT_MS = 30 * 1000;
const DEATHS_IN_ROW = 3;

interface CheckRequest {
  id: number;
  subscriber: Subscriber;
  effects?: Pick<PassEffects, "who" | "send" | "write" | "uid" | "tracePercent" | "v2Percent"> & { wantsStats: boolean };
  tracking?: { since?: number };
}

interface CheckReply {
  id: number;
  result?: ProfileResult;
  error?: { name: string; message: string };
  sends: Record<string, number>;
  writes: Record<string, number>;
  skips: Record<string, number>;
  updates: [string, Record<string, any>][];
  userStats?: any;
  tracking?: { responses: number; rejected: boolean; deleted: number };
}

interface Thread {
  worker: Worker;
  pending: Map<number, (reply: CheckReply | undefined) => void>;
  // Given up on, may still answer
  late: Map<number, (reply: CheckReply | undefined) => void>;
  // Exit and its last log lines
  done: Promise<unknown>;
  context?: PassContext;
  answered?: boolean;
  retired?: boolean;
}

export function startSweeperApp() {
  admin.initializeApp({ databaseURL: "https://torn-pda-manuito.firebaseio.com" });
}

function isPlain(value: unknown): value is Record<string, any> {
  if (typeof value !== "object" || value === null) return false;
  const proto = Object.getPrototypeOf(value);
  return proto === Object.prototype || proto === null;
}

// Firestore classes lose their prototype between threads
export function encode(value: any): any {
  if (value instanceof Timestamp) return { [TIMESTAMP]: [value.seconds, value.nanoseconds] };
  if (value instanceof FieldValue) {
    if (!value.isEqual(FieldValue.delete())) throw new Error("Unsupported field value");
    return { [REMOVE]: true };
  }
  if (Array.isArray(value)) return value.map(encode);
  if (!isPlain(value)) return value;
  return Object.fromEntries(Object.entries(value).map(([key, inner]) => [key, encode(inner)]));
}

export function decode(value: any): any {
  if (Array.isArray(value)) return value.map(decode);
  if (!isPlain(value)) return value;
  if (TIMESTAMP in value) return new Timestamp(value[TIMESTAMP][0], value[TIMESTAMP][1]);
  if (REMOVE in value) return FieldValue.delete();
  return Object.fromEntries(Object.entries(value).map(([key, inner]) => [key, decode(inner)]));
}

function addCounts(into: Record<string, number>, from: Record<string, number>) {
  for (const [key, count] of Object.entries(from)) into[key] = (into[key] ?? 0) + count;
}

// The main thread keeps pacing and concurrency
export class ThreadPool {
  private threads: (Thread | undefined)[] = [];
  private size = 0;
  private nextId = 0;
  private deathsInRow = 0;
  private broken = false;

  constructor(
    private readonly file: string,
    private readonly inMain: ProfileCheck,
    private readonly workerData?: unknown,
    private readonly playerWaitMs = PLAYER_WAIT_MS
  ) {}

  async startPass(size: number) {
    if (size !== this.size) {
      logger.info(size > 0 ? `Sweeper checks players in ${size} threads` : "Sweeper checks players in the main thread");
    }
    this.size = size;
    this.broken = false;
    this.deathsInRow = 0;
    const extra = this.threads.slice(size);
    this.threads = this.threads.slice(0, size);
    await Promise.all(extra.map((thread) => thread && this.retire(thread)));
  }

  async close() {
    const threads = this.threads;
    this.threads = [];
    this.size = 0;
    await Promise.all(threads.map((thread) => thread && this.retire(thread)));
  }

  readonly check: ProfileCheck = async (subscriber, context, keyTracking, effects) => {
    if (this.broken) return this.inMain(subscriber, context, keyTracking, effects);
    const thread = this.pick();
    if (thread.context !== context) {
      thread.worker.postMessage({ context: encode({ ...context, apns: undefined }) });
      thread.context = context;
    }
    const id = this.nextId++;
    const request: CheckRequest = {
      id,
      subscriber: encode(subscriber),
      effects: effects && {
        who: effects.who,
        send: effects.send,
        write: effects.write,
        uid: effects.uid,
        tracePercent: effects.tracePercent,
        v2Percent: effects.v2Percent,
        wantsStats: effects.onStats !== undefined,
      },
      tracking: keyTracking && { since: keyTracking.failingSince.get(subscriber.uid) },
    };
    const answer = new Promise<CheckReply | undefined>((resolve, reject) => {
      thread.pending.set(id, resolve);
      try {
        thread.worker.postMessage(request);
      } catch (e) {
        thread.pending.delete(id);
        reject(e);
      }
    });
    const running = effects?.running;
    const startedMs = Date.now();
    running?.set(subscriber.uid, startedMs);
    const release = () => {
      if (running?.get(subscriber.uid) === startedMs) running.delete(subscriber.uid);
    };
    let gaveUp = false;
    let timer: NodeJS.Timeout | undefined;
    const slow = new Promise<undefined>((resolve) => {
      timer = setTimeout(() => {
        thread.pending.delete(id);
        gaveUp = true;
        // Thread may still send
        thread.late.set(id, (lateReply) => {
          try {
            for (const [uid, updates] of lateReply?.updates ?? []) effects?.onPlayerUpdate?.(uid, decode(updates));
          } finally {
            release();
          }
        });
        logger.warn(`Sweeper player ${playerHash(subscriber.uid)} got no answer in ${this.playerWaitMs / 1000}s`);
        resolve(undefined);
      }, this.playerWaitMs);
    });
    try {
      const reply = await Promise.race([answer, slow]).finally(() => clearTimeout(timer));
      if (!reply) return { tornError: { error: "sweeper thread failed" }, ipBlock: false };

      if (effects) {
        addCounts(effects.sends, reply.sends);
        addCounts(effects.writes, reply.writes);
        addCounts(effects.skips, reply.skips);
        for (const [uid, updates] of reply.updates) effects.onPlayerUpdate?.(uid, decode(updates));
        if (reply.userStats) effects.onStats?.(reply.userStats);
      }
      if (keyTracking && reply.tracking) {
        keyTracking.responses += reply.tracking.responses;
        keyTracking.deleted += reply.tracking.deleted;
        if (reply.tracking.rejected) keyTracking.rejected.push(subscriber);
      }
      if (reply.error) throw Object.assign(new Error(reply.error.message), { name: reply.error.name });
      return reply.result;
    } finally {
      if (!gaveUp) release();
    }
  };

  private pick(): Thread {
    if (this.size === 0) throw new Error("No sweeper threads");
    let best = 0;
    for (let i = 1; i < this.size; i++) {
      if ((this.threads[i]?.pending.size ?? 0) < (this.threads[best]?.pending.size ?? 0)) best = i;
    }
    return this.threads[best] ?? this.start(best);
  }

  private start(index: number): Thread {
    const worker = new Worker(this.file, { workerData: this.workerData });
    const ended = (stream: NodeJS.EventEmitter) => new Promise((resolve) => stream.once("end", resolve));
    const exited = new Promise((resolve) => worker.once("exit", resolve));
    const thread: Thread = { worker, pending: new Map(), late: new Map(), done: Promise.all([exited, ended(worker.stdout), ended(worker.stderr)]) };
    this.threads[index] = thread;
    let gone = false;
    const lost = (why: string) => {
      if (gone) return;
      gone = true;
      if (this.threads[index] === thread) this.threads[index] = undefined;
      if (!thread.retired && !this.broken && (!thread.answered || ++this.deathsInRow >= DEATHS_IN_ROW)) {
        this.broken = true;
        logger.error(`Sweeper threads failing (${why}), the rest of the pass runs in the main thread`);
      }
      if (!thread.retired || thread.pending.size > 0) {
        const lostCount = thread.pending.size;
        logger.warn(
          `Sweeper thread ${index + 1} stopped (${why}): ${lostCount} ${lostCount === 1 ? "player" : "players"} counted as errors` +
          (this.broken ? "" : ", a new thread starts with the next player")
        );
      }
      for (const resolve of [...thread.pending.values(), ...thread.late.values()]) resolve(undefined);
      thread.pending.clear();
      thread.late.clear();
    };
    worker.on("message", (reply: CheckReply) => {
      thread.answered = true;
      this.deathsInRow = 0;
      const resolve = thread.pending.get(reply.id) ?? thread.late.get(reply.id);
      thread.pending.delete(reply.id);
      thread.late.delete(reply.id);
      resolve?.(reply);
    });
    worker.once("error", (e) => lost(`${e}`));
    worker.once("exit", (code) => lost(`exit ${code}`));
    return thread;
  }

  // Lets the thread flush its log lines
  private async retire(thread: Thread) {
    thread.retired = true;
    thread.worker.postMessage({ close: true });
    let timer: NodeJS.Timeout | undefined;
    const late = new Promise<boolean>((resolve) => (timer = setTimeout(() => resolve(true), CLOSE_WAIT_MS)));
    const tooLate = await Promise.race([thread.done.then(() => false), late]);
    clearTimeout(timer);
    if (tooLate) await thread.worker.terminate();
  }
}

// Runs inside each thread
export function serveChecks(check: ProfileCheck) {
  let context: PassContext;
  // One per thread, reused across passes
  let apns: PassContext["apns"];
  const flushed = (stream: NodeJS.WriteStream) => new Promise((resolve) => stream.write("", resolve));
  parentPort?.on("message", async (message: CheckRequest | { context: PassContext } | { close: true }) => {
    if ("close" in message) {
      apns?.shutdown();
      await Promise.all([flushed(process.stdout), flushed(process.stderr)]);
      process.exit(0);
    }
    if ("context" in message) {
      apns ??= apnsProvider();
      context = { ...decode(message.context), apns };
      return;
    }
    const { id, effects, tracking } = message;
    const subscriber = decode(message.subscriber);
    const updates: CheckReply["updates"] = [];
    const reply: CheckReply = { id, sends: {}, writes: {}, skips: {}, updates };
    const theirEffects = effects && {
      ...passEffects(
        effects.who,
        effects.send,
        effects.write,
        (uid, playerUpdates) => updates.push([uid, encode(playerUpdates)]),
        effects.tracePercent,
        effects.v2Percent
      ),
      uid: effects.uid,
      onStats: effects.wantsStats ? (userStats: any): void => void (reply.userStats = userStats) : undefined,
    };
    const keyTracking: KeyTracking | undefined = tracking && {
      failingSince: new Map(tracking.since === undefined ? [] : [[subscriber.uid, tracking.since]]),
      responses: 0,
      rejected: [],
      deleted: 0,
    };
    try {
      reply.result = await check(subscriber, context, keyTracking, theirEffects);
    } catch (e) {
      reply.error = e instanceof Error ? { name: e.name, message: e.message } : { name: "Error", message: `${e}` };
    }
    reply.sends = theirEffects?.sends ?? {};
    reply.writes = theirEffects?.writes ?? {};
    reply.skips = theirEffects?.skips ?? {};
    if (keyTracking) {
      reply.tracking = { responses: keyTracking.responses, rejected: keyTracking.rejected.length > 0, deleted: keyTracking.deleted };
    }
    parentPort?.postMessage(reply);
  });
}
