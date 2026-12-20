import { test } from "node:test";
import * as assert from "node:assert/strict";
import { generateKeyPairSync } from "crypto";
import { join } from "path";
import { Timestamp } from "firebase-admin/firestore";
import { ProfileCheck, SubscriberQuery, sweepGroups } from "../../../src/alerts/pass";
import { PassEffects, mayAct, passEffects } from "../../../src/alerts/effects";
import { ControlSource, SweeperControl, controlFrom } from "../../../src/alerts/sweeper/control";
import { Sweeper } from "../../../src/alerts/sweeper/loop";
import { Listen, SubscriberStore } from "../../../src/alerts/sweeper/store";
import { ThreadPool } from "../../../src/alerts/sweeper/thread_pool";

// Threads open their own APNs provider
const apnsTestKey = generateKeyPairSync("ec", { namedCurve: "prime256v1" }).privateKey;
process.env.APNS_KEY = JSON.stringify({
  privateKey: apnsTestKey.export({ type: "pkcs8", format: "pem" }),
  keyId: "test",
  teamId: "test",
  bundleId: "test",
});

const PLAYERS = 60;

interface Options {
  players?: number;
  latencyMs?: number;
  concurrency?: number;
  crash?: string;
  hang?: string;
  late?: string;
  playerWaitMs?: number;
  failAtStart?: boolean;
  onCheck?: (count: number, control: { current: SweeperControl }) => void;
}

async function shadowPass(options: Options = {}) {
  const players = options.players ?? PLAYERS;
  const shared = new Int32Array(new SharedArrayBuffer(4 * (2 + 2 * players)));
  let mainChecks = 0;
  const inMain: ProfileCheck = async (subscriber, _context, _keyTracking, effects) => {
    mainChecks++;
    mayAct(effects, "send", "Alerts energy");
    effects?.onPlayerUpdate?.(subscriber.uid, { energyLastCheckFull: true });
    return undefined;
  };
  const pool = new ThreadPool(
    join(__dirname, "fake_thread.js"),
    inMain,
    {
      shared: shared.buffer,
      players,
      latencyMs: options.latencyMs ?? 5,
      lateMs: 6000,
      failAtStart: options.failAtStart,
    },
    options.playerWaitMs
  );
  const control = { current: controlFrom({ owner: "functions", threads: 3, concurrency: options.concurrency ?? 7 }) as SweeperControl };
  const source: ControlSource = { current: () => control.current, changed: () => new Promise(() => undefined), back: async () => undefined };
  let next: Parameters<Listen>[1] = () => undefined;
  const listen: Listen = (_query, onChanges) => {
    next = onChanges;
    return () => undefined;
  };
  const queries: SubscriberQuery[] = [{ label: "iOS", query: () => null as any }];
  const store = new SubscriberStore(queries, listen, () => 0, () => true);
  store.heal();
  next(Array.from({ length: players }, (_, i) => ({
    type: "added",
    id: `p${i}`,
    data: { mark: Timestamp.fromMillis(1795000000000), knownEvents: [1], crash: `p${i}` === options.crash, hang: `p${i}` === options.hang, late: `p${i}` === options.late },
  })));

  const lines: string[] = [];
  const writes = [process.stdout, process.stderr].map((stream) => {
    const write = stream.write;
    stream.write = ((chunk: any, ...rest: any[]) => {
      lines.push(...String(chunk).split("\n").filter((line) => line.length > 0));
      return write.call(stream, chunk, ...rest);
    }) as typeof stream.write;
    return () => (stream.write = write);
  });

  let t = 0;
  let checks = 0;
  const outcome = { tornErrors: {} as Record<string, number>, effects: undefined as PassEffects | undefined };
  const sweeper = new Sweeper({
    holder: "a",
    clock: { now: () => t, sleep: async (ms) => void (t += ms) },
    control: source,
    lease: { claim: async () => ({ claim: "taken" as const, control: control.current }), release: async () => undefined },
    store,
    pass: async (groups, run, effects, passControl) => {
      await pool.startPass(passControl.threads);
      const check: ProfileCheck = (...args) => {
        options.onCheck?.(++checks, control);
        return pool.check(...args);
      };
      const { tornErrors } = await sweepGroups(groups, { stockMarket: {}, foreignStocks: {} }, run, effects, undefined, check);
      outcome.tornErrors = tornErrors;
      outcome.effects = effects;
      return { tornErrors };
    },
  });
  await sweeper.tick();
  const runningAfterPass = [...sweeper.running.keys()];
  for (let i = 0; options.late && i < 100 && sweeper.running.size > 0; i++) await new Promise((resolve) => setTimeout(resolve, 50));
  const runningAtEnd = [...sweeper.running.keys()];
  await pool.close();
  writes.forEach((restore) => restore());

  const checked = Array.from(shared.slice(2, 2 + players));
  const threads = new Set(Array.from(shared.slice(2 + players)).filter((id) => id > 0));
  const copy = store.groups().flatMap((g) => g.subscribers);
  const count = (text: string) => lines.filter((line) => line.includes(text)).length;
  return { ...outcome, inFlight: shared[0], mostInFlight: shared[1], checked, threads, copy, mainChecks, count, runningAfterPass, runningAtEnd };
}

