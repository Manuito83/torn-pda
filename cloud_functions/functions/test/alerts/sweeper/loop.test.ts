import { mock, test } from "node:test";
import * as assert from "node:assert/strict";
import type { SubscriberQuery } from "../../../src/alerts/pass";
import { PassEffects, mayAct } from "../../../src/alerts/effects";
import {
  ControlSource, LeaseStore, SweeperControl, SweeperLease, claimFor, controlFrom, functionsSweep, leaseUntil,
} from "../../../src/alerts/sweeper/control";
import {
  Clock, Sweeper, drainWindowMs, liveWait, paced, passSummary, spreadWindowMs, systemClock,
} from "../../../src/alerts/sweeper/loop";
import { DocChange, Listen, SubscriberStore } from "../../../src/alerts/sweeper/store";

const T0 = 1795000000000;
const MIN = 60000;
const LIVE = { owner: "sweeper", owner_since: T0 - 10 * MIN, send: true, write: true };

const QUERIES: SubscriberQuery[] = [
  { label: "iOS", query: () => null as any },
  { label: "Android Low", query: () => null as any },
];

function world(control: object) {
  const w = {
    t: T0,
    control: controlFrom(control) as SweeperControl,
    lease: null as SweeperLease | null,
    backs: [] as string[],
    sent: [] as string[],
    written: [] as string[],
  };
  const clock: Clock = { now: () => w.t, sleep: async (ms) => void (w.t += ms) };
  const controlSource: ControlSource = {
    current: () => w.control,
    changed: () => new Promise(() => undefined),
    back: async (reason) => {
      w.backs.push(reason);
      w.control = { ...w.control, interval_s: 180 };
    },
  };
  const lease: LeaseStore = {
    claim: async (holder, nowMs, restS) => {
      const claim = claimFor(w.lease, holder, nowMs);
      if (claim !== "busy") w.lease = { holder, expires_at: leaseUntil(nowMs, w.control, restS) };
      return { claim, control: w.control };
    },
    release: async (holder) => {
      if (w.lease?.holder === holder) w.lease = null;
    },
  };
  const functionsSweepAt = (nowMs: number) => functionsSweep({ control: w.control, lease: w.lease }, nowMs).sweep;
  return { w, clock, controlSource, lease, functionsSweepAt };
}

interface Options {
  passMs?: number;
  tornErrors?: Record<string, number>;
  snapshot?: boolean;
  players?: number;
  failPass?: boolean;
  beforeCall?: (uid: string) => void;
  afterPass?: () => void;
  // Started outside the pass and left running
  abandon?: { uid: string; ends: Promise<void> };
}

function sweeper(place: ReturnType<typeof world>, holder: string, options: Options = {}) {
  const { w, clock, controlSource, lease } = place;
  const open = new Map<string, { next: (changes: DocChange[]) => void; fail: (e: unknown) => void }>();
  const listen: Listen = (query, next, fail) => {
    open.set(query.label, { next, fail });
    return () => open.delete(query.label);
  };
  const store = new SubscriberStore(QUERIES, listen, clock.now, () => false);
  const passes: { at: number; effects: PassEffects }[] = [];
  let abandoned = false;
  const s = new Sweeper({
    holder,
    clock,
    control: controlSource,
    lease,
    store,
    pass: async (groups, run, effects) => {
      passes.push({ at: w.t, effects });
      if (options.failPass) throw new Error("Pass inputs timeout");
      const calls = groups
        .flatMap((g) => g.subscribers)
        .map((subscriber) => {
          const hangs = subscriber.uid === options.abandon?.uid && !abandoned;
          if (hangs) abandoned = true;
          return {
            hangs,
            call: async () => {
              const startedMs = w.t;
              effects.running?.set(subscriber.uid, startedMs);
              try {
                options.beforeCall?.(subscriber.uid);
                if (mayAct(effects, "send", "Alerts energy")) w.sent.push(subscriber.uid);
                if (mayAct(effects, "write", "players")) w.written.push(subscriber.uid);
                if (hangs) await options.abandon?.ends;
                effects.onPlayerUpdate?.(subscriber.uid, { energyLastCheckFull: true });
              } finally {
                if (effects.running?.get(subscriber.uid) === startedMs) effects.running.delete(subscriber.uid);
              }
            },
          };
        });
      for (const { hangs, call } of calls) if (hangs) void call();
      await run(calls.filter(({ hangs }) => !hangs).map(({ call }) => call));
      w.t += options.passMs ?? 0;
      options.afterPass?.();
      return { tornErrors: options.tornErrors ?? {} };
    },
  });
  const players = options.players ?? 1;
  const snapshot = () => {
    for (const [label, prefix] of [["iOS", "i"], ["Android Low", "a"]]) {
      open.get(label)?.next(
        Array.from({ length: players }, (_, i) => ({ type: "added", id: `${prefix}${i}`, data: { energyLastCheckFull: false } }))
      );
    }
  };
  store.heal();
  if (options.snapshot !== false) snapshot();
  return { s, store, passes, open, snapshot };
}

