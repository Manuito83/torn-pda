import { test } from "node:test";
import * as assert from "node:assert/strict";
import { fitBody, isInvalidToken } from "../../src/alerts/notification";

test("tells an invalid token from a passing failure", () => {
  const mismatch = Object.assign(new Error("SenderId mismatch"), { code: "messaging/mismatched-credential" });
  assert.equal(isInvalidToken(mismatch), true);
  assert.equal(isInvalidToken(new Error("Requested entity was not found.")), true);
  assert.equal(isInvalidToken(new Error("FCM timeout")), false);
  assert.equal(isInvalidToken(undefined), false);
});

test("a long list of events is cut to fit without breaking a character", () => {
  const short = "- You were attacked by \"someone\"\n- 😀";
  assert.equal(fitBody(short), short);
  for (const line of ["- Someone bought your item\n", "😀", "é\""]) {
    const cut = fitBody(line.repeat(1000));
    const bytes = Buffer.byteLength(JSON.stringify(cut));
    assert.ok(bytes > 1500 && bytes <= 1602, `${bytes} bytes`);
    assert.ok(cut.endsWith("..."));
    assert.doesNotThrow(() => encodeURIComponent(cut));
  }
});
