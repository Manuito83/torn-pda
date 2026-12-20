import { test } from "node:test";
import * as assert from "node:assert/strict";
import { countSent } from "../../src/faction/assist";

test("a failed send does not stop the others", async () => {
  let delivered = false;
  const slow = new Promise((resolve) => setTimeout(() => {
    delivered = true;
    resolve("projects/x/messages/1");
  }, 20));
  assert.equal(await countSent([Promise.reject(new Error("FCM timeout")), slow, Promise.resolve(null)]), 1);
  assert.equal(delivered, true);
});

test("the request fails when no send went through", async () => {
  await assert.rejects(countSent([Promise.reject(new Error("FCM timeout")), Promise.reject(new Error("FCM timeout"))]));
  assert.equal(await countSent([Promise.reject(new Error("FCM timeout")), Promise.resolve(null)]), 0);
});