async function goLive(place: ReturnType<typeof world>, sweeperOf: ReturnType<typeof sweeper>) {
  await sweeperOf.s.tick();
  place.w.t += MIN;
  await sweeperOf.s.tick();
  place.w.t += MIN;
  return sweeperOf.s.tick();
}

test("two sweepers never hold the lease together", async () => {
  const shared = world(LIVE);
  const a = sweeper(shared, "a");
  const b = sweeper(shared, "b");

  await goLive(shared, a);
  await b.s.tick();
  assert.equal(a.passes.length, 1);
  assert.equal(b.passes.length, 0);

  shared.w.t += 6 * MIN + 1;
  await goLive(shared, b);
  await a.s.tick();
  assert.equal(b.passes.length, 1);
  assert.equal(a.passes.length, 1);
  assert.equal(shared.w.lease?.holder, "b");

  b.s.stop();
  await b.s.run();
  assert.equal(shared.w.lease, null);
  await goLive(shared, a);
  assert.equal(a.passes.length, 2);
});

test("shadow pass under the functions", async () => {
  const owned = world({ owner: "functions", send: true, write: true });
  const a = sweeper(owned, "a");
  await a.s.tick();
  assert.equal(a.passes.length, 0);

  const shadow = world({ owner: "functions" });
  const b = sweeper(shadow, "b");
  await b.s.tick();
  assert.equal(b.passes.length, 1);
  assert.equal(shadow.w.lease, null);
  assert.deepEqual(shadow.w.sent, []);
  assert.deepEqual(shadow.w.written, []);

  const groups = b.store.groups();
  assert.equal(groups.flatMap((g) => g.subscribers).every((s) => s.energyLastCheckFull === true), true);
  const line = passSummary(groups, b.passes[0].effects, 64200, 512 * 1048576);
  assert.match(line, /would send 2 \(Alerts energy: 2\), would write 2 \(players: 2\)/);
});

test("send or write off leaves the pass", async () => {
  for (const modes of [{ send: false, write: false }, { send: false, write: true }, { send: true, write: false }]) {
    const place = world({ ...LIVE, ...modes });
    const a = sweeper(place, "a");
    await goLive(place, a);
    assert.equal(a.passes.length, 0);
    assert.equal(place.w.lease, null);
    assert.equal(place.functionsSweepAt(place.w.t), true);
  }
});

test("a new owner waits 2 min for the functions", async () => {
  const fresh = world({ ...LIVE, owner_since: T0 - MIN });
  const a = sweeper(fresh, "a");
  await a.s.tick();
  assert.equal(a.passes.length, 0);
  assert.equal(fresh.w.lease?.holder, "a");

  fresh.w.t += MIN + 1000;
  await a.s.tick();
  assert.equal(a.passes.length, 0);

  fresh.w.t += MIN;
  await a.s.tick();
  assert.deepEqual(fresh.w.sent, ["i0", "a0"]);
});

