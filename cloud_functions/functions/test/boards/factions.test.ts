import { test } from "node:test";
import * as assert from "node:assert/strict";
import {
  FactionAnswer, FactionName, NAME_TTL_MS, RETRY_MS, factionAnswer, factionsToAsk, refreshFactionNames,
} from "../../src/boards/factions";

const NOW = Date.UTC(2026, 11, 4, 18);

test("asks missing names first, then stale ones", () => {
  const pilots = new Map([[10, 1], [20, 2], [30, 1], [0, 4]]);
  const names = { 10: { name: "Ten", tag: "T", until: NOW - 1 }, 30: { name: "Thirty", tag: "TH", until: NOW + 1000 } };
  assert.deepEqual(factionsToAsk(pilots, names, NOW), [20, 10]);
  assert.deepEqual(factionsToAsk(pilots, names, NOW, 1), [20]);
});

test("stops at a key or rate limit error, failures wait an hour", async () => {
  const pilots = new Map([[10, 1], [20, 1], [30, 1], [40, 1]]);
  const stale = (until: number) => ({ name: "Old", tag: "O", until });
  const names: Record<string, FactionName> = { 20: stale(0), 30: stale(1), 40: stale(2) };
  const answers: Record<number, FactionAnswer> = { 10: "gone", 20: "error", 30: "stop", 40: { name: "X", tag: "" } };
  const asked: number[] = [];
  await refreshFactionNames(pilots, names, async (id) => (asked.push(id), answers[id]), NOW, () => true);
  assert.deepEqual(asked, [10, 20, 30]);
  assert.deepEqual(names, {
    10: { name: "", tag: "", until: NOW + NAME_TTL_MS }, 20: stale(NOW + RETRY_MS), 30: stale(1), 40: stale(2),
  });
});

test("Torn answers map to names, gone or stop", () => {
  assert.deepEqual(factionAnswer({ ID: 10, name: "Ten", tag: "TEN" }), { name: "Ten", tag: "TEN" });
  assert.equal(factionAnswer({ error: { code: 2, error: "Incorrect key" } }), "stop");
  assert.equal(factionAnswer({ error: { code: 5, error: "Too many requests" } }), "stop");
  assert.equal(factionAnswer({ error: { code: 6, error: "Incorrect ID" } }), "gone");
  assert.equal(factionAnswer({ error: { code: 7, error: "Incorrect ID-entity relation" } }), "gone");
  assert.equal(factionAnswer({ error: { code: 9, error: "API disabled" } }), "error");
  assert.equal(factionAnswer({ ID: null, name: "" }), "gone");
});
