import { test } from "node:test";
import * as assert from "node:assert/strict";
import { sendRacingEnd, sendRacingPushToStart, sendTravelPushToStart, sendWidgetPush } from "../../src/live_activities/apns";

test("only text tokens of a sane length reach Apple", async () => {
  const real = process.env.APNS_KEY;
  process.env.APNS_KEY = JSON.stringify({ privateKey: "k", keyId: "k", teamId: "t", bundleId: "app" });
  const sent: unknown[] = [];
  const provider = {
    send: async (_notification: unknown, token: unknown) => {
      sent.push(token);
      return { sent: [{ device: token }], failed: [] as unknown[] };
    },
  } as any;
  const senders: ((token: any) => Promise<unknown>)[] = [
    (token) => sendWidgetPush(provider, token),
    (token) => sendTravelPushToStart(provider, token, {} as any),
    (token) => sendRacingPushToStart(provider, token, {} as any),
    (token) => sendRacingEnd(provider, token, {} as any),
  ];
  try {
    for (const send of senders) {
      for (const token of [["a", "b"], { a: 1 }, 5, "", undefined, "a".repeat(5000)]) await send(token);
      await send("a".repeat(160));
    }
  } finally {
    if (real === undefined) delete process.env.APNS_KEY;
    else process.env.APNS_KEY = real;
  }
  assert.deepEqual(sent, senders.map(() => "a".repeat(160)));
});
