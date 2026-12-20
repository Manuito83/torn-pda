import { logger } from "firebase-functions/v2";
import type { RunCalls, SweepGroup } from "../pass";
import { PassEffects, countsLine, passEffects, tornErrorsLine } from "../effects";
import { ControlSource, DEFAULT_INTERVAL_S, LeaseStore, SweeperControl, leaseUntil } from "./control";
import { SubscriberStore } from "./store";
import { inTime } from "../../shared/helpers";

const OWNER_WAIT_MS = 2 * 60 * 1000;
const IDLE_MS = 30 * 1000;
const LEASE_MARGIN_MS = 10 * 1000;
// Leaves room for the slowest calls
const SPREAD_SHARE = 0.75;
const DRAIN_MS = 30 * 1000;
const DRAIN_SHARE = 0.6;
const WAITING_LOG_MS = 10 * 1000;
const RUNNING_WAIT_MS = 30 * 1000;
const RUNNING_POLL_MS = 500;
const RUNNING_MAX_MS = 5 * 60 * 1000;
const STOP_BUDGET_MS = 35 * 1000;
const SLOW_PASSES_TO_BACK = 2;

export interface Clock {
  now(): number;
  sleep(ms: number): Promise<void>;
}

export const systemClock: Clock = {
  now: () => Date.now(),
  sleep: (ms) => new Promise((resolve) => setTimeout(resolve, ms)),
};

export function spreadWindowMs(intervalMs: number, maxPassRatio: number): number {
  return intervalMs * maxPassRatio * SPREAD_SHARE;
}

export function drainWindowMs(intervalMs: number, maxPassRatio: number): number {
  const slackMs = intervalMs * maxPassRatio - spreadWindowMs(intervalMs, maxPassRatio);
  return Math.max(0, Math.min(DRAIN_MS, DRAIN_SHARE * slackMs));
}

// Even starts, at most concurrency in flight
export function paced(
  windowMs: number,
  concurrency: number,
  clock: Clock,
  keepGoing: () => boolean,
  drainMs: number,
  latestMs: () => number = () => Infinity
): RunCalls {
  return async (calls) => {
    const gapMs = calls.length > 0 ? windowMs / calls.length : 0;
    const startMs = clock.now();
    const inFlight = new Map<Promise<void>, number>();
    const oldestS = () => Math.round((clock.now() - Math.min(...inFlight.values())) / 1000);
    let cut = false;
    for (let i = 0; i < calls.length; i++) {
      const waitMs = startMs + i * gapMs - clock.now();
      if (waitMs > 0) await clock.sleep(waitMs);
      while (inFlight.size >= concurrency) await Promise.race(inFlight.keys());
      if (!keepGoing()) {
        logger.warn(`Sweeper pass cut short: ${calls.length - i} of ${calls.length} players not checked`);
        cut = true;
        break;
      }
      const call: Promise<void> = Promise.resolve()
        .then(calls[i])
        .catch((e) => logger.warn(`Sweeper call failed: ${e}`))
        .finally(() => inFlight.delete(call));
      inFlight.set(call, clock.now());
    }
    const deadlineMs = (cut ? clock.now() : Math.max(startMs + windowMs, clock.now())) + drainMs;
    while (inFlight.size > 0) {
      const leftMs = Math.min(deadlineMs, latestMs()) - clock.now();
      if (leftMs <= 0) {
        logger.warn(`Sweeper pass closed with ${inFlight.size} players still running, oldest ${oldestS()}s`);
        return;
      }
      await inTime(Promise.all(inFlight.keys()), Math.min(leftMs, WAITING_LOG_MS), "waiting").catch(() => {
        if (inFlight.size > 0 && leftMs > WAITING_LOG_MS) {
          logger.info(`Sweeper waiting on ${inFlight.size} players, oldest ${oldestS()}s`);
        }
      });
    }
  };
}

