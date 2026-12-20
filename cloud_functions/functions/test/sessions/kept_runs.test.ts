import { test } from "node:test";
import * as assert from "node:assert/strict";
import { voided, withUnchecked } from "../../src/sessions/kept_runs";

const AT = Date.UTC(2026, 11, 20, 12);
const badge = (at: number) => ({
  points: { total: 300, days: { 20261220: 120 } }, races: { rings: { net: 900, at } },
  unchecked: withUnchecked({ rings: { points: 40, at: AT - 1000 } }, "rings", 60, AT),
});

test("improvements of one task are taken back together", () => {
  const before = { net: 1200, at: 5 };
  assert.deepEqual(voided(badge(AT), { task: "rings", at: AT, before }, true),
    { points: { total: 200, days: { 20261220: 20 } }, races: { rings: before } });
  assert.deepEqual(voided(badge(AT), { task: "rings", at: AT, before: null }, true).races, {});
});

test("a later run stays when an older one fails", () => {
  assert.deepEqual(voided(badge(AT + 1), { task: "rings", at: AT, before: null }, true).races, badge(AT + 1).races);
});
