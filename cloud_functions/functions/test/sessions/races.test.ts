import { test } from "node:test";
import * as assert from "node:assert/strict";
import { Board, TOP_SIZE, raceUpdate, signedEntry, signedTask, withTopLap } from "../../src/sessions/races";
import { dayOf } from "../../src/sessions/points";

const board: Board = { level: 2, gold: 1050, silver: 1250, bronze: 1500, hard: false };
const ACE = 900;
const lap = (net: number, assisted = false, format = 2) => ({ net, at: 1, mark: "m", format, assisted });
const AT = Date.UTC(2026, 11, 4, 18);
const result = (score: number, extra = 0) => ({ score, end: 1, extra, mark: "m", format: 2, at: AT });
const files = { boards: { rings_river: board }, aces: { rings_river: ACE } };
const player = { playerId: 7, name: "Racer" };

test("a slower lap writes nothing", () => {
  const first = raceUpdate(undefined, lap(1400), board, ACE);
  assert.deepEqual(first, { record: { ...lap(1400), ace: false }, points: 20 });
  assert.equal(raceUpdate(first?.record, lap(1450), board, ACE), undefined);
  assert.equal(raceUpdate(first?.record, lap(1400), board, ACE), undefined);
  assert.equal(raceUpdate(first?.record, lap(1200), board, ACE)?.points, 20);
});

test("an assisted lap counts half and says so", () => {
  const assisted = raceUpdate(undefined, lap(1000, true), board, ACE);
  assert.equal(assisted?.points, 35);
  assert.equal(assisted?.record.assisted, true);
  assert.deepEqual(raceUpdate(undefined, lap(800, true), board, ACE), { record: { ...lap(800, true), ace: false }, points: 35 });
  assert.equal(raceUpdate(undefined, lap(1000), { ...board, hard: true }, ACE)?.points, 200);
});

test("the ace pays once", () => {
  const aced = raceUpdate({ ...lap(1000), ace: false }, lap(880), board, ACE);
  assert.deepEqual(aced, { record: { ...lap(880), ace: true }, points: 100 });
  const again = raceUpdate(aced?.record, lap(850), board, ACE);
  assert.deepEqual(again, { record: { ...lap(850), ace: true }, points: 0 });
  const newEra = raceUpdate(again?.record, lap(1100, false, 3), board, ACE);
  assert.deepEqual(newEra, { record: { ...lap(1100, false, 3), ace: true }, points: 0 });
});

test("a replay goes up only inside the top ten", () => {
  assert.deepEqual(withTopLap(undefined, 7, 500), [{ playerId: 7, net: 500 }]);
  const full = Array.from({ length: TOP_SIZE }, (_, i) => ({ playerId: i + 1, net: (i + 1) * 100 }));
  assert.equal(withTopLap(full, 99, 1100), undefined);
  assert.equal(withTopLap(full, 99, 1000), undefined);
  const inside = withTopLap(full, 99, 550);
  assert.equal(inside?.length, TOP_SIZE);
  assert.deepEqual(inside?.[5], { playerId: 99, net: 550 });
  assert.equal(inside?.some((entry) => entry.playerId === 10), false);
  assert.equal(withTopLap(full, 3, 350), undefined);
  assert.deepEqual(withTopLap(full, 3, 150)?.slice(0, 3).map((entry) => entry.playerId), [1, 3, 2]);
});

test("an assisted lap goes up the top ten", () => {
  const run = { task: "rings_river", signed: { kind: "race" as const, level: 2 }, result: result(0, 3), net: 800 };
  const entry = signedEntry(undefined, run, files, undefined, player, 0);
  assert.equal(entry.points, 35);
  assert.deepEqual(entry.top, [{ playerId: 7, net: 800 }]);
  assert.deepEqual(entry.write?.races, { rings_river: { ...lap(800, true), at: AT, ace: false } });
  assert.deepEqual(entry.write?.points, { total: 35, days: { [dayOf(AT)]: 35 } });
});

test("a contract writes only a better note", () => {
  const contract = { task: "contracts/smuggle", signed: { kind: "contract" as const, level: 3 } };
  const badge = { tasks: { "contracts/smuggle": result(80) }, flownDays: [dayOf(AT)], faction: 5 };
  assert.deepEqual(signedEntry(badge, { ...contract, result: result(60) }, files, undefined, player, 5),
    { points: 0, top: undefined });
  const better = signedEntry(badge, { ...contract, result: result(100) }, files, undefined, player, 5);
  assert.equal(better.points, 5);
  assert.deepEqual(better.write?.tasks, { "contracts/smuggle": result(100) });
  assert.equal(signedEntry(badge, { ...contract, result: result(60) }, files, undefined, player, 6).write?.faction, 6);
});

test("contracts and missions ask for their tiers", () => {
  const files = {
    boards: { rings_river: board },
    scored: { missions: ["a"], contracts: ["contracts/smuggle"], jobs: ["jobs/land"], board: ["board_fog"] },
    levels: { 2: ["a"], 3: ["smuggle"] }, requires: { a: { badges: [] as string[], tasks: ["lesson"] } },
  };
  assert.deepEqual(signedTask(files, "a"), { kind: "mission", level: 2, requires: { badges: [], tasks: ["lesson"] } });
  assert.deepEqual(signedTask(files, "free"), { kind: "free", level: 1 });
  assert.deepEqual(signedTask(files, "jobs/land"), { kind: "job", level: 2 });
  assert.deepEqual(signedTask(files, "board_fog"), { kind: "board", level: 2 });
  assert.equal(signedTask(files, "jobs/other"), undefined);
  assert.deepEqual(signedTask(files, "contracts/smuggle"), { kind: "contract", level: 3, requires: { badges: [], tasks: ["smuggle"] } });
  assert.deepEqual(signedTask(files, "rings_river"), { kind: "race", level: 2, requires: undefined });
  assert.equal(signedTask(files, "smuggle"), undefined);
});
