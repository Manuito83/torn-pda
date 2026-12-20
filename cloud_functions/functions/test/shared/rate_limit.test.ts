import { test } from "node:test";
import * as assert from "node:assert/strict";
import { limitFor } from "../../src/shared/rate_limit";

test("a limit per player does not reach the totals", () => {
  const limits = { verify_: 8, verify_known_total: 200, verify_new_: 5 };
  assert.equal(limitFor("verify_abc", limits, 10), 8);
  assert.equal(limitFor("verify_known_total", limits, 300), 200);
  assert.equal(limitFor("verify_new_total", limits, 300), 300);
  assert.equal(limitFor("verify_known_total_warned", limits, 1), 1);
});

test("a wrong saved limit falls back to the default", () => {
  for (const wrong of [0, -1, 1.5, "20", null, Number.NaN, 1_000_000]) {
    assert.equal(limitFor("assist_abc", { assist_: wrong }, 60), 60);
  }
});
