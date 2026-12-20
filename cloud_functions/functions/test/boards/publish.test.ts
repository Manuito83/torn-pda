import { test } from "node:test";
import * as assert from "node:assert/strict";
import { gunzipSync } from "zlib";
import { PublishState, RACERS_KEY, raceKey, runPublish } from "../../src/boards/publish";
import { replayKey } from "../../src/sessions/races";

const NOW = Date.UTC(2026, 11, 4, 18);
const MINUTE = 60 * 1000;
const P2 = raceKey("rings_river", 2);
const P3 = raceKey("rings_river", 3);
const HOURLY = ["squawk/factions.json.gz", "squawk/hours.json.gz", "squawk/racers.json.gz", "squawk/stats.json.gz"];

const raced = (playerId: number, net: number, at: number, format = 2) => ({
  playerId, name: `Racer${playerId}`, faction: 10, updatedAt: at, points: { total: 20, days: {} },
  races: { rings_river: { net, at, mark: "m", format, assisted: false } },
});

function setup() {
  const saved = new Map<string, Buffer>();
  const t = {
    puts: [] as string[], removed: [] as string[], failKey: "", now: NOW, asked: 0,
    badges: [raced(1, 900, NOW - 1000)] as Record<string, any>[], state: undefined as PublishState | undefined,
    names: undefined as unknown, reports: [] as Record<string, any>[], top: [{ playerId: 1, net: 900 }],
  };
  const pass = () => runPublish({
    r2: {
      put: async (key: string, body: Buffer) => {
        if (key === t.failKey) throw new Error("R2 down");
        t.puts.push(key);
        saved.set(key, body);
      },
      get: async (key: string) => saved.get(key) ?? null,
      headPublic: async () => 404,
      remove: async (key: string) => {
        if (key === t.failKey) throw new Error("R2 down");
        t.removed.push(key);
      },
    },
    readState: async () => ({ state: t.state, names: t.names }),
    writeState: async (state) => void (t.state = JSON.parse(JSON.stringify(state))),
    writeNames: async (names) => void (t.names = { ...names }),
    badgesSince: async (since) => t.badges.filter((b) => b.updatedAt > since),
    badgesOf: async (ids) => t.badges.filter((b) => ids.includes(b.playerId)),
    tops: async (boards) => Object.fromEntries(boards.map((b) => [b, t.top])),
    reportsSince: async (since) => t.reports.filter((r) => r.updatedAt > since),
    lookup: async () => (t.asked++, { name: "Ten", tag: "TEN" }),
    checker: () => undefined,
    clockMs: () => t.now,
  });
  const published = (key: string) => JSON.parse(gunzipSync(saved.get(key) as Buffer).toString());
  const ids = (key: string) => published(key).entries.map((e: any) => e.id);
  const review = (playerId: number, status: string, format = 2) => {
    t.now += 5 * MINUTE;
    t.puts.length = 0;
    const at = t.badges.find((b) => b.playerId === playerId)?.races.rings_river.at;
    t.reports = [{ race: "rings_river", format, playerId, at, net: 900, status, updatedAt: t.now - 1000 }];
  };
  return { t, pass, published, ids, review, saved };
}

test("a second pass with nothing new uploads nothing", async () => {
  const { t, pass } = setup();
  await pass();
  assert.deepEqual(t.puts.sort(), [...HOURLY.slice(0, 3), P2, HOURLY[3]].sort());
  t.puts.length = 0;
  t.now += 5 * MINUTE;
  await pass();
  assert.deepEqual(t.puts, []);
  t.now += 60 * MINUTE;
  await pass();
  assert.deepEqual([t.puts, t.asked], [[], 1]);
});

test("hourly files wait an hour, boards go at once", async () => {
  const { t, pass } = setup();
  await pass();
  t.puts.length = 0;
  t.now += 5 * MINUTE;
  t.badges.push(raced(2, 850, t.now - 1000));
  await pass();
  assert.deepEqual(t.puts, [P2]);
  t.now += 60 * MINUTE;
  await pass();
  assert.deepEqual(t.puts.slice(1).sort(), HOURLY.filter((key) => key !== "squawk/hours.json.gz"));
});

