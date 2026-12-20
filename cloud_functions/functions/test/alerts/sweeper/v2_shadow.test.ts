import { mock, test } from "node:test";
import * as assert from "node:assert/strict";
import { FieldValue } from "firebase-admin/firestore";
import { logger } from "firebase-functions/v2";
import type { ProfileCheck } from "../../../src/alerts/pass";
import { passEffects } from "../../../src/alerts/effects";
import { controlFrom, SweeperControl } from "../../../src/alerts/sweeper/control";
import { fieldDifferences, withV2Shadow } from "../../../src/alerts/sweeper/v2_shadow";
import { statsFromV2 } from "../../../src/alerts/torn_v2";

const bar = { current: 50, maximum: 100 };
const flags = { seen: 0, read: 0 };

function v1Answer(changes: object = {}): any {
  const full = { ...bar, fulltime: 900 };
  return {
    player_id: 7, name: "Tester", faction: { faction_id: 42 },
    status: { state: "Okay", color: "green", until: 0 }, states: { hospital_timestamp: 0 }, last_action: { status: "Offline" },
    energy: full, nerve: full, happy: full, life: full, chain: { cooldown: 0 },
    travel: { destination: "Torn", timestamp: 0, departed: 0, time_left: 0 },
    cooldowns: { drug: 60, medical: 0, booster: 0 }, icons: { icon17: "Racing - Currently racing - 2 minutes and 5 seconds" },
    messages: { 55501: { name: "Sender", title: "Secret topic", ...flags } },
    events: { aBc9: { event: "<a href=\"v1\">Someone</a> did something" } },
    manual_labor: 1, intelligence: 2, endurance: 3, server_time: 1,
    ...changes,
  };
}

function v2Answer(changes: object = {}): any {
  const full = { ...bar, full_time: 880 };
  return {
    profile: {
      id: 7, name: "Tester", faction_id: 42,
      status: { state: "Okay", color: "green", until: null }, last_action: { status: "Offline" },
    },
    bars: { energy: full, nerve: full, happy: full, life: full, chain: null },
    travel: { destination: "Torn", arrival_at: null, departed_at: null, time_left: 0 },
    cooldowns: { drug: 40, medical: 0, booster: 0 },
    icons: [{ id: 17, title: "Racing", description: "Currently racing - 1 minute and 50 seconds" }],
    messages: [{ id: 55501, sender: { name: "Sender" }, topic: "Secret topic", seen: false, read: false }],
    events: [{ id: "aBc9", event: "<a href=\"v2\">Someone</a> did something" }],
    workstats: { manual_labor: 1, intelligence: 2, endurance: 3 },
    ...changes,
  };
}

const player = (n: number) => ({
  uid: `uid-secret-${n}`, apiKey: `KEYSECRET${n}`, token: "t",
  energyNotification: true, energyLastCheckFull: false,
  messagesNotification: true, knownMessages: [] as string[],
  eventsNotification: true, knownEvents: ["old"],
});

interface Options {
  players?: number;
  control?: object;
  v1?: any;
  v2?: () => Promise<Response>;
  odd?: FieldValue;
}

async function pass({ players = 1, control = { v2_shadow_count: 100 }, v1 = v1Answer(), v2, odd }: Options = {}) {
  const asked: string[] = [];
  const lines: string[] = [];
  const results: any[] = [];
  const log = mock.method(logger, "info", (line: string): void => void lines.push(line));
  const realFetch = globalThis.fetch;
  process.env.TORN_API_EXTRA = "app=pda";
  globalThis.fetch = (async (url: unknown) => {
    asked.push(String(url));
    return v2 ? v2() : new Response(JSON.stringify(v2Answer()));
  }) as typeof fetch;
  // Alerts leave their marks on the player
  const check: ProfileCheck = async (subscriber, _context, _tracking, effects) => {
    subscriber.knownEvents.push("aBc9");
    subscriber.knownMessages.push("55501");
    effects?.onStats?.(v1);
    return v1.error && { tornError: v1.error, ipBlock: false };
  };
  try {
    const subscribers = Array.from({ length: players }, (_, i) => ({ ...player(i), odd }) as any);
    const passControl = controlFrom(control) as SweeperControl;
    const shadow = withV2Shadow(check, [{ label: "iOS", subscribers }], passControl);
    const context = { foreignStocks: {}, stockMarket: {}, cityItems: {} };
    for (const subscriber of subscribers) {
      const effects = { ...passEffects("sweeper", true, true), uid: subscriber.uid };
      results.push(await shadow.check(subscriber, context, undefined, effects));
      await new Promise((resolve) => setImmediate(resolve));
    }
    await shadow.finish();
    return { asked: asked.length, lines, results };
  } finally {
    globalThis.fetch = realFetch;
    delete process.env.TORN_API_EXTRA;
    log.mock.restore();
  }
}

