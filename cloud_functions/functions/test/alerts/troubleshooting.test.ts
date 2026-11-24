import { test } from "node:test";
import * as assert from "node:assert/strict";
import { sendTest } from "../../src/alerts/troubleshooting";

test("sendTest outcomes", async () => {
  const never = async () => assert.fail("no send without a token");
  assert.deepEqual(await sendTest(undefined, never), { result: "no_token" });
  assert.deepEqual(await sendTest("windows", never), { result: "no_token" });

  assert.deepEqual(await sendTest("t", async () => "projects/x/messages/1"), { result: "accepted" });
  assert.deepEqual(await sendTest("t", async () => null), { result: "invalid_token" });

  const refused = Object.assign(new Error("refused"), { code: "messaging/third-party-auth-error" });
  assert.deepEqual(await sendTest("t", async () => { throw refused; }),
    { result: "error", code: "messaging/third-party-auth-error" });
  assert.deepEqual(await sendTest("t", async () => { throw new Error("FCM timeout"); }), { result: "error", code: "timeout" });
});
