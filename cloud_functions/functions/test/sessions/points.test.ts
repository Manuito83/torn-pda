import { test } from "node:test";
import * as assert from "node:assert/strict";
import * as admin from "firebase-admin";
import { dayOf, entryFields, taskDelta, taskKind, withPlayedDay, withPoints } from "../../src/sessions/points";
import { writePaths } from "../../src/sessions/badges";
import { aDayInMilliseconds as DAY } from "../../src/shared/helpers";

const NOW = Date.UTC(2026, 11, 4, 18);
const levels = { 2: ["lesson"], 3: ["night", "rooftops"], 4: ["finale"] };
const scored = { missions: ["rooftops"], contracts: ["contracts/night"], jobs: ["jobs/land"], board: ["board_fog"] };
const result = (score: number, extra = 0) => ({ score, end: 1, extra, mark: "m", format: 2, at: 1 });

test("days older than 30 are dropped", () => {
  const raw = { total: 500, days: { 20261104: 40, 20261105: 30, 20261204: 5 } };
  assert.deepEqual(withPoints(raw, 20, NOW), { total: 520, days: { 20261105: 30, 20261204: 25 } });
  assert.deepEqual(withPoints(undefined, 0, NOW), { total: 0, days: {} });
  assert.deepEqual(withPoints({ total: 9, days: { 20261204: 1 } }, 0, NOW + 30 * DAY), { total: 9, days: {} });
});

test("each played day is kept once for 30 days", () => {
  assert.deepEqual(withPlayedDay([20261104, 20261105, 20261204], NOW), [20261105, 20261204]);
  assert.deepEqual(withPlayedDay(undefined, NOW + DAY), [20261205]);
});

test("a task pays only what it improves", () => {
  assert.equal(taskDelta(taskKind("lesson", levels, scored), undefined, result(70)), 10);
  assert.equal(taskDelta(taskKind("lesson", levels, scored), result(70), result(90)), 0);
  assert.equal(taskDelta(taskKind("finale", levels, scored), undefined, result(70)), 100);
  assert.equal(taskDelta(taskKind("rooftops", levels, scored), result(60), result(90)), 7);
  assert.equal(taskDelta(taskKind("contracts/night", levels, scored), undefined, result(100, 40)), 12);
  assert.equal(taskDelta(taskKind("jobs/land", levels, scored), undefined, result(80)), 20);
  assert.equal(taskDelta(taskKind("board_fog", levels, scored), result(80), result(90)), 2);
  assert.equal(taskKind("unknown", levels, scored), undefined);
});

test("a tier task pays more above its pass mark", () => {
  const tier = taskKind("night", levels, scored);
  assert.equal(taskDelta(tier, undefined, result(70), 70), 25);
  assert.equal(taskDelta(tier, undefined, result(85), 70), 37);
  assert.equal(taskDelta(tier, undefined, result(100), 70), 50);
  assert.equal(taskDelta(tier, result(85), result(100), 70), 13);
});

test("other grants and races survive a write", () => {
  const fields = { points: { total: 1, days: {} }, grants: { night: { at: 1 } }, races: { rings_river: {} } };
  assert.deepEqual(writePaths(fields), ["points", "grants.night", "races.rings_river"]);
});

test("Firestore keeps contract keys and drops old days", { skip: !process.env.FIRESTORE_EMULATOR_HOST }, async () => {
  const app = admin.initializeApp({ projectId: "demo-points" }, "points-test");
  const ref = app.firestore().collection("badges").doc(`${NOW}`);
  const write = (fields: Record<string, unknown>) => ref.set(fields, { mergeFields: writePaths(fields) });
  try {
    await write({
      tasks: { lesson: result(70) }, grants: { night: { at: 1 } }, races: { rings_river: { net: 1 } },
      ...entryFields(undefined, 10, 5, NOW - 40 * DAY),
    });
    const before = (await ref.get()).data();
    await write({
      tasks: { lesson: result(70), "contracts/night": result(80) }, grants: { fog: { at: 2 } },
      races: { rings_skyline: { net: 2 } }, ...entryFields(before, 20, 0, NOW),
    });
    const saved = (await ref.get()).data() ?? {};
    assert.deepEqual(saved.tasks["contracts/night"], result(80));
    assert.equal(saved.tasks.contracts, undefined);
    assert.deepEqual(Object.keys(saved.grants).sort(), ["fog", "night"]);
    assert.deepEqual(Object.keys(saved.races).sort(), ["rings_river", "rings_skyline"]);
    assert.deepEqual(saved.points, { total: 30, days: { [dayOf(NOW)]: 20 } });
    assert.deepEqual(saved.flownDays, [dayOf(NOW)]);
    assert.equal(saved.faction, 0);
  } finally {
    await app.delete();
  }
});