const v2With = (changes: object) => async () => new Response(JSON.stringify(v2Answer(changes)));

test("the same player in both APIs counts as same", async () => {
  const { lines } = await pass();
  assert.equal(lines.length, 1);
  assert.match(lines[0], /1 of 1 compared, 1 same, fields changed 0, fields absent 0, alerts changed 0, state changed 0/);
  assert.match(lines[0], /bars filling: 1, cooldowns: 1, new events: 1, new messages: 1, racing: 1/);
});

test("differences are counted by name and nothing personal is logged", async () => {
  const { lines } = await pass({
    v2: v2With({
      bars: { energy: { current: 100, maximum: 100, full_time: 0 }, nerve: null, happy: bar, life: bar, chain: null },
      messages: [{ id: 55502, sender: { name: "Sender" }, topic: "Secret topic", seen: false, read: false }],
      events: null,
    }),
  });
  assert.match(lines[0], /1 of 1 compared, 0 same/);
  assert.match(lines[0], /fields changed 3 \(energy\.current: 1, energy\.fulltime: 1, messages\.ids: 1\)/);
  assert.match(
    lines[0],
    /fields absent 6 \(events: 1, happy\.fulltime: 1, life\.fulltime: 1, nerve\.current: 1, nerve\.fulltime: 1, nerve\.maximum: 1\)/
  );
  assert.match(lines[0], /alerts changed 3 \(energy: 1, events: 1, messages: 1\)/);
  assert.match(lines[0], /state changed 3 \(energy: 1, events: 1, messages: 1\)/);
  assert.match(lines[0], /alerts skipped 1 \(events: 1\)/);
  assert.doesNotMatch(lines[0], /secret|Tester|Sender|5550|aBc9|did something/i);
});

test("a field the converter stops giving counts as absent", () => {
  const v2 = statsFromV2(v2Answer(), 1) as any;
  delete v2.chain;
  delete v2.cooldowns.medical;
  delete v2.messages[55501].title;
  const { changed, absent } = fieldDifferences(v1Answer(), v2);
  assert.deepEqual([...changed], []);
  assert.deepEqual([...absent].sort(), ["chain.cooldown", "cooldowns.medical", "messages.title"]);
});

test("a player that cannot be copied still gets the alerts", async () => {
  const { asked, lines, results } = await pass({ odd: FieldValue.serverTimestamp() });
  assert.deepEqual(results, [undefined]);
  assert.equal(asked, 0);
  assert.match(lines[0], /0 of 1 compared.* not tried 1,/);
});

test("a v2 failure leaves the v1 result alone", async () => {
  const denied = async () => new Response(JSON.stringify({ error: { code: 16, error: "Access level" } }), { status: 403 });
  const broken = async () => Promise.reject(new Error("boom"));
  for (const [v2, counted] of [[denied, /v2 only errors 1 \(16: 1\)/], [broken, /v2 only errors 1 \(failed Error: 1\)/]] as const) {
    const { lines, results } = await pass({ v2 });
    assert.deepEqual(results, [undefined]);
    assert.match(lines[0], counted);
  }
});

test("the players do not wait for v2", async () => {
  const waiting: (() => void)[] = [];
  const { asked, lines } = await pass({
    players: 3,
    v2: () => new Promise((resolve) => {
      waiting.push(() => resolve(new Response(JSON.stringify(v2Answer()))));
      // Answers only after the last player
      if (waiting.length === 3) waiting.forEach((answer) => answer());
    }),
  });
  assert.equal(asked, 3);
  assert.match(lines[0], /3 of 3 compared, 3 same/);
});

test("no extra call without the count, with a v1 error or when v2 rules", async () => {
  assert.deepEqual(await pass({ control: {} }), { asked: 0, lines: [], results: [undefined] });
  const v1 = { error: { code: 2, error: "Incorrect key" } };
  const failed = await pass({ v1 });
  assert.equal(failed.asked, 0);
  assert.deepEqual(failed.results, [{ tornError: v1.error, ipBlock: false }]);
  assert.equal((await pass({ control: { v2_shadow_count: 100, v2_percent: 100 } })).asked, 0);
});

test("one call per chosen player, none after an IP block", async () => {
  assert.equal((await pass({ players: 30, control: { v2_shadow_count: 4 } })).asked, 4);
  const blocked = async () => new Response(JSON.stringify({ error: { code: 8, error: "IP block" } }), { status: 403 });
  const { asked, lines } = await pass({ players: 5, v2: blocked });
  assert.equal(asked, 1);
  assert.match(lines[0], /held by limits 4/);
});