test("missing owner_since counts from the first sight", () => {
  const control = controlFrom({ ...LIVE, owner_since: undefined }) as SweeperControl;
  const heldLongAgo = T0 - 10 * MIN;
  assert.ok(liveWait(control, T0, heldLongAgo, T0 - MIN));
  assert.equal(liveWait(control, T0, heldLongAgo, T0 - 2 * MIN), undefined);
});

test("owner back to functions or send off mid pass stops the pass", async () => {
  const owner = world(LIVE);
  const a = sweeper(owner, "a", {
    players: 5,
    beforeCall: (uid) => {
      if (uid === "i2") owner.w.control = { ...owner.w.control, owner: "functions" };
    },
  });
  await goLive(owner, a);
  assert.deepEqual(owner.w.sent, ["i0", "i1", "i2"]);

  const send = world(LIVE);
  const b = sweeper(send, "b", {
    players: 5,
    beforeCall: (uid) => {
      if (uid === "i3") send.w.control = { ...send.w.control, send: false };
    },
  });
  await goLive(send, b);
  assert.deepEqual(send.w.sent, ["i0", "i1", "i2", "i3"]);
  assert.equal(send.w.lease, null);
});

test("no sweeping without a full listener", async () => {
  const live = world(LIVE);
  const a = sweeper(live, "a", { snapshot: false });
  await a.s.tick();
  assert.equal(a.passes.length, 0);
  assert.equal(live.w.lease, null);

  a.snapshot();
  await goLive(live, a);
  assert.equal(a.passes.length, 1);

  a.open.get("Android Low")?.fail(new Error("stream closed"));
  live.w.t += 3 * MIN;
  await a.s.tick();
  assert.equal(a.passes.length, 1);
  assert.equal(live.w.lease, null);
  assert.deepEqual(live.w.sent, ["i0", "a0"]);
});

test("a listener lost mid pass frees the lease", async () => {
  const live = world(LIVE);
  const a = sweeper(live, "a", {
    players: 3,
    beforeCall: (uid) => {
      if (uid === "i1") a.open.get("Android Low")?.fail(new Error("stream closed"));
    },
  });
  const rest = await goLive(live, a);
  assert.deepEqual(live.w.sent, ["i0", "i1"]);
  assert.equal(live.w.lease, null);
  assert.equal(rest.intervalMs, 30000);
});

test("interval changed between passes", async () => {
  const shared = world({});
  const a = sweeper(shared, "a", {
    passMs: 10000,
    afterPass: () => {
      if (a.passes.length === 2) shared.w.control = { ...shared.w.control, interval_s: 120 };
      if (a.passes.length === 3) a.s.stop();
    },
  });
  await a.s.run();
  assert.deepEqual(a.passes.map((p) => (p.at - T0) / 1000), [0, 180, 300]);
});

test("the lease covers the next pass after a slower interval", async () => {
  const back = world({ ...LIVE, interval_s: 60 });
  const a = sweeper(back, "a", { tornErrors: { "8": 1 } });
  const rest = await goLive(back, a);
  assert.equal(back.w.backs.length, 1);
  assert.ok((back.w.lease?.expires_at ?? 0) > rest.fromMs + (rest.intervalMs ?? 0));

  const raised = world({ ...LIVE, interval_s: 60 });
  const b = sweeper(raised, "b", { afterPass: () => (raised.w.control = { ...raised.w.control, interval_s: 180 }) });
  const next = await goLive(raised, b);
  assert.ok((raised.w.lease?.expires_at ?? 0) > next.fromMs + 180000);
  assert.equal(raised.functionsSweepAt(next.fromMs + 180000), false);

  const unwritten = world({ ...LIVE, interval_s: 60 });
  unwritten.controlSource.back = async () => {
    throw new Error("unavailable");
  };
  const c = sweeper(unwritten, "c", { tornErrors: { "8": 1 } });
  const afterBack = await goLive(unwritten, c);
  assert.equal(afterBack.intervalMs, 180000);
  assert.equal(unwritten.functionsSweepAt(afterBack.fromMs + 180000), false);
});

