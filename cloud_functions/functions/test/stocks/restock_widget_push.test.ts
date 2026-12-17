import { test } from "node:test";
import * as assert from "node:assert/strict";
import { passEffects } from "../../src/alerts/effects";
import { InstantRestock } from "../../src/stocks/instant_restock";
import {
  RestockWidgetSenders,
  createRestockWidgetPusher,
  recentGate,
  restockWidgetMessage,
  restockWidgetTopic,
  wantsRestockWidgetPush,
} from "../../src/stocks/restock_widget_push";

const T = 1795665540;
const MIN = 60;
const NOW = T * 1000;

const restock = (codeName: string, ts = T): InstantRestock => ({ codeName, ts, lastEmptyTs: ts - MIN, stock: {} });
const XANAX = restock("jap-Xanax");
const PLUSHIE = restock("mex-Jaguar Plushie");

function player(uid: string, extra: Record<string, any> = {}) {
  return {
    uid, widget_push_token: `token-${uid}`, widget_restocks: true,
    restockActiveAlerts: { "jap-Xanax": 5 },
    ...extra,
  };
}

function fakeSenders(overrides: Partial<RestockWidgetSenders> = {}) {
  const calls = { topics: [] as string[], ios: [] as string[], bad: [] as string[] };
  const senders: RestockWidgetSenders = {
    topics: async (messages) => {
      calls.topics.push(...messages.map((m: any) => m.topic));
      return { sent: messages.length, failed: 0 };
    },
    ios: async (_apns, token) => {
      calls.ios.push(token);
      return "sent";
    },
    apns: () => ({}) as any,
    badToken: async (_uid, token) => {
      calls.bad.push(token);
    },
    ...overrides,
  };
  return { calls, senders };
}

test("topic names are valid and match per item", () => {
  assert.equal(restockWidgetTopic("jap-Xanax"), "restock.widget.jap-Xanax");
  const topic = restockWidgetTopic("mex-Jaguar Plushie");
  assert.equal(topic, "restock.widget.mex-Jaguar_Plushie");
  assert.match(topic, /^[A-Za-z0-9_.~%-]+$/);
  assert.deepEqual(restockWidgetMessage("jap-Xanax", T).data, { type: "restock_widget", code_name: "jap-Xanax", ts: String(T) });
});

test("who gets the iOS push", () => {
  const cases: [string, any, boolean][] = [
    ["widget and follows", player("a"), true],
    ["no widget", player("a", { widget_restocks: undefined }), false],
    ["no token", player("a", { widget_push_token: undefined }), false],
    ["bad token", player("a", { widget_push_bad_token: "token-a" }), false],
    ["follows another item", player("a", { restockActiveAlerts: { "can-Xanax": 5 } }), false],
    ["mark cleared", player("a", { restockActiveAlerts: { "jap-Xanax": 0 } }), false],
    ["inactive player", player("a", { active: false }), false],
    ["new token after a bad one", player("a", { widget_push_bad_token: "old" }), true],
  ];
  for (const [name, subscriber, expected] of cases) {
    assert.equal(wantsRestockWidgetPush(subscriber, [XANAX]), expected, name);
  }
});

test("the gate lets one through per window", () => {
  const gate = recentGate(10 * MIN * 1000);
  assert.equal(gate("a", NOW), true);
  assert.equal(gate("a", NOW + 9 * MIN * 1000), false);
  assert.equal(gate("b", NOW + 9 * MIN * 1000), true);
  assert.equal(gate("a", NOW + 10 * MIN * 1000), true);
});

test("one topic message per item and iOS only for followers with the widget", async () => {
  const { calls, senders } = fakeSenders();
  const push = createRestockWidgetPusher(senders);
  const effects = passEffects("functions", true, true);
  const followers = [player("a"), player("b", { widget_restocks: undefined }), player("c", { restockActiveAlerts: { "mex-Jaguar Plushie": 3 } })];

  const result = await push([XANAX, restock("jap-Xanax", T + 1), PLUSHIE], followers, effects, NOW);

  assert.deepEqual(calls.topics.sort(), ["restock.widget.jap-Xanax", "restock.widget.mex-Jaguar_Plushie"]);
  assert.deepEqual(calls.ios.sort(), ["token-a", "token-c"]);
  assert.deepEqual(result, { topics: 2, ios: 2 });
  assert.deepEqual(effects.writes, {});
});

