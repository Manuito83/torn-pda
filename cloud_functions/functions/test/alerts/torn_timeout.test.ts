import { test } from "node:test";
import * as assert from "node:assert/strict";
import { createServer } from "http";
import type { AddressInfo } from "net";
import { sendNotificationForProfile } from "../../src/alerts/pass";

test("a Torn call that never answers counts as a Torn timeout", async () => {
  // Accepts the request and stays silent
  const server = createServer(() => undefined);
  await new Promise<void>((resolve) => server.listen(0, "127.0.0.1", resolve));
  const { port } = server.address() as AddressInfo;
  const realFetch = globalThis.fetch;
  process.env.TORN_API_EXTRA = "app=pda";
  globalThis.fetch = ((_url: unknown, init?: RequestInit) => realFetch(`http://127.0.0.1:${port}/`, init)) as typeof fetch;
  try {
    const result = await sendNotificationForProfile({ uid: "u1", apiKey: "k" } as any, {}, {}, false, {}, undefined, undefined, undefined, 200);
    assert.deepEqual(result, { tornError: { error: "Torn timeout" }, ipBlock: false });
  } finally {
    globalThis.fetch = realFetch;
    delete process.env.TORN_API_EXTRA;
    server.closeAllConnections();
    server.close();
  }
});

test("a Torn connection cut counts as a Torn error", async () => {
  const server = createServer((req) => req.socket.destroy());
  await new Promise<void>((resolve) => server.listen(0, "127.0.0.1", resolve));
  const { port } = server.address() as AddressInfo;
  const realFetch = globalThis.fetch;
  process.env.TORN_API_EXTRA = "app=pda";
  globalThis.fetch = ((_url: unknown, init?: RequestInit) => realFetch(`http://127.0.0.1:${port}/`, init)) as typeof fetch;
  try {
    const result = await sendNotificationForProfile({ uid: "u1", apiKey: "k" } as any, {}, {}, false, {}, undefined, undefined, undefined, 2000);
    assert.deepEqual(result, { tornError: { error: "Torn network" }, ipBlock: false });
  } finally {
    globalThis.fetch = realFetch;
    delete process.env.TORN_API_EXTRA;
    server.close();
  }
});