export interface SweeperDeps {
  holder: string;
  clock: Clock;
  control: ControlSource;
  lease: LeaseStore;
  store: Pick<SubscriberStore, "heal" | "problem" | "groups" | "apply">;
  pass: (
    groups: SweepGroup[],
    run: RunCalls,
    effects: PassEffects,
    control: SweeperControl
  ) => Promise<{ tornErrors: Record<string, number> }>;
}

interface Rest {
  fromMs: number;
  intervalMs?: number;
}

function isShadow(control: SweeperControl): boolean {
  return control.owner === "functions" && !control.send && !control.write;
}

// Undefined when the sweeper sends for real
function notLive(control: SweeperControl): string | undefined {
  if (control.owner === "functions") return "functions own the pass";
  if (!control.send || !control.write) return "send or write is off, functions keep the pass";
  return undefined;
}

export function liveWait(control: SweeperControl, nowMs: number, heldSinceMs: number, ownerSeenMs: number): string | undefined {
  // Functions may still be mid pass
  if (nowMs - (control.owner_since || ownerSeenMs) < OWNER_WAIT_MS) return "owner changed less than 2 min ago, waiting";
  if (nowMs - heldSinceMs < OWNER_WAIT_MS) return "lease taken less than 2 min ago, waiting";
  return undefined;
}

function sameMode(a: SweeperControl, b: SweeperControl): boolean {
  return a.owner === b.owner && a.send === b.send && a.write === b.write;
}

function backReason(
  control: SweeperControl, tornErrors: Record<string, number>, passMs: number, slowPasses: number
): string | undefined {
  if (!control.auto_back || control.interval_s >= DEFAULT_INTERVAL_S) return undefined;
  const ipBlocks = tornErrors["8"] ?? 0;
  const rateLimits = tornErrors["5"] ?? 0;
  if (ipBlocks > control.max_ip_blocks) {
    return `${ipBlocks} IP blocks (code 8) in one pass at ${control.interval_s}s`;
  }
  if (rateLimits > control.max_rate_limits) {
    return `${rateLimits} rate limits (code 5) in one pass at ${control.interval_s}s`;
  }
  if (slowPasses >= SLOW_PASSES_TO_BACK) {
    return `pass took ${Math.round(passMs / 1000)}s of a ${control.interval_s}s interval, ${slowPasses} slow passes in a row`;
  }
  return undefined;
}

export function passSummary(groups: SweepGroup[], effects: PassEffects, passMs: number, rssBytes: number): string {
  const total = groups.reduce((sum, group) => sum + group.subscribers.length, 0);
  const players = groups.map((group) => `${group.label} ${group.subscribers.length}`).join(", ");
  return (
    `Sweeper pass (${effects.send ? "live" : "shadow"}): ${total} players (${players}), ` +
    `${effects.send ? "sent" : "would send"} ${countsLine(effects.sends)}, ` +
    `${effects.write ? "wrote" : "would write"} ${countsLine(effects.writes)}, ` +
    (effects.v2Percent > 0 ? `v2 skipped ${countsLine(effects.skips)}, ` : "") +
    `${(passMs / 1000).toFixed(1)}s, rss ${Math.round(rssBytes / 1048576)} MB` +
    (effects.write ? "" : " (LA and widget counts run high without RTDB writes)")
  );
}

export class Sweeper {
  private heldSinceMs = 0;
  private ownerSeenMs = 0;
  private stopping = false;
  private lastNote = "";
  private stopByMs = Infinity;
  private slowPasses = 0;
  private lastSlowMs = -Infinity;
  readonly running = new Map<string, number>();
  private wakeStop: () => void = () => undefined;
  private readonly stopped = new Promise<void>((resolve) => (this.wakeStop = resolve));

  constructor(private readonly deps: SweeperDeps) {}

  async run() {
    while (!this.stopping) {
      let rest: Rest;
      try {
        rest = await this.tick();
      } catch (e) {
        logger.error(`Sweeper tick failed: ${e}`);
        await this.releaseLease();
        rest = { fromMs: this.deps.clock.now(), intervalMs: IDLE_MS };
      }
      await this.rest(rest);
    }
    await this.releaseLease();
  }

