import { test } from "node:test";
import * as assert from "node:assert/strict";
import { sendForeignRestockNotification } from "../../src/alerts/notification";
import {
  InstantRestock,
  instantRestockAlert,
  instantRestocks,
  readStockEvents,
  skipInstantRestock,
} from "../../src/stocks/instant_restock";

const T = 1795665540;
const MIN = 60;
const WORKER_RESTOCK = { type: "restock", country: "jap", id: 206, ts: T, lastEmptyTs: T - MIN };

// RTDB entry while still empty
const EMPTY_XANAX = {
  codeName: "jap-Xanax", name: "Xanax", country: "Japan", id: 206,
  quantity: 0, restock: T - 120 * MIN, sellout: T - 30 * MIN, lastUpdated: T - MIN,
};

function follower(extra: Record<string, any> = {}) {
  return {
    active: true, alertsEnabled: true, foreignRestockNotification: true, token: "t", vibration: "",
    restockActiveAlerts: { "jap-Xanax": (T - 60 * MIN) * 1000 },
    restockInstantAlerts: {} as Record<string, any>,
    ...extra,
  };
}

function applyMarks(subscriber: any, update: Record<string, any> | undefined) {
  for (const [key, value] of Object.entries(update ?? {})) {
    const [field, codeName] = key.split(".");
    subscriber[field][codeName] = value;
  }
}

function workerPass(subscriber: any, event: Record<string, any> = WORKER_RESTOCK, stock: Record<string, any> = {}) {
  const events = readStockEvents({ events: [event] }, event.ts) ?? [];
  const restocks = instantRestocks(events, { "jap-Xanax": { ...EMPTY_XANAX, ...stock } });
  const result = instantRestockAlert(subscriber, restocks);
  applyMarks(subscriber, result.firestoreUpdate);
  return result.notification;
}

function loopPass(subscriber: any, stock: Record<string, any>, userStats: any = {}) {
  const result = sendForeignRestockNotification(userStats, { "jap-Xanax": { ...EMPTY_XANAX, ...stock } }, subscriber);
  applyMarks(subscriber, result.firestoreUpdate);
  return result.notification;
}

test("Worker skip rules", () => {
  const restock = (stock: Record<string, any>): InstantRestock =>
    ({ codeName: "jap-Xanax", ts: T, lastEmptyTs: T - MIN, stock: { ...EMPTY_XANAX, ...stock } });
  const cases: [string, InstantRestock, number, number, boolean][] = [
    ["new cycle", restock({}), (T - 60 * MIN) * 1000, 0, false],
    ["same last empty already sent", restock({}), (T - 60 * MIN) * 1000, (T - MIN) * 1000, true],
    ["older cycle sent by the Worker", restock({}), (T - 60 * MIN) * 1000, (T - 50 * MIN) * 1000, false],
    ["fillRestocks restock after the last empty", restock({ restock: T - 30 }), (T - 60 * MIN) * 1000, 0, true],
    ["loop mark after the restock", restock({}), (T + 30) * 1000, 0, true],
  ];
  for (const [name, r, loopMarkMs, workerEmptyMs, expected] of cases) {
    assert.equal(skipInstantRestock(r, loopMarkMs, workerEmptyMs), expected, name);
  }
});

test("no repeat after a Worker restock", () => {
  for (const lag of [3 * MIN, 9 * MIN]) {
    const subscriber = follower();
    assert.equal(workerPass(subscriber)?.body, "Xanax (Japan)");
    assert.equal(loopPass(subscriber, { quantity: 900, restock: T + lag, lastUpdated: T + lag }), undefined, `${lag}`);
    assert.equal(loopPass(subscriber, { quantity: 800, restock: T + lag, lastUpdated: T + lag + 3 * MIN }), undefined);
  }
});

test("no repeat when fillRestocks saw the empty late", () => {
  for (const gap of [1, 60, 100]) {
    const subscriber = follower();
    const lateEmpty = { sellout: T - 2 * MIN + gap, lastUpdated: T - 2 * MIN + gap };
    assert.equal(workerPass(subscriber, { ...WORKER_RESTOCK, lastEmptyTs: T - 2 * MIN }, lateEmpty)?.body, "Xanax (Japan)");
    assert.equal(loopPass(subscriber, { ...lateEmpty, quantity: 900, restock: T + 2 * MIN }), undefined, `${gap}`);
  }
});

test("a restock without the Worker's last empty is left to the loop", () => {
  const subscriber = follower();
  assert.equal(workerPass(subscriber, { ...WORKER_RESTOCK, lastEmptyTs: undefined }), undefined);
  assert.equal(loopPass(subscriber, { quantity: 900, restock: T - 30, lastUpdated: T })?.body, "Xanax (Japan)");
  assert.equal(workerPass(subscriber, { ...WORKER_RESTOCK, ts: T + MIN, lastEmptyTs: undefined }), undefined);
});

