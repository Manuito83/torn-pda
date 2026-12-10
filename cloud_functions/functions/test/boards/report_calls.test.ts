import { beforeEach, test } from "node:test";
import * as assert from "node:assert/strict";
import * as admin from "firebase-admin";
import { reportEntry, reviewEntry } from "../../src/boards/report_calls";

const emulator = process.env.FIRESTORE_EMULATOR_HOST;
const skip = !emulator;
if (!skip && admin.apps.length === 0) admin.initializeApp({ projectId: "demo-reports" });
const db = () => admin.firestore();

const lap = (net: number, at: number) => ({ format: 2, net, at, mark: "m", assisted: false });
const report = (playerId: number, uid = "reporter") =>
  reportEntry.run({ auth: { uid }, data: { race: "rings_river", format: 2, playerId, reason: "impossible" } } as any);
const review = (action: string) =>
  reviewEntry.run({ auth: { uid: "mod" }, data: { race: "rings_river", format: 2, playerId: 7, action } } as any);
const entries = async (top: string) => (await db().doc(`race_tops/${top}`).get()).get("entries");
const status = async () => (await db().doc("board_reports/rings_river_p2_7").get()).get("status");

beforeEach(async () => {
  if (skip) return;
  await fetch(`http://${emulator}/emulator/v1/projects/demo-reports/databases/(default)/documents`, { method: "DELETE" });
  const now = Date.now();
  const verified = (playerId: number) => ({ verifiedPlayerId: playerId, verifiedName: `P${playerId}`, verifiedAt: now });
  const batch = db().batch();
  batch.set(db().doc("players/reporter"), verified(1));
  batch.set(db().doc("players/mod"), verified(9));
  batch.set(db().doc("feedback_mods/9"), { name: "Mod" });
  batch.set(db().doc("feedback_mod_sessions/mod"), {
    playerId: 9, until: admin.firestore.Timestamp.fromMillis(now + 3600_000),
    issuedAt: admin.firestore.Timestamp.fromMillis(now),
  });
  batch.set(db().doc("badges/1"), { playerId: 1, races: { rings_river: lap(950, 50) } });
  batch.set(db().doc("badges/7"), { playerId: 7, races: { rings_river: lap(900, 100), rings_skyline: lap(700, 80) } });
  batch.set(db().doc("race_tops/rings_river_p2"), { entries: [{ playerId: 7, net: 900 }, { playerId: 1, net: 950 }] });
  batch.set(db().doc("race_tops/rings_skyline_p2"), { entries: [{ playerId: 7, net: 700 }] });
  await batch.commit();
});

test("one report per reporter, none without a replay", { skip }, async () => {
  assert.deepEqual(await report(7), { status: "ok" });
  await report(7);
  const saved = (await db().doc("board_reports/rings_river_p2_7").get()).data();
  assert.deepEqual([saved?.status, saved?.count, saved?.at, saved?.net], ["open", 1, 100, 900]);
  await db().doc("race_tops/rings_river_p2").set({ entries: [{ playerId: 1, net: 950 }] });
  await assert.rejects(report(7), (e: any) => e.details?.reason === "no_replay");
  await assert.rejects(report(1), (e: any) => e.details?.reason === "own_entry");
});

test("keep leaves the lap where it was", { skip }, async () => {
  await report(7);
  assert.deepEqual(await review("keep"), { status: "ok", effect: true, at: 100 });
  assert.equal(await status(), "kept");
  assert.deepEqual((await db().doc("badges/7").get()).get("races.rings_river.net"), 900);
  assert.equal((await entries("rings_river_p2")).length, 2);
});

test("remove drops the lap once, then has no effect", { skip }, async () => {
  await report(7);
  assert.deepEqual(await review("remove"), { status: "ok", effect: true, at: 100 });
  const badge = (await db().doc("badges/7").get()).data();
  assert.deepEqual([badge?.races.rings_river, typeof badge?.updatedAt], [undefined, "number"]);
  assert.deepEqual([await status(), await entries("rings_river_p2")], ["removed", [{ playerId: 1, net: 950 }]]);
  assert.deepEqual(await review("remove"), { status: "ok", effect: false, at: 100 });
});

test("ban takes the racer off every top", { skip }, async () => {
  await report(7);
  assert.deepEqual(await review("ban"), { status: "ok", effect: true, at: 100 });
  assert.deepEqual([await entries("rings_river_p2"), await entries("rings_skyline_p2")], [[{ playerId: 1, net: 950 }], []]);
  assert.equal((await db().doc("badges/7").get()).get("races.rings_skyline.net"), 700);
  assert.equal(await status(), "banned");
});
