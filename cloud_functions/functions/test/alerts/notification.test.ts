import { test } from "node:test";
import * as assert from "node:assert/strict";
import { isInvalidToken } from "../../src/alerts/notification";

test("tells an invalid token from a passing failure", () => {
  const mismatch = Object.assign(new Error("SenderId mismatch"), { code: "messaging/mismatched-credential" });
  assert.equal(isInvalidToken(mismatch), true);
  assert.equal(isInvalidToken(new Error("Requested entity was not found.")), true);
  assert.equal(isInvalidToken(new Error("FCM timeout")), false);
  assert.equal(isInvalidToken(undefined), false);
});