test("an interval raised while resting renews the lease", async () => {
  const place = world(LIVE);
  let passDone = false;
  const a = sweeper(place, "a", { afterPass: () => (passDone = true) });
  let sleepsAfterPass = 0;
  let leaseEnd = 0;
  const sleep = place.clock.sleep;
  place.clock.sleep = async (ms) => {
    if (passDone && ++sleepsAfterPass === 1) place.w.control = { ...place.w.control, interval_s: 600 };
    if (sleepsAfterPass === 2) {
      leaseEnd = place.w.lease?.expires_at ?? 0;
      a.s.stop();
    }
    return sleep(ms);
  };
  await a.s.run();
  assert.ok(leaseEnd > a.passes[0].at + 600000);
});

test("a failed tick frees the lease", async () => {
  const place = world(LIVE);
  const a = sweeper(place, "a", { failPass: true });
  let leaseWhileResting: SweeperLease | null | undefined;
  const sleep = place.clock.sleep;
  place.clock.sleep = async (ms) => {
    if (a.passes.length > 0) {
      leaseWhileResting = place.w.lease;
      a.s.stop();
    }
    return sleep(ms);
  };
  await a.s.run();
  assert.equal(a.passes.length, 1);
  assert.equal(leaseWhileResting, null);
});

test("a player still running is skipped until its call ends", async () => {
  const place = world(LIVE);
  let finish = () => undefined as void;
  const ends = new Promise<void>((resolve) => (finish = resolve));
  const a = sweeper(place, "a", { abandon: { uid: "i0", ends } });
  await goLive(place, a);
  assert.deepEqual(place.w.sent, ["i0", "a0"]);
  assert.deepEqual([...a.s.running.keys()], ["i0"]);

  await a.s.tick();
  assert.deepEqual(place.w.sent, ["i0", "a0", "a0"]);

  finish();
  await new Promise((resolve) => setImmediate(resolve));
  assert.equal(a.s.running.size, 0);
  await a.s.tick();
  assert.deepEqual(place.w.sent, ["i0", "a0", "a0", "i0", "a0"]);
});

test("a player running for over 5 min is checked again", async () => {
  const place = world(LIVE);
  const a = sweeper(place, "a", { abandon: { uid: "i0", ends: new Promise<void>(() => undefined) } });
  await goLive(place, a);
  const sentOfI0 = () => place.w.sent.filter((uid) => uid === "i0").length;
  for (let minute = 1; minute < 5; minute++) {
    await a.s.tick();
    place.w.t += MIN;
  }
  assert.equal(sentOfI0(), 1);
  await a.s.tick();
  place.w.t += MIN;
  await a.s.tick();
  assert.equal(sentOfI0(), 2);
});

test("a stop ends the wait for running players within 35 s", async () => {
  const place = world(LIVE);
  let stoppedAt = 0;
  const a = sweeper(place, "a", {
    passMs: 20000,
    abandon: { uid: "i0", ends: new Promise<void>(() => undefined) },
    beforeCall: () => {
      if (stoppedAt === 0) {
        stoppedAt = place.w.t;
        a.s.stop();
      }
    },
    afterPass: () => (place.w.control = { ...place.w.control, owner: "functions" }),
  });
  await goLive(place, a);
  assert.equal(place.w.lease, null);
  assert.equal(a.s.running.size, 1);
  assert.ok(place.w.t - stoppedAt <= 35000 + 500, `took ${place.w.t - stoppedAt} ms`);
});