test("new physics leaves the old file as it was", async () => {
  const { t, pass } = setup();
  await pass();
  t.puts.length = 0;
  t.now += 5 * MINUTE;
  t.badges = [raced(1, 1000, t.now - 1000, 3)];
  await pass();
  assert.deepEqual(t.puts, [P3]);
  assert.deepEqual(t.state?.eras, { rings_river: [2, 3] });
  t.now += 24 * 60 * MINUTE;
  t.puts.length = 0;
  await pass();
  assert.ok(!t.puts.includes(P2));
});

test("a review shows on the next pass", async () => {
  const { t, pass, ids, review } = setup();
  t.badges.push(raced(2, 1000, NOW - 1000));
  await pass();
  review(1, "removed");
  await pass();
  assert.deepEqual([ids(P2), t.removed], [[2], []]);
  review(1, "kept");
  await pass();
  assert.deepEqual(ids(P2), [1, 2]);
  assert.deepEqual(t.state?.marks, { reported: {}, removed: {}, banned: [] });
});

test("reviews reach the hall of fame and its replays", async () => {
  const { t, pass, ids, review } = setup();
  t.badges.push(raced(2, 1000, NOW - 1000));
  await pass();
  t.now += 5 * MINUTE;
  t.badges.push(raced(3, 950, t.now - 1000, 3));
  await pass();
  t.top = [];
  review(1, "removed");
  await pass();
  assert.deepEqual([t.puts, ids(P2), t.removed], [[P2], [2], [replayKey("rings_river", 2, 1)]]);
  t.removed.length = 0;
  review(2, "banned");
  await pass();
  assert.deepEqual([t.puts, ids(P2), ids(P3)], [[P2], [], [3]]);
  assert.deepEqual(t.removed.sort(), [replayKey("rings_river", 2, 2), replayKey("rings_river", 3, 2)]);
});

test("a replay not removed is tried again next pass", async () => {
  const { t, pass, review } = setup();
  await pass();
  const cursor = t.state?.cursor;
  t.top = [];
  review(1, "removed");
  t.failKey = replayKey("rings_river", 2, 1);
  await pass();
  assert.deepEqual([t.removed, t.state?.cursor], [[], cursor]);
  t.failKey = "";
  t.now += 5 * MINUTE;
  await pass();
  assert.deepEqual(t.removed, [replayKey("rings_river", 2, 1)]);
  assert.ok((t.state?.cursor ?? 0) > (cursor ?? 0));
});

test("a failed rebuild waits an hour", async () => {
  const { t, pass } = setup();
  t.failKey = RACERS_KEY;
  await pass();
  assert.ok(!t.puts.includes(RACERS_KEY));
  t.failKey = "";
  t.puts.length = 0;
  t.now += 5 * MINUTE;
  await pass();
  assert.deepEqual(t.puts, []);
  t.now += 60 * MINUTE;
  await pass();
  assert.deepEqual(t.puts, [RACERS_KEY]);
});

test("a corrupt racers file is rebuilt in full", async () => {
  const { t, pass, published, saved } = setup();
  t.badges.push(raced(2, 1000, NOW - 1000));
  await pass();
  saved.set(RACERS_KEY, Buffer.from("not gzip"));
  t.puts.length = 0;
  t.now += 65 * MINUTE;
  await pass();
  assert.deepEqual([t.puts, published(RACERS_KEY).racers.length], [[RACERS_KEY], 2]);
});

test("a top racer with unchecked points waits for the review", async () => {
  const { t, pass, published } = setup();
  const racers = () => published(RACERS_KEY).racers.map((r: any) => r.id);
  t.badges = [
    { ...raced(1, 900, NOW - 1000), points: { total: 500, days: {} }, unchecked: { rings_river: { points: 60, at: 1 } } },
    raced(2, 950, NOW - 1000),
  ];
  await pass();
  t.now += 61 * MINUTE;
  t.badges[1] = raced(2, 940, t.now - 1000);
  await pass();
  assert.deepEqual(racers(), [2]);
  assert.equal(published("squawk/stats.json.gz").racers, 2);
  t.now += 61 * MINUTE;
  t.badges[0] = { ...t.badges[0], unchecked: {}, updatedAt: t.now - 1000 };
  await pass();
  assert.deepEqual(racers(), [1, 2]);
});
