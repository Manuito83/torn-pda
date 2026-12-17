import { test } from "node:test";
import * as assert from "node:assert/strict";
import { getUserBasic, getUsersForums, tornErrorIn, tornUrl } from "../../src/shared/torn_api";

test("tornUrl joins with ? or &", () => {
  assert.equal(tornUrl("https://api.torn.com/v2/user/basic", "app=pda"), "https://api.torn.com/v2/user/basic?app=pda");
  assert.equal(tornUrl("https://api.torn.com/user/?selections=bars&key=k", "app=pda"),
    "https://api.torn.com/user/?selections=bars&key=k&app=pda");
  assert.equal(tornUrl("https://api.torn.com/user/?key=k", ""), "https://api.torn.com/user/?key=k");
});

test("tornUrl reads the secret unless given one", () => {
  process.env.TORN_API_EXTRA = "app=pda";
  try {
    assert.equal(tornUrl("https://api.torn.com/v2/user/basic"), "https://api.torn.com/v2/user/basic?app=pda");
    assert.equal(tornUrl("https://api.torn.com/v2/user/basic", ""), "https://api.torn.com/v2/user/basic");
  } finally {
    delete process.env.TORN_API_EXTRA;
  }
});

const KEY_ERROR = JSON.stringify({ error: { code: 2, error: "Incorrect key" } });

async function withFetch<T>(status: number, body: string, run: () => Promise<T>): Promise<T> {
  const real = globalThis.fetch;
  globalThis.fetch = (async () => new Response(body, { status })) as unknown as typeof fetch;
  process.env.TORN_API_EXTRA = "app=pda";
  try {
    return await run();
  } finally {
    globalThis.fetch = real;
    delete process.env.TORN_API_EXTRA;
  }
}

test("tornErrorIn reads the code from any body", () => {
  assert.deepEqual(tornErrorIn(KEY_ERROR), { code: 2, error: "Incorrect key" });
  assert.deepEqual(tornErrorIn('{"error":{"code":"5","error":"Too many"}}'), { code: 5, error: "Too many" });
  assert.equal(tornErrorIn('{"profile":{"id":1}}'), undefined);
  assert.equal(tornErrorIn('{"error":"plain"}'), undefined);
  assert.equal(tornErrorIn('{"error":{"error":"no code"}}'), undefined);
  assert.equal(tornErrorIn("<html>502</html>"), undefined);
});

test("getUserBasic keeps Torn's code with 4xx and 5xx", async () => {
  for (const status of [200, 401, 403, 404, 429, 500, 503]) {
    const answer = await withFetch(status, KEY_ERROR, () => getUserBasic("k", 1000));
    assert.deepEqual(answer, { error: { code: 2, error: "Incorrect key" } }, `status ${status}`);
  }
});

test("getUserBasic without an error body", async () => {
  assert.deepEqual(await withFetch(502, "<html>", () => getUserBasic("k", 1000)), { error: { error: "HTTP 502" } });
  assert.deepEqual(await withFetch(200, "<html>", () => getUserBasic("k", 1000)),
    { error: { error: "Non-JSON response from API" } });
  assert.deepEqual(await withFetch(200, '{"profile":{"id":7}}', () => getUserBasic("k", 1000)), { profile: { id: 7 } });
});

test("getUsersForums returns the error of a 403 and throws without one", async () => {
  const blocked = '{"error":{"code":8,"error":"IP block"}}';
  assert.deepEqual(await withFetch(403, blocked, () => getUsersForums("k")), { error: { code: 8, error: "IP block" } });
  await assert.rejects(withFetch(502, "<html>", () => getUsersForums("k")), /status 502/);
});