test("three threads check each player once within the concurrency", async () => {
  const pass = await shadowPass({ latencyMs: 100 });
  assert.deepEqual(pass.checked, Array(PLAYERS).fill(1));
  assert.equal(pass.threads.size, 3);
  assert.equal(pass.mostInFlight, 7);
  assert.equal(pass.effects?.sends["Alerts energy"], PLAYERS);
  assert.equal(pass.effects?.writes["players"], PLAYERS);
  assert.ok(pass.copy.every((s) => s.energyLastCheckFull === true && !("knownEvents" in s)));
});

test("closing waits for the last log lines of every thread", async () => {
  for (let round = 0; round < 5; round++) {
    const pass = await shadowPass({ players: 300, latencyMs: 0, concurrency: 300 });
    assert.equal(pass.count("Alert sent: sweeper"), 300);
  }
});

test("a mode change mid pass stops every thread and waits for the calls in flight", async () => {
  const pass = await shadowPass({
    onCheck: (count, control) => {
      if (count === 20) control.current = { ...control.current, owner: "sweeper" };
    },
  });
  assert.equal(pass.checked.reduce((sum, n) => sum + n, 0), 20);
  assert.equal(pass.inFlight, 0);
  assert.equal(pass.copy.filter((s) => s.energyLastCheckFull === true).length, 20);
});

test("a thread that dies counts its players as errors and starts again", async () => {
  const pass = await shadowPass({ crash: "p40" });
  const failed = pass.tornErrors["sweeper thread failed"] ?? 0;
  const updated = pass.copy.filter((s) => s.energyLastCheckFull === true);
  assert.ok(failed >= 1 && failed <= 7, `${failed} failed`);
  assert.equal(updated.length + failed, PLAYERS);
  assert.ok(pass.checked.every((n) => n <= 1));
  assert.ok(!updated.some((s) => s.uid === "p40"));
  assert.ok(pass.threads.size > 3);
  assert.equal(pass.mainChecks, 0);
});

test("a player that never answers is dropped without stopping the thread", async () => {
  const pass = await shadowPass({ hang: "p10", playerWaitMs: 4000 });
  const updated = pass.copy.filter((s) => s.energyLastCheckFull === true);
  assert.equal(pass.tornErrors["sweeper thread failed"], 1);
  assert.equal(updated.length, PLAYERS - 1);
  assert.ok(!updated.some((s) => s.uid === "p10"));
  assert.equal(pass.threads.size, 3);
  assert.equal(pass.count("counted as errors"), 0);
});

test("a player given up on stays running until its thread answers", async () => {
  const pass = await shadowPass({ late: "p10", playerWaitMs: 4000 });
  assert.equal(pass.tornErrors["sweeper thread failed"], 1);
  assert.deepEqual(pass.runningAfterPass, ["p10"]);
  assert.deepEqual(pass.runningAtEnd, []);
  assert.ok(pass.copy.find((s) => s.uid === "p10")?.energyLastCheckFull === true);
});

test("a late answer of an old call does not free the new call", async () => {
  const shared = new Int32Array(new SharedArrayBuffer(4 * (2 + 2 * PLAYERS)));
  const pool = new ThreadPool(
    join(__dirname, "fake_thread.js"),
    async () => undefined,
    { shared: shared.buffer, players: PLAYERS, latencyMs: 5, lateMs: 800 },
    300
  );
  const running = new Map<string, number>();
  const effects: PassEffects = { ...passEffects("sweeper", false, false), running };
  const context = { stockMarket: {}, foreignStocks: {} } as any;
  const subscriber = { uid: "p10", late: true } as any;
  const sleep = (ms: number) => new Promise((resolve) => setTimeout(resolve, ms));
  try {
    await pool.startPass(1);
    const startMs = Date.now();
    await pool.check(subscriber, context, undefined, effects);
    const firstStart = running.get("p10");
    await pool.check(subscriber, context, undefined, effects);
    const secondStart = running.get("p10");
    assert.ok(firstStart !== undefined && secondStart !== undefined && secondStart > firstStart);

    await sleep(startMs + 900 - Date.now());
    assert.equal(running.get("p10"), secondStart);
    for (let i = 0; i < 40 && running.size > 0; i++) await sleep(50);
    assert.equal(running.size, 0);
  } finally {
    await pool.close();
  }
});

test("Torn's answer comes back from the thread", async () => {
  const shared = new Int32Array(new SharedArrayBuffer(4 * (2 + 2 * PLAYERS)));
  const pool = new ThreadPool(
    join(__dirname, "fake_thread.js"),
    async () => undefined,
    { shared: shared.buffer, players: PLAYERS, latencyMs: 0 }
  );
  const answers: any[] = [];
  const effects: PassEffects = { ...passEffects("sweeper", false, false), onStats: (stats) => answers.push(stats) };
  try {
    await pool.startPass(1);
    await pool.check({ uid: "p10" } as any, { stockMarket: {}, foreignStocks: {} } as any, undefined, effects);
    assert.deepEqual(answers, [{ player_id: 10 }]);
  } finally {
    await pool.close();
  }
});

test("a normal pass in threads leaves nobody running", async () => {
  const pass = await shadowPass();
  assert.deepEqual(pass.runningAfterPass, []);
});

test("threads that cannot start leave the rest of the pass to the main thread", async () => {
  const pass = await shadowPass({ failAtStart: true });
  const failed = pass.tornErrors["sweeper thread failed"] ?? 0;
  assert.ok(failed >= 1 && failed <= 7, `${failed} failed`);
  assert.equal(pass.mainChecks + failed, PLAYERS);
  assert.equal(pass.count("the rest of the pass runs in the main thread"), 1);
  assert.ok(pass.count("counted as errors") <= 3);
});