test("the same restock or the same player is not pushed twice inside the window", async () => {
  const { calls, senders } = fakeSenders();
  const push = createRestockWidgetPusher(senders);
  const effects = passEffects("functions", true, true);

  await push([XANAX], [player("a")], effects, NOW);
  await push([XANAX], [player("a")], effects, NOW + 5 * 1000);
  assert.equal(calls.topics.length, 1);
  assert.equal(calls.ios.length, 1);

  await push([restock("jap-Xanax", T + 120 * MIN)], [player("a")], effects, NOW + 5 * MIN * 1000);
  assert.equal(calls.topics.length, 2);
  assert.equal(calls.ios.length, 1);
  await push([restock("jap-Xanax", T + 180 * MIN)], [player("a")], effects, NOW + 11 * MIN * 1000);
  assert.equal(calls.ios.length, 2);
});

test("a failing platform does not block the other one", async () => {
  const effects = () => passEffects("functions", true, true);
  const topicsDown = fakeSenders({
    topics: async () => {
      throw new Error("fcm down");
    },
  });
  const first = await createRestockWidgetPusher(topicsDown.senders)([XANAX], [player("a")], effects(), NOW);
  assert.deepEqual(first, { topics: 0, ios: 1 });

  const iosDown = fakeSenders({
    ios: async () => {
      throw new Error("apns down");
    },
  });
  const second = await createRestockWidgetPusher(iosDown.senders)([XANAX], [player("a")], effects(), NOW);
  assert.deepEqual(second, { topics: 1, ios: 0 });

  const noApns = fakeSenders({ apns: () => undefined });
  const third = await createRestockWidgetPusher(noApns.senders)([XANAX], [player("a")], effects(), NOW);
  assert.deepEqual(third, { topics: 1, ios: 0 });
  assert.deepEqual(noApns.calls.ios, []);
});

test("an invalid token is marked once and then skipped", async () => {
  const attempts: string[] = [];
  const { calls, senders } = fakeSenders({
    ios: async (_apns, token) => {
      attempts.push(token);
      return "invalid-token";
    },
  });
  const push = createRestockWidgetPusher(senders);
  const effects = passEffects("functions", true, true);
  await push([XANAX], [player("a")], effects, NOW);
  assert.deepEqual(calls.bad, ["token-a"]);
  assert.deepEqual(effects.writes, { players: 1 });

  const marked = player("a", { widget_push_bad_token: "token-a" });
  await push([restock("jap-Xanax", T + 180 * MIN)], [marked], effects, NOW + 20 * MIN * 1000);
  assert.deepEqual(attempts, ["token-a"]);
  assert.deepEqual(calls.bad, ["token-a"]);
});

test("a hung push ends inside the wait", async () => {
  const hung = fakeSenders({ ios: () => new Promise(() => {}) });
  const push = createRestockWidgetPusher(hung.senders, 40);
  const started = Date.now();
  const result = await push([XANAX], [player("a")], passEffects("functions", true, true), NOW);
  assert.deepEqual(result, { topics: 0, ios: 0 });
  assert.ok(Date.now() - started < 1000);
});

test("an item gets one topic message every five minutes", async () => {
  const { calls, senders } = fakeSenders();
  const push = createRestockWidgetPusher(senders);
  const effects = passEffects("functions", true, true);
  await push([XANAX], [], effects, NOW);
  await push([restock("jap-Xanax", T + 60)], [], effects, NOW + 4 * MIN * 1000);
  assert.equal(calls.topics.length, 1);
  await push([restock("jap-Xanax", T + 120)], [], effects, NOW + 5 * MIN * 1000);
  assert.equal(calls.topics.length, 2);
});
