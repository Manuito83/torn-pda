import { test } from "node:test";
import * as assert from "node:assert/strict";
import { attemptTimeout } from "../../src/territory_map/torn";

test("attemptTimeout", () => {
  assert.equal(attemptTimeout(40000, 0), 20000);
  assert.equal(attemptTimeout(40000, 39900), 15100);
  assert.equal(attemptTimeout(40000, 90000), 1);
});