  stop() {
    this.stopByMs = Math.min(this.stopByMs, this.deps.clock.now() + STOP_BUDGET_MS);
    this.stopping = true;
    this.wakeStop();
  }

  async tick(): Promise<Rest> {
    const { clock, store, holder } = this.deps;
    const startMs = clock.now();
    const idle = { fromMs: startMs, intervalMs: IDLE_MS };

    store.heal();
    const problem = store.problem();
    if (problem) {
      this.note(`Sweeper not sweeping: ${problem}`);
      await this.releaseLease();
      return idle;
    }
    const wanted = this.deps.control.current();
    this.seeOwner(wanted, startMs);
    if (isShadow(wanted)) {
      await this.releaseLease();
      return this.sweep(wanted, startMs, false);
    }
    const refusal = notLive(wanted);
    if (refusal) {
      this.note(`Sweeper idle: ${refusal}`);
      await this.releaseLease();
      return idle;
    }

    const { claim, control } = await this.deps.lease.claim(holder, startMs);
    if (claim === "busy") {
      this.heldSinceMs = 0;
      this.note("Sweeper idle: another sweeper holds the lease");
      return idle;
    }
    if (claim === "taken" || this.heldSinceMs === 0) this.heldSinceMs = startMs;
    this.seeOwner(control, startMs);
    const stop = notLive(control);
    if (stop) {
      this.note(`Sweeper idle: ${stop}`);
      await this.releaseLease();
      return idle;
    }
    const wait = liveWait(control, startMs, this.heldSinceMs, this.ownerSeenMs);
    if (wait) {
      this.note(`Sweeper idle: ${wait}`);
      return idle;
    }
    return this.sweep(control, startMs, true);
  }

  private async sweep(control: SweeperControl, startMs: number, live: boolean): Promise<Rest> {
    const { clock, store } = this.deps;
    this.lastNote = "";
    const intervalMs = control.interval_s * 1000;
    const leaseEndMs = live ? leaseUntil(startMs, control) : Infinity;
    const effects = passEffects(
      "sweeper", live, live, (uid, updates) => store.apply(uid, updates), control.trace_percent, control.v2_percent
    );
    effects.running = this.running;
    let skipped = 0;
    let again = 0;
    const groups = store.groups().map((group) => {
      const subscribers = group.subscribers.filter((subscriber) => {
        const sinceMs = this.running.get(subscriber.uid);
        if (sinceMs === undefined) return true;
        if (startMs - sinceMs < RUNNING_MAX_MS) return false;
        again++;
        return true;
      });
      skipped += group.subscribers.length - subscribers.length;
      return { ...group, subscribers };
    });
    if (skipped > 0) logger.warn(`Sweeper skipped ${skipped} players still running from the last pass`);
    if (again > 0) logger.warn(`Sweeper checks ${again} players again, running for over ${RUNNING_MAX_MS / 60000} min`);
    const windowMs = spreadWindowMs(intervalMs, control.max_pass_ratio);
    const drainMs = drainWindowMs(intervalMs, control.max_pass_ratio);
    const run = paced(
      windowMs,
      control.concurrency,
      clock,
      () =>
        !this.stopping &&
        store.problem() === undefined &&
        sameMode(this.deps.control.current(), control) &&
        clock.now() < leaseEndMs - LEASE_MARGIN_MS - drainMs,
      drainMs,
      () => Math.min(leaseEndMs - LEASE_MARGIN_MS, this.stopByMs)
    );
    const { tornErrors } = await this.deps.pass(groups, run, effects, control);

    const passMs = clock.now() - startMs;
    logger.info(passSummary(groups, effects, passMs, process.memoryUsage().rss));
    logger.info(tornErrorsLine("Sweeper", tornErrors));

    const problem = store.problem();
    if (problem) {
      this.note(`Sweeper not sweeping: ${problem}`);
      await this.releaseLease();
      return { fromMs: clock.now(), intervalMs: IDLE_MS };
    }
    if (!sameMode(this.deps.control.current(), control)) {
      await this.releaseLease();
      return { fromMs: clock.now(), intervalMs: 0 };
    }

    const canBack = control.auto_back && control.interval_s < DEFAULT_INTERVAL_S;
    const slow = canBack && passMs > intervalMs * control.max_pass_ratio;
    const inARow = startMs - this.lastSlowMs <= 2 * intervalMs;
    this.slowPasses = slow ? (inARow ? this.slowPasses + 1 : 1) : 0;
    if (slow) this.lastSlowMs = startMs;
    const reason = backReason(control, tornErrors, passMs, this.slowPasses);
    if (reason) {
      logger.warn(`Sweeper back to ${DEFAULT_INTERVAL_S}s: ${reason}`);
      try {
        await this.deps.control.back(reason);
        this.slowPasses = 0;
      } catch (e) {
        logger.error(`Sweeper could not write back_reason: ${e}`);
      }
    } else if (passMs > intervalMs) {
      logger.warn(`Sweeper pass took ${(passMs / 1000).toFixed(1)}s, longer than the ${control.interval_s}s interval: next pass starts now`);
    }
    if (live) await this.renewLease(reason ? DEFAULT_INTERVAL_S : 0);
    return reason ? { fromMs: startMs, intervalMs: DEFAULT_INTERVAL_S * 1000 } : { fromMs: startMs };
  }

