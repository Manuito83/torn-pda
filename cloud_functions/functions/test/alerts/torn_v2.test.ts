import { test } from "node:test";
import * as assert from "node:assert/strict";
import { passEffects } from "../../src/alerts/effects";
import { sendNotificationForProfile } from "../../src/alerts/pass";
import { statsFromV2 } from "../../src/alerts/torn_v2";

const NOW = 1800000000;

function answer(changes: Record<string, any> = {}): any {
  const bar = { current: 50, maximum: 100, full_time: 900 };
  return {
    profile: {
      id: 7,
      name: "Tester",
      faction_id: 42,
      status: { state: "Okay", color: "green", description: "Okay", details: null, until: null },
      last_action: { status: "Online" },
    },
    bars: { energy: bar, nerve: bar, happy: bar, life: bar, chain: { cooldown: 0 } },
    travel: { destination: "Torn", arrival_at: null, departed_at: null, time_left: 0 },
    icons: [{ id: 6, title: "Male", description: null }],
    cooldowns: { drug: 60, medical: 0, booster: 5 },
    messages: [{ id: 123, sender: { id: 9, name: "Other" }, topic: "Hello", seen: false, read: true }],
    events: [{ id: "aBc9", timestamp: NOW, event: "Something happened" }],
    workstats: { manual_labor: 10, intelligence: 20, endurance: 30 },
    ...changes,
  };
}

const convert = (changes: Record<string, any> = {}): any => statsFromV2(answer(changes), NOW);

test("a v2 answer takes the v1 shape", () => {
  const bar = { current: 50, maximum: 100, fulltime: 900 };
  assert.deepEqual(convert(), {
    player_id: 7,
    name: "Tester",
    faction: { faction_id: 42 },
    status: { state: "Okay", color: "green", until: 0 },
    states: { hospital_timestamp: 0 },
    last_action: { status: "Online" },
    energy: bar,
    nerve: bar,
    happy: bar,
    life: bar,
    chain: { cooldown: 0 },
    travel: { destination: "Torn", timestamp: 0, departed: 0, time_left: 0 },
    cooldowns: { drug: 60, medical: 0, booster: 5 },
    icons: { icon6: "Male" },
    race_timed: true,
    messages: { 123: { name: "Other", title: "Hello", seen: 0, read: 1 } },
    events: { aBc9: { event: "Something happened" } },
    manual_labor: 10,
    intelligence: 20,
    endurance: 30,
    server_time: NOW,
  });
});

test("numbers and texts may swap", () => {
  const stats = convert({
    cooldowns: { drug: "0", medical: "12", booster: 0 },
    messages: [{ id: "123", sender: { name: 55 }, topic: 2027, seen: "1", read: 0 }],
    events: [{ id: 77, event: "x" }],
  });
  assert.deepEqual(stats.cooldowns, { drug: 0, medical: 12, booster: 0 });
  assert.deepEqual(stats.messages, { 123: { name: "55", title: "2027", seen: 1, read: 0 } });
  assert.deepEqual(stats.events, { 77: { event: "x" } });
});

test("a bad value never becomes a zero", () => {
  for (const bad of [null, undefined, "", " ", "soon", [], {}, NaN, true]) {
    const stats = convert({
      bars: { energy: { current: bad, maximum: 100 }, nerve: { current: 5, maximum: bad }, life: bad },
      cooldowns: { drug: bad, medical: 0 },
      travel: { destination: "Mexico", arrival_at: 5, departed_at: 1, time_left: bad },
    });
    for (const field of ["energy", "nerve", "life", "travel"]) assert.equal(stats[field], undefined, `${field} ${bad}`);
    assert.equal(stats.cooldowns.drug, undefined);
    assert.equal(stats.cooldowns.medical, 0);
  }
  assert.equal(convert({ bars: { energy: { current: 0, maximum: 0 } } }).energy, undefined);
});

test("lists are all or nothing, empty is valid", () => {
  const good = answer().events[0];
  for (const bad of [null, {}, "x", [good, null], [good, { id: "b" }], [good, { event: "no id" }]]) {
    assert.equal(convert({ events: bad }).events, undefined);
    assert.equal(convert({ messages: bad }).messages, undefined);
  }
  assert.deepEqual(convert({ events: [], messages: [] }).events, {});
});

test("hospital time comes from the status or the icon", () => {
  const profile = (state: string, until: unknown) => ({ profile: { status: { state, until } } });
  const icons = (until: unknown) => ({ icons: [{ id: 15, title: "Hospital", description: "Hurt", until }] });
  assert.deepEqual(convert(profile("Hospital", NOW + 60)).states, { hospital_timestamp: NOW + 60 });
  assert.deepEqual(convert({ ...profile("Traveling", null), ...icons(NOW + 90) }).states, { hospital_timestamp: NOW + 90 });
  assert.equal(convert(profile("Hospital", null)).states, undefined);
  assert.equal(convert({ ...profile("Traveling", null), ...icons(undefined) }).states, undefined);
  assert.equal(convert({ icons: null }).states, undefined);
  assert.equal(convert({ profile: null }).states, undefined);
});

test("a flight needs its dates", () => {
  const flight = { destination: "Mexico", departed_at: NOW - 60, arrival_at: NOW + 600, time_left: 600 };
  assert.deepEqual(convert({ travel: flight }).travel, {
    destination: "Mexico", departed: NOW - 60, timestamp: NOW + 600, time_left: 600,
  });
  assert.equal(convert({ travel: { ...flight, arrival_at: null } }).travel, undefined);
});

