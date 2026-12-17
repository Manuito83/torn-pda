import { test } from "node:test";
import * as assert from "node:assert/strict";
import { CALLS_PER_DAY, callsOut, withCall } from "../../src/sessions/calls";
import { dayOf } from "../../src/sessions/points";

const NOW = Date.UTC(2026, 11, 5, 23, 59);
const TOMORROW = NOW + 2 * 60 * 1000;

test("counts restart on a new UTC day", () => {
  const today = withCall(withCall(undefined, "end", NOW), "log", NOW);
  assert.deepEqual(today, { day: dayOf(NOW), end: 1, log: 1 });
  assert.deepEqual(withCall(today, "end", TOMORROW), { day: dayOf(TOMORROW), end: 1 });
});

test("each call has its own daily cap", () => {
  const full = { day: dayOf(NOW), end: CALLS_PER_DAY.end, log: 3 };
  assert.equal(callsOut(full, "end", NOW), true);
  assert.equal(callsOut(full, "log", NOW), false);
  assert.equal(callsOut(full, "end", TOMORROW), false);
});