  // Mode changes end the rest early
  private async rest({ fromMs, intervalMs }: Rest) {
    const { clock, control } = this.deps;
    const atStart = control.current();
    let leaseInterval = atStart.interval_s;
    while (!this.stopping) {
      const current = control.current();
      if (!sameMode(current, atStart)) return;
      if (this.heldSinceMs > 0 && current.interval_s !== leaseInterval) {
        leaseInterval = current.interval_s;
        await this.renewLease((intervalMs ?? 0) / 1000);
      }
      const waitMs = fromMs + (intervalMs ?? current.interval_s * 1000) - clock.now();
      if (waitMs <= 0) return;
      await Promise.race([clock.sleep(waitMs), control.changed(), this.stopped]);
    }
  }

  private seeOwner(control: SweeperControl, nowMs: number) {
    if (control.owner !== "sweeper") this.ownerSeenMs = 0;
    else if (this.ownerSeenMs === 0) this.ownerSeenMs = nowMs;
  }

  // The lease follows the interval read now
  private async renewLease(restS = 0) {
    try {
      const nowMs = this.deps.clock.now();
      const { claim } = await this.deps.lease.claim(this.deps.holder, nowMs, restS);
      if (claim === "busy") {
        logger.warn("Sweeper lost the lease to another sweeper");
        this.heldSinceMs = 0;
      }
      // Expired meanwhile: the functions may have swept
      if (claim === "taken") this.heldSinceMs = nowMs;
    } catch (e) {
      logger.warn(`Sweeper could not renew the lease: ${e}`);
    }
  }

  private async releaseLease() {
    if (this.heldSinceMs === 0) return;
    await this.waitForRunning();
    this.heldSinceMs = 0;
    try {
      await this.deps.lease.release(this.deps.holder);
    } catch (e) {
      logger.warn(`Sweeper could not release the lease: ${e}`);
    }
  }

  // Calls cut loose still send
  private async waitForRunning() {
    if (this.running.size === 0) return;
    const { clock } = this.deps;
    logger.info(`Sweeper waiting on ${this.running.size} running players before it lets go`);
    await this.renewLease();
    if (this.heldSinceMs === 0) return;
    const untilMs = clock.now() + RUNNING_WAIT_MS;
    while (this.running.size > 0 && clock.now() < Math.min(untilMs, this.stopByMs)) await clock.sleep(RUNNING_POLL_MS);
    if (this.running.size > 0) logger.warn(`Sweeper let go with ${this.running.size} players still running`);
  }

  private note(text: string) {
    if (text !== this.lastNote) logger.info(text);
    this.lastNote = text;
  }
}