test("racing icons keep the time left in the text", () => {
  const racing = (icon: object) => convert({ icons: [{ id: 17, title: "Racing", ...icon }] }).icons;
  assert.deepEqual(racing({ description: "Currently racing", until: NOW + 3723 }), {
    icon17: "Racing - Currently racing - 1 hour, 2 minutes and 3 seconds",
  });
  assert.deepEqual(racing({ description: "Currently racing - 5 minutes and 1 second", until: NOW + 301 }), {
    icon17: "Racing - Currently racing - 5 minutes and 1 second",
  });
});

test("race results come without the tags v2 adds", () => {
  const description = "You finished <b>4th</b> in the Docks race.<br>Your best lap was 01:20.50";
  const { icons } = statsFromV2(answer({ icons: [{ id: 18, title: "Racing", description }] }), NOW);
  assert.equal(icons?.icon18, "Racing - You finished 4th in the Docks race. - Your best lap was 01:20.50");
});

test("a race without its time still ends with an alert", async () => {
  const racer = { racingNotification: true, racingSent: true };
  const race = answer({ icons: [{ id: 17, title: "Racing", description: "Currently racing" }] });
  const during = await shadowCheck(racer, 100, 200, race);
  assert.equal(during.updates.racingSent, false);
  assert.equal(statsFromV2(race, NOW).race_timed, undefined);
  const finished = answer({ icons: [{ id: 18, title: "Racing", description: "Race finished" }] });
  assert.deepEqual((await shadowCheck({ ...racer, ...during.updates }, 100, 200, finished)).sends, { "Alerts racing": 1 });
});

test("a message without sender still alerts", async () => {
  for (const sender of [undefined, null, {}, { id: 0, name: "" }]) {
    const body = answer({ messages: [{ id: 123, sender, topic: "Hello", seen: false, read: false }] });
    const pass = await shadowCheck({ messagesNotification: true }, 100, 200, body);
    assert.deepEqual([pass.sends, pass.skips], [{ "Alerts messages": 1 }, {}]);
  }
});

test("a v1 profile inside v2 counts as a Torn error", async () => {
  const body = { ...answer({ profile: undefined }), player_id: 7, name: "Tester" };
  const pass = await shadowCheck({ energyNotification: true, drugsNotification: true, drugsInfluence: true }, 100, 200, body);
  assert.ok(pass.result?.tornError);
  assert.deepEqual([pass.sends, pass.updates, pass.skips], [{}, {}, {}]);
});

test("chain cooldown is seconds left from either format", () => {
  const chain = (value: unknown) => convert({ bars: { chain: value } }).chain;
  assert.deepEqual(chain({ cooldown: NOW + 300 }), { cooldown: 300 });
  assert.deepEqual(chain({ cooldown: 300 }), { cooldown: 300 });
  assert.deepEqual(chain(null), { cooldown: 0 });
  assert.equal(chain({}), undefined);
});

async function shadowCheck(subscriber: object, v2Percent: number, status: number, body: object) {
  const calls: string[] = [];
  const updates: Record<string, any> = {};
  const effects = passEffects("sweeper", false, false, (_uid, changes) => Object.assign(updates, changes), 0, v2Percent);
  const realFetch = globalThis.fetch;
  process.env.TORN_API_EXTRA = "app=pda";
  globalThis.fetch = (async (url: unknown) => {
    calls.push(String(url));
    return new Response(JSON.stringify(body), { status });
  }) as typeof fetch;
  try {
    const result = await sendNotificationForProfile(
      { uid: "u1", apiKey: "k", ...subscriber } as any, {}, {}, false, {}, undefined, { ...effects, uid: "u1" }
    );
    return { result, updates, sends: effects.sends, skips: effects.skips, v2: calls[0].includes("/v2/user?") };
  } finally {
    globalThis.fetch = realFetch;
    delete process.env.TORN_API_EXTRA;
  }
}

test("the percent picks the API and odd keys stay in v1", async () => {
  assert.equal((await shadowCheck({}, 0, 200, {})).v2, false);
  assert.equal((await shadowCheck({}, 100, 200, answer())).v2, true);
  assert.equal((await shadowCheck({ apiKey: "k\n" }, 100, 200, {})).v2, false);
});

test("bad v2 data skips only its own alert and keeps its state", async () => {
  const subscriber = {
    energyNotification: true, energyLastCheckFull: false,
    drugsNotification: true, drugsInfluence: true,
    eventsNotification: true, knownEvents: ["old"],
  };
  const full = { current: 100, maximum: 100, full_time: 0 };
  const pass = await shadowCheck(subscriber, 100, 200, answer({
    bars: { energy: full }, cooldowns: { drug: null, medical: 0, booster: 0 }, events: null,
  }));
  assert.deepEqual(pass.skips, { drugs: 1, events: 1 });
  assert.deepEqual(pass.sends, { "Alerts energy": 1 });
  assert.equal(pass.updates.energyLastCheckFull, true);
  assert.equal("drugsInfluence" in pass.updates || "knownEvents" in pass.updates, false);
});

test("v2 errors keep the code the pass counts", async () => {
  const error = { code: 8, error: "IP block" };
  assert.deepEqual((await shadowCheck({}, 100, 403, { error })).result, { tornError: error, ipBlock: true });
});