test("a sellout after a Worker restock is alerted as today", () => {
  const selling = follower({ foreignRestockNotificationSellout: true });
  workerPass(selling);
  const soldOut = { quantity: 0, restock: T + MIN, sellout: T + 5 * MIN, lastUpdated: T + 5 * MIN };
  assert.equal(loopPass(selling, soldOut)?.title, "Foreign items sold out!");

  const restockOnly = follower();
  workerPass(restockOnly);
  assert.equal(loopPass(restockOnly, soldOut), undefined);
});

test("the next cycle after a Worker restock is alerted once", () => {
  const subscriber = follower();
  workerPass(subscriber);
  loopPass(subscriber, { quantity: 900, restock: T + MIN, lastUpdated: T + MIN });

  const second = { type: "restock", country: "jap", id: 206, ts: T + 8 * MIN, lastEmptyTs: T + 7 * MIN };
  const empty = { quantity: 0, restock: T + MIN, sellout: T + 3 * MIN, lastUpdated: T + 7 * MIN };
  assert.equal(workerPass(subscriber, second, empty)?.body, "Xanax (Japan)");
  assert.equal(loopPass(subscriber, { ...empty, quantity: 700, restock: T + 9 * MIN, lastUpdated: T + 9 * MIN }),
    undefined);
});

test("a second cycle without a seen empty is alerted", () => {
  for (const cycle of [15 * MIN, 21 * MIN]) {
    const subscriber = follower();
    workerPass(subscriber);
    assert.equal(loopPass(subscriber, { quantity: 900, restock: T + cycle, lastUpdated: T + cycle })?.body,
      "Xanax (Japan)", `${cycle}`);
  }
});

test("country filters: no Worker alert, the loop alerts", () => {
  const restocked = { quantity: 900, restock: T + 3 * MIN, lastUpdated: T + 3 * MIN };

  const landed = follower({ foreignRestockNotificationOnlyLanded: true });
  assert.equal(workerPass(landed), undefined);
  assert.deepEqual(landed.restockInstantAlerts, {});
  assert.equal(loopPass(landed, restocked, { travel: { destination: "Japan", time_left: 600 } }), undefined);
  assert.equal(loopPass(landed, restocked, { travel: { destination: "Japan", time_left: 0 } })?.body, "Xanax (Japan)");

  const current = follower({ foreignRestockNotificationOnlyCurrentCountry: true });
  assert.equal(workerPass(current), undefined);
  assert.deepEqual(current.restockInstantAlerts, {});
  assert.equal(loopPass(current, restocked, { travel: { destination: "Mexico", time_left: 600 } }), undefined);
  assert.equal(loopPass(current, restocked, { travel: { destination: "Japan", time_left: 600 } })?.body,
    "Xanax (Japan)");
});

test("restocks of several followed items go in one alert", () => {
  const subscriber = follower({
    restockActiveAlerts: { "jap-Xanax": (T - 60 * MIN) * 1000, "mex-Jaguar Plushie": (T - 60 * MIN) * 1000 },
  });
  const jaguar = { ...EMPTY_XANAX, codeName: "mex-Jaguar Plushie", name: "Jaguar Plushie", country: "Mexico", id: 258 };
  const restocks = instantRestocks(
    [WORKER_RESTOCK, { ...WORKER_RESTOCK, country: "mex", id: 258 }, { type: "new_item", country: "uae", id: 9, ts: T }],
    { "jap-Xanax": EMPTY_XANAX, "mex-Jaguar Plushie": jaguar },
  );

  const instant = instantRestockAlert(subscriber, restocks);
  assert.equal(instant.notification?.body, "Xanax (Japan), Jaguar Plushie (Mexico)");
  assert.deepEqual(instant.firestoreUpdate?.["restockInstantAlerts.jap-Xanax"], { empty: (T - MIN) * 1000, restock: T * 1000 });
  assert.deepEqual(Object.keys(instant.firestoreUpdate ?? {}).sort(),
    ["restockInstantAlerts.jap-Xanax", "restockInstantAlerts.mex-Jaguar Plushie"]);
});

test("bad events are dropped and the rest kept", () => {
  const events = readStockEvents({
    events: [
      WORKER_RESTOCK,
      { ...WORKER_RESTOCK, country: "Japan" },
      { ...WORKER_RESTOCK, ts: T + 6 * MIN },
      { ...WORKER_RESTOCK, lastEmptyTs: T + MIN },
      { type: "new_item", country: "uae", id: 9, ts: T + 4 * MIN },
    ],
  }, T);
  assert.deepEqual(events?.map((e) => e.type), ["restock", "new_item"]);
  assert.equal(readStockEvents({}, T), null);
});

test("a restock alert writes only the keys it notified", () => {
  const alerts = { "arg-Cannabis": 1000, "jap-Xanax": 5000 };
  const dbStocks = {
    "arg-Cannabis": { name: "Cannabis", country: "Argentina", restock: 2 },
    "jap-Xanax": { name: "Xanax", country: "Japan", restock: 3 },
  };

  const result = sendForeignRestockNotification({}, dbStocks, { token: "t", restockActiveAlerts: alerts } as any);

  assert.deepEqual(result.firestoreUpdate, { "restockActiveAlerts.arg-Cannabis": 2000 });
  assert.deepEqual(alerts, { "arg-Cannabis": 1000, "jap-Xanax": 5000 });
});
