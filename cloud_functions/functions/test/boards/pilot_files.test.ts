import { test } from "node:test";
import * as assert from "node:assert/strict";
import {
  factionsDoc, hoursDoc, mergedRows, pilotsDoc, publishedRows, rowFrom,
} from "../../src/boards/pilot_files";
import { dayOf } from "../../src/sessions/points";
import { aDayInMilliseconds } from "../../src/shared/helpers";

const NOW = Date.UTC(2026, 11, 4, 18);
const daysAgo = (n: number) => dayOf(NOW - n * aDayInMilliseconds);
const names = { 10: { name: "Ten", tag: "TEN", until: NOW } };

function badge(playerId: number, extra: Record<string, any> = {}) {
  return { playerId, name: `Pilot${playerId}`, faction: 0, updatedAt: NOW, points: { total: 0, days: {} }, ...extra };
}

const rows = (badges: Record<string, any>[], now = NOW) => mergedRows(new Map(), badges, new Set(), undefined, now, true);

test("last 30 days moves without new laps", () => {
  const badges = [
    badge(1, { points: { total: 100, days: { [daysAgo(25)]: 100 } } }),
    badge(2, { points: { total: 40, days: { [daysAgo(1)]: 40 } } }),
  ];
  assert.deepEqual(pilotsDoc(rows(badges), {}, NOW).pilots.map((p) => [p.id, p.points30, p.rank30]), [[1, 100, 1], [2, 40, 2]]);
  const later = pilotsDoc(rows(badges, NOW + 10 * aDayInMilliseconds), {}, NOW).pilots;
  assert.deepEqual(later.map((p) => [p.id, p.rank, p.points30, p.rank30]), [[1, 1, 0, 2], [2, 2, 40, 1]]);
});

test("a tie goes to whoever got there first", () => {
  const first = rows([badge(5, { points: { total: 80, days: {} } }), badge(9, { points: { total: 80, days: {} }, updatedAt: NOW - 1000 })]);
  assert.deepEqual(pilotsDoc(first, {}, NOW).pilots.map((p) => [p.id, p.rank]), [[9, 1], [5, 2]]);
  const base = publishedRows(pilotsDoc(first, {}, NOW), undefined);
  const again = mergedRows(base, [badge(9, { points: { total: 80, days: {} }, updatedAt: NOW + 5000 })], new Set(),
    undefined, NOW, false);
  assert.equal(pilotsDoc(again, {}, NOW).pilots[0].id, 9);
});

test("active means three flown days in the last 30", () => {
  const list = rows([
    badge(1, { flownDays: [daysAgo(0), daysAgo(10), daysAgo(29)] }),
    badge(2, { flownDays: [daysAgo(0), daysAgo(10), daysAgo(30)] }),
    badge(3, { flownDays: [daysAgo(2), daysAgo(2), daysAgo(3)] }),
  ]);
  assert.deepEqual(list.map((r) => [r.id, r.active]), [[1, true], [2, false], [3, false]]);
});

test("factions list from three pilots, with sum and average", () => {
  const flown = [daysAgo(0), daysAgo(1), daysAgo(2)];
  const recent = (n: number) => ({ total: n, days: { [daysAgo(1)]: n } });
  const list = rows([
    badge(1, { faction: 10, points: recent(300), flownDays: flown }),
    badge(2, { faction: 10, points: recent(100), flownDays: flown }),
    badge(3, { faction: 10, points: recent(50) }),
    badge(4, { faction: 20, points: recent(900), flownDays: flown }),
    badge(5, { faction: 20, points: recent(10) }),
  ]);
  const leaders = { rings_river: [{ id: 4, name: "Pilot4", faction: 20, net: 800 }, { id: 2, name: "Pilot2", faction: 10, net: 900 }] };
  const factions = factionsDoc(list, names, leaders, NOW).factions;
  assert.deepEqual(factions.map((f) => [f.id, f.pilots, f.active, f.points, f.average, f.average30, f.listed]),
    [[20, 2, 1, 910, 455, 910, false], [10, 3, 2, 450, 150, 225, true]]);
  assert.deepEqual([factions[1].tag, factions[1].best.id, factions[1].races.rings_river.id], ["TEN", 1, 2]);
});

test("hours have their own table and never add points", () => {
  const list = rows([
    badge(1, { points: { total: 10, days: {} }, free: { minutes: 700 } }),
    badge(2, { points: { total: 90, days: {} }, free: { minutes: 1500, flagged: true } }),
    badge(3, { points: { total: 50, days: {} } }),
  ]);
  const hours = hoursDoc(list, {}, NOW);
  assert.deepEqual(hours.pilots.map((p) => [p.id, p.minutes, p.rank, p.flagged]), [[2, 1500, 1, true], [1, 700, 2, undefined]]);
  const pilots = pilotsDoc(list, {}, NOW).pilots;
  assert.deepEqual(pilots.map((p) => [p.id, p.points]), [[2, 90], [3, 50], [1, 10]]);
  const back = publishedRows(pilotsDoc(list, {}, NOW), hours).get(2);
  assert.deepEqual([back?.minutes, back?.flagged], [1500, true]);
});

test("a voided race marks the pilot in both tables", () => {
  const list = rows([badge(1, { points: { total: 10, days: {} }, free: { minutes: 70 }, flagged: true })]);
  const pilots = pilotsDoc(list, {}, NOW);
  assert.equal(pilots.pilots[0].flagged, true);
  assert.equal(hoursDoc(list, {}, NOW).pilots[0].flagged, true);
  assert.equal(publishedRows(pilots, undefined).get(1)?.flagged, true);
});

test("licences carry order and exam average", () => {
  const grants = { night: { level: 3, tasks: ["night_rating"], needs: [] } } as any;
  const one = rowFrom(badge(1, { grants: { night: { at: 20 } }, tasks: { night_rating: { score: 87 } } }), undefined, grants, NOW);
  const two = rowFrom(badge(2, { grants: { night: { at: 10 } }, secrets: { s1: 5, s2: 6 } }), undefined, grants, NOW);
  const pilots = pilotsDoc([one, two], {}, NOW).pilots;
  assert.deepEqual(pilots.find((p) => p.id === 1)?.licences.night, { at: 20, mark: 87, n: 2 });
  assert.deepEqual([pilots.find((p) => p.id === 2)?.licences.night, pilots.find((p) => p.id === 2)?.secrets], [{ at: 10, n: 1 }, 2]);
});

test("banned pilots leave every row", () => {
  const base = publishedRows(pilotsDoc(rows([badge(1), badge(2)]), {}, NOW), undefined);
  assert.deepEqual(mergedRows(base, [], new Set([2]), undefined, NOW, false).map((r) => r.id), [1]);
});