test("the lease waits for running players", async () => {
  for (const answers of [true, false]) {
    const place = world(LIVE);
    let finish = () => undefined as void;
    const ends = new Promise<void>((resolve) => (finish = resolve));
    const a = sweeper(place, "a", {
      abandon: { uid: "i0", ends },
      afterPass: () => (place.w.control = { ...place.w.control, owner: "functions" }),
    });
    let polls = 0;
    let leaseWhileWaiting: SweeperLease | null | undefined;
    const sleep = place.clock.sleep;
    place.clock.sleep = async (ms) => {
      if (ms === 500 && a.s.running.size > 0) {
        leaseWhileWaiting = place.w.lease;
        if (answers && ++polls === 3) {
          finish();
          await new Promise((resolve) => setImmediate(resolve));
        } else if (!answers) polls++;
      }
      return sleep(ms);
    };
    await goLive(place, a);
    assert.equal(place.w.lease, null);
    assert.equal(leaseWhileWaiting?.holder, "a");
    assert.equal(a.s.running.size, answers ? 0 : 1);
    assert.equal(polls, answers ? 3 : 60);
  }
});

test("Torn errors or two long passes go back to 180 s", async () => {
  const cases: [Options, RegExp][] = [
    [{ tornErrors: { "8": 1 } }, /1 IP blocks \(code 8\)/],
    [{ tornErrors: { "5": 101, "2": 40 } }, /101 rate limits \(code 5\)/],
  ];
  for (const [options, reason] of cases) {
    const fast = world({ interval_s: 60 });
    const a = sweeper(fast, "a", options);
    const rest = await a.s.tick();
    assert.equal(fast.w.backs.length, 1);
    assert.match(fast.w.backs[0], reason);
    assert.equal(fast.w.control.interval_s, 180);
    assert.equal(rest.intervalMs, 180000);
  }

  const slow = world({ interval_s: 60 });
  const c = sweeper(slow, "c", { passMs: 31000 });
  await c.s.tick();
  assert.deepEqual(slow.w.backs, []);
  await c.s.tick();
  assert.match(slow.w.backs[0], /pass took 49s of a 60s interval, 2 slow passes in a row/);

  const broken = world({ interval_s: 60 });
  const pace: Options = { passMs: 31000 };
  const d = sweeper(broken, "d", pace);
  await d.s.tick();
  pace.passMs = 0;
  await d.s.tick();
  pace.passMs = 31000;
  await d.s.tick();
  broken.w.t += 10 * 60 * 1000;
  await d.s.tick();
  assert.deepEqual(broken.w.backs, []);

  const lowered = world({ interval_s: 180 });
  const e = sweeper(lowered, "e", { passMs: 150000 });
  await e.s.tick();
  lowered.w.control = { ...lowered.w.control, interval_s: 60 };
  await e.s.tick();
  assert.deepEqual(lowered.w.backs, []);

  const calm = world({ interval_s: 60 });
  const b = sweeper(calm, "b", { passMs: 29000, tornErrors: { "5": 100 } });
  await b.s.tick();
  assert.deepEqual(calm.w.backs, []);
});

async function sweep(players: number, intervalMs: number, concurrency: number, latencyMs: number, stopAfter = Infinity) {
  mock.timers.enable({ apis: ["setTimeout", "Date"], now: 0 });
  let inFlight = 0;
  let maxInFlight = 0;
  let started = 0;
  let lastEndMs = 0;
  const starts: number[] = [];
  const calls = Array.from({ length: players }, () => async () => {
    starts.push(Date.now());
    inFlight++;
    maxInFlight = Math.max(maxInFlight, inFlight);
    await new Promise((resolve) => setTimeout(resolve, latencyMs));
    inFlight--;
    lastEndMs = Date.now();
  });
  let finished: { atMs: number; inFlight: number } | undefined;
  const run = paced(spreadWindowMs(intervalMs, 0.8), concurrency, systemClock, () => started++ < stopAfter, drainWindowMs(intervalMs, 0.8));
  run(calls).then(() => (finished = { atMs: Date.now(), inFlight }));
  while (!finished) {
    mock.timers.tick(10);
    await new Promise((resolve) => setImmediate(resolve));
  }
  mock.timers.reset();
  return { maxInFlight, starts, lastEndMs, ...finished };
}

