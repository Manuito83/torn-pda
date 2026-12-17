import { test } from "node:test";
import * as assert from "node:assert/strict";
import { inTraceSample, traceBefore, traceLine } from "../../src/alerts/trace";

const uids = Array.from({ length: 10000 }, (_, i) => `uid-${i}`);

test("the sample grows with the percent and keeps the players it had", () => {
  assert.equal(uids.filter((uid) => inTraceSample(uid, 0)).length, 0);
  assert.equal(uids.filter((uid) => inTraceSample(uid, 100)).length, uids.length);
  const five = uids.filter((uid) => inTraceSample(uid, 5));
  const twenty = new Set(uids.filter((uid) => inTraceSample(uid, 20)));
  assert.ok(five.length > 400 && five.length < 600, `${five.length}`);
  assert.ok(twenty.size > 1800 && twenty.size < 2200, `${twenty.size}`);
  assert.ok(five.every((uid) => twenty.has(uid)));
});

const aSubscriber = () => ({
  uid: "uid-secret-7",
  apiKey: "APIKEYSECRET1234",
  token: "fcm-token-secret",
  name: "SecretName",
  energyNotification: true,
  eventsNotification: true,
  messagesNotification: true,
  la_travel_push_token: "la-token-secret",
  energyLastCheckFull: false,
  hospitalLastStatus: "in",
  knownEvents: ["e1"],
  knownMessages: ["m1"],
});

const userStats = {
  name: "SecretName",
  energy: { current: 150, maximum: 150 },
  nerve: { current: 10, maximum: 60 },
  life: { current: 7000, maximum: 7000 },
  status: { state: "Hospital", until: 1764400000, description: "Hospitalized by SecretEnemy" },
  states: { hospital_timestamp: 1764400000 },
  last_action: { status: "Idle" },
  travel: { destination: "Mexico", timestamp: 1764399000, time_left: 0 },
  cooldowns: { drug: 0, medical: 120, booster: 0 },
  icons: { icon18: "Racing - finished" },
  events: { e1: { event: "old" }, e2: { event: "SecretEnemy attacked you" } },
  messages: { m1: { seen: 0, read: 0, title: "secret subject", name: "SecretSender" }, m2: { seen: 0, read: 0, title: "x", name: "y" } },
  server_time: 1764399900,
};

test("the line keeps numbers, states and counts in a fixed shape", () => {
  const subscriber = aSubscriber();
  const before = traceBefore(subscriber, ["energy", "messages", "events", "la travel"]);
  subscriber.knownEvents.push("e2");
  const line = traceLine("sweeper", subscriber.uid, Date.UTC(2026, 10, 29, 6, 0, 0), before, { userStats }, ["Alerts energy", "la travel start"]);

  const match = line.match(/^Alert trace: sweeper ([0-9a-f]{10}) 2026-11-29T06:00:00\.000Z (\{.*\})$/);
  assert.ok(match, line);
  const body = JSON.parse(match[2]);
  assert.deepEqual(body.torn, {
    e: [150, 150], n: [10, 60], l: [7000, 7000],
    st: "Hospital", su: 1764400000, ht: 1764400000, on: "Idle",
    tr: ["Mexico", 1764399000, 0], cd: [0, 120, 0], r17: 0, r18: 1,
    ev: 2, evNew: 1, msg: 2, msgNew: 1, srv: 1764399900,
  });
  assert.equal(body.state.eFull, false);
  assert.equal(body.state.nFull, null);
  assert.equal(body.state.hosp, "in");
  assert.equal(body.state.ke, 1);
  assert.deepEqual(body.sent, ["energy", "la travel start"]);
});

test("no names, keys, tokens or texts reach the line", () => {
  const subscriber = aSubscriber();
  const before = traceBefore(subscriber, ["energy"]);
  const lines = [
    traceLine("functions", subscriber.uid, Date.now(), before, { userStats }, []),
    traceLine("functions", subscriber.uid, Date.now(), before, { userStats: { error: { code: 2, error: "Incorrect key" } } }, []),
    traceLine("functions", subscriber.uid, Date.now(), before, { failed: true }, []),
  ];
  for (const line of lines) {
    for (const secret of ["uid-secret", "APIKEY", "token-secret", "Secret", "subject", "attacked", "Incorrect"]) {
      assert.ok(!line.includes(secret), `${secret} in ${line}`);
    }
    for (const watched of ["key failures", "ERROR ALERTS", "brake on", "deactivated"]) assert.ok(!line.includes(watched));
  }
  assert.equal(JSON.parse(lines[1].split(" ").slice(5).join(" ")).err, 2);
  assert.equal(JSON.parse(lines[2].split(" ").slice(5).join(" ")).failed, 1);
});
