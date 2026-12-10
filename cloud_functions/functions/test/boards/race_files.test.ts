import { test } from "node:test";
import * as assert from "node:assert/strict";
import { MAX_ENTRIES, RaceInput, raceFile, withEras } from "../../src/boards/race_files";
import { marksWith, noMarks } from "../../src/boards/reports";

const NOW = Date.UTC(2026, 11, 4, 18);
const board = { level: 2, gold: 1050, silver: 1250, bronze: 1500, hard: false };
const marksFrom = (docs: unknown[]) => marksWith(noMarks(), docs);
const input: RaceInput = { race: "rings_river", era: 2, board, marks: noMarks(), names: {}, full: false, now: NOW };

const raced = (playerId: number, net: number, format = 2, at = NOW) =>
  ({ playerId, name: `Racer${playerId}`, faction: 0, races: { rings_river: { net, at, mark: "m", format, assisted: false } } });
const ids = (file: { entries: { id: number }[] }) => file.entries.map((e) => e.id);

test("fresh laps merge into the published file", () => {
  const first = raceFile(undefined, [raced(1, 1300), raced(2, 1100)], input);
  assert.deepEqual([ids(first), first.total, first.entries[0].medal], [[2, 1], 2, 2]);
  const json = JSON.parse(JSON.stringify(first));
  const second = raceFile(json, [raced(1, 1000), raced(3, 1600)], { ...input, replays: new Map([[1, 1000]]) });
  assert.deepEqual(second.entries.map((e) => [e.id, e.replay]), [[1, true], [2, undefined], [3, undefined]]);
  const tie = raceFile(undefined, [raced(5, 1000, 2, NOW), raced(4, 1000, 2, NOW - 1)], input);
  assert.deepEqual(ids(tie), [4, 5]);
});

test("new physics opens an era", () => {
  const eras: Record<string, number[]> = {};
  assert.equal(withEras(eras, [raced(1, 1300), raced(2, 1100)]), true);
  assert.equal(withEras(eras, [raced(1, 1250)]), false);
  assert.equal(withEras(eras, [raced(1, 1400, 3)]), true);
  assert.deepEqual(eras, { rings_river: [2, 3] });
  const old = JSON.parse(JSON.stringify(raceFile(undefined, [raced(1, 1300), raced(2, 1100)], input)));
  assert.deepEqual(ids(raceFile(old, [raced(1, 1400, 3)], { ...input, era: 3 })), [1]);
});

test("a reported lap stays with its mark", () => {
  const report = { race: "rings_river", format: 2, playerId: 1, at: 111, net: 900 };
  const laps = [raced(1, 900, 2, 111), raced(2, 1000)];
  const marked = raceFile(undefined, laps, { ...input, marks: marksFrom([{ ...report, status: "open" }]) });
  assert.deepEqual(marked.entries.map((e) => [e.id, e.reported]), [[1, true], [2, undefined]]);
  assert.deepEqual(ids(raceFile(undefined, laps, { ...input, marks: marksFrom([{ ...report, status: "removed" }]) })), [2]);
  assert.deepEqual(ids(raceFile(undefined, laps, { ...input, marks: marksFrom([{ ...report, status: "removed", at: 50 }]) })), [1, 2]);
  assert.deepEqual(ids(raceFile(undefined, laps, { ...input, marks: marksFrom([{ ...report, status: "banned" }]) })), [2]);
});

test("files stop at the cap and keep the total", () => {
  const many = Array.from({ length: MAX_ENTRIES + 5 }, (_, i) => raced(i + 1, 1000 + i));
  const capped = JSON.parse(JSON.stringify(raceFile(undefined, many, input)));
  assert.deepEqual([capped.entries.length, capped.total], [MAX_ENTRIES, MAX_ENTRIES + 5]);
  const next = raceFile(capped, [raced(5000, 900)], input);
  assert.deepEqual([next.entries.length, next.entries[0].id], [MAX_ENTRIES, 5000]);
  assert.ok(next.total >= MAX_ENTRIES + 5);
});