test("concurrency bound pass fits the interval", async () => {
  const pass = await sweep(5000, 60000, 100, 1000);
  assert.equal(pass.starts.length, 5000);
  assert.equal(pass.maxInFlight, 100);
  assert.ok(pass.atMs <= 60000, `finished at ${pass.atMs}`);
});

test("rate bound pass follows the even spread", async () => {
  const windowMs = spreadWindowMs(180000, 0.8);
  const pass = await sweep(1000, 180000, 500, 1500);
  assert.ok(pass.maxInFlight <= 500);
  assert.ok(pass.starts.every((at, i) => at >= Math.floor((i * windowMs) / 1000)));
  assert.ok(pass.starts[999] <= windowMs);
  assert.ok(pass.atMs <= 180000 * 0.8, `finished at ${pass.atMs}`);
});

test("a call that never ends does not hold the pass past the deadline", async () => {
  mock.timers.enable({ apis: ["setTimeout", "Date"], now: 0 });
  const windowMs = spreadWindowMs(60000, 0.8);
  const drainMs = drainWindowMs(60000, 0.8);
  const calls: (() => Promise<void>)[] = [async () => undefined, () => new Promise<void>(() => undefined), async () => undefined];
  let endedMs: number | undefined;
  paced(windowMs, 10, systemClock, () => true, drainMs)(calls).then(() => (endedMs = Date.now()));
  while (endedMs === undefined) {
    mock.timers.tick(100);
    await new Promise((resolve) => setImmediate(resolve));
  }
  mock.timers.reset();
  assert.ok(endedMs >= windowMs + drainMs && endedMs <= windowMs + drainMs + 100, `ended at ${endedMs}`);
});

test("the lease limit cuts the drain short", async () => {
  mock.timers.enable({ apis: ["setTimeout", "Date"], now: 0 });
  const calls: (() => Promise<void>)[] = [async () => undefined, () => new Promise<void>(() => undefined)];
  let endedMs: number | undefined;
  paced(1000, 10, systemClock, () => true, 30000, () => 5000)(calls).then(() => (endedMs = Date.now()));
  while (endedMs === undefined) {
    mock.timers.tick(100);
    await new Promise((resolve) => setImmediate(resolve));
  }
  mock.timers.reset();
  assert.ok(endedMs >= 5000 && endedMs <= 5100, `ended at ${endedMs}`);
});

test("after a stop the drain counts from the cut and ends within 35 s", async () => {
  for (const [drainMs, expectedMs] of [[30000, 34000], [60000, 38000]]) {
    mock.timers.enable({ apis: ["setTimeout", "Date"], now: 0 });
    const calls: (() => Promise<void>)[] = [() => new Promise<void>(() => undefined), ...Array.from({ length: 4 }, () => async (): Promise<void> => undefined)];
    let endedMs: number | undefined;
    const stopAtMs = 3000;
    paced(10000, 10, systemClock, () => Date.now() < stopAtMs, drainMs, () => stopAtMs + 35000)(calls).then(() => (endedMs = Date.now()));
    while (endedMs === undefined) {
      mock.timers.tick(100);
      await new Promise((resolve) => setImmediate(resolve));
    }
    mock.timers.reset();
    assert.ok(endedMs >= expectedMs && endedMs <= expectedMs + 100, `ended at ${endedMs}`);
  }
});

test("a stopped pass waits for the calls in flight", async () => {
  const pass = await sweep(100, 60000, 10, 1000, 30);
  assert.equal(pass.starts.length, 30);
  assert.ok(pass.maxInFlight <= 10);
  assert.equal(pass.inFlight, 0);
  assert.ok(pass.atMs >= pass.lastEndMs);
});
