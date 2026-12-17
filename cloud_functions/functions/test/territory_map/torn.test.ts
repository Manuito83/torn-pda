import { test } from "node:test";
import * as assert from "node:assert/strict";
import { TornClient, TornError, attemptTimeout } from "../../src/territory_map/torn";
import { MapState } from "../../src/territory_map/types";

const NOW = 1793836800 + 300;

test("attemptTimeout", () => {
  assert.equal(attemptTimeout(40000, 0), 20000);
  assert.equal(attemptTimeout(40000, 39900), 15100);
  assert.equal(attemptTimeout(40000, 90000), 1);
});

function client(status: number, body: string) {
  const state = { pause_until: 0, calls: { day: "", n: 0 } } as MapState;
  const calls: string[] = [];
  const fetcher = (async (url: string) => {
    calls.push(url);
    return new Response(body, { status });
  }) as unknown as typeof fetch;
  const torn = new TornClient("key", "", state, NOW, NOW * 1000 + 60_000, () => NOW * 1000, fetcher);
  return { state, calls, torn };
}

const failure = (code: number) => JSON.stringify({ error: { code, error: "x" } });

async function codeOf(status: number, code: number) {
  const c = client(status, failure(code));
  const error = await c.torn.get("faction/1/territorywarreport").catch((e) => e);
  assert.ok(error instanceof TornError, `status ${status} code ${code}`);
  assert.equal(c.calls.length, 1);
  return { error, pause: Math.max(0, c.state.pause_until - NOW) };
}

test("a 404 with Torn's code 6 is a TornError that pauses nothing", async () => {
  for (const code of [6, 30, 33]) {
    const { error, pause } = await codeOf(404, code);
    assert.equal(error.code, code);
    assert.equal(pause, 0);
  }
});

test("pauses by code, whatever the HTTP status", async () => {
  for (const status of [200, 401, 403, 429]) {
    assert.equal((await codeOf(status, 5)).pause, 60);
    assert.equal((await codeOf(status, 14)).pause, 3600);
    for (const code of [2, 13, 18]) assert.equal((await codeOf(status, code)).pause, 15 * 60);
  }
  assert.equal((await codeOf(403, 8)).pause, 15 * 60);
});

test("a 5xx or 429 without a pausing code is retried once", async () => {
  const c = client(503, failure(9));
  await assert.rejects(c.torn.get("faction/rackets"), /HTTP 503/);
  assert.equal(c.calls.length, 2);
});

test("a 200 with an error that has no code is still a TornError", async () => {
  const c = client(200, '{"error":"x"}');
  const error = await c.torn.get("faction/rackets").catch((e) => e);
  assert.ok(error instanceof TornError);
  assert.equal(c.calls.length, 1);
});

test("a 4xx without a body keeps its plain error", async () => {
  const c = client(404, "<html>");
  await assert.rejects(c.torn.get("faction/rackets"), /HTTP 404/);
  assert.equal(c.calls.length, 1);
});
