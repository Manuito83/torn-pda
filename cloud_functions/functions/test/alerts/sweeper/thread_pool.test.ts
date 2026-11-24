import { test } from "node:test";
import * as assert from "node:assert/strict";
import { existsSync, mkdirSync, writeFileSync } from "fs";
import { join } from "path";
import { Timestamp } from "firebase-admin/firestore";
import type { ProfileCheck, SubscriberQuery } from "../../../src/alerts/pass";
import { PassEffects, mayAct } from "../../../src/alerts/effects";
import { ControlSource, SweeperControl, controlFrom } from "../../../src/alerts/sweeper/control";
import { Sweeper } from "../../../src/alerts/sweeper/loop";
import { Listen, SubscriberStore } from "../../../src/alerts/sweeper/store";
import { ThreadPool } from "../../../src/alerts/sweeper/thread_pool";

// pass requires the key files on load
const KEYS = join(__dirname, "../../../key");
mkdirSync(KEYS, { recursive: true });
if (!existsSync(join(KEYS, "torn_key.js"))) writeFileSync(join(KEYS, "torn_key.js"), "module.exports = { tornParam: '' };");
writeFileSync(
  join(KEYS, "apns_key.js"),
  "const { generateKeyPairSync } = require('crypto');\n" +
  "const key = generateKeyPairSync('ec', { namedCurve: 'prime256v1' }).privateKey;\n" +
  "module.exports = { privateKey: key.export({ type: 'pkcs8', format: 'pem' }), keyId: 'test', teamId: 'test' };"
);
const { sweepGroups } = require("../../../src/alerts/pass") as typeof import("../../../src/alerts/pass");

const PLAYERS = 60;

interface Options {
  players?: number;
  latencyMs?: number;
  concurrency?: number;
  crash?: string;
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
  const pool = new ThreadPool(join(__dirname, "fake_thread.js"), inMain, {
    shared: shared.buffer,
    players,
    latencyMs: options.latencyMs ?? 5,
    failAtStart: options.failAtStart,
  });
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
    data: { mark: Timestamp.fromMillis(1795000000000), knownEvents: [1], crash: `p${i}` === options.crash },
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
  await pool.close();
  writes.forEach((restore) => restore());

  const checked = Array.from(shared.slice(2, 2 + players));
  const threads = new Set(Array.from(shared.slice(2 + players)).filter((id) => id > 0));
  const copy = store.groups().flatMap((g) => g.subscribers);
  const count = (text: string) => lines.filter((line) => line.includes(text)).length;
  return { ...outcome, inFlight: shared[0], mostInFlight: shared[1], checked, threads, copy, mainChecks, count };
}

test("three threads check each player once within the concurrency", async () => {
  const pass = await shadowPass();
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

test("threads that cannot start leave the rest of the pass to the main thread", async () => {
  const pass = await shadowPass({ failAtStart: true });
  const failed = pass.tornErrors["sweeper thread failed"] ?? 0;
  assert.ok(failed >= 1 && failed <= 7, `${failed} failed`);
  assert.equal(pass.mainChecks + failed, PLAYERS);
  assert.equal(pass.count("the rest of the pass runs in the main thread"), 1);
  assert.ok(pass.count("counted as errors") <= 3);
});
