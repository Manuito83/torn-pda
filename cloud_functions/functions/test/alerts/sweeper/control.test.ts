import { test } from "node:test";
import * as assert from "node:assert/strict";
import * as admin from "firebase-admin";
import { controlFrom, functionsOwnPass, functionsSweep, leaseFrom } from "../../../src/alerts/sweeper/control";

const NOW = 1795000000000;
const sweeperOwns = controlFrom({ owner: "sweeper", owner_since: NOW - 600000, interval_s: 180 });

test("functions sweep when there is no control or it names them", () => {
  assert.deepEqual(functionsSweep({ control: null, lease: null }, NOW), { sweep: true });
  const expired = leaseFrom({ holder: "vm-1", expires_at: NOW - 1 });
  for (const control of [controlFrom({ owner: "functions" }), controlFrom({ owner: "Sweeper" }), null]) {
    assert.deepEqual(functionsSweep({ control, lease: null }, NOW), { sweep: true });
    assert.deepEqual(functionsSweep({ control, lease: expired }, NOW), { sweep: true });
  }
});

test("functions wait while a sweeper still holds the lease", () => {
  for (const expires_at of [NOW, NOW + 60000]) {
    const lease = leaseFrom({ holder: "vm-1", expires_at });
    const decision = functionsSweep({ control: controlFrom({ owner: "functions" }), lease }, NOW);
    assert.equal(decision.sweep, false);
    assert.match(decision.note ?? "", /sweeper still holds the lease/);
  }
});

test("functions skip while the sweeper lease is alive", async () => {
  const lease = leaseFrom({ holder: "vm-1", expires_at: NOW + 1 });
  assert.equal(functionsSweep({ control: sweeperOwns, lease }, NOW).sweep, false);
  assert.equal(functionsSweep({ control: sweeperOwns, lease: leaseFrom({ holder: "vm-1", expires_at: NOW }) }, NOW).sweep, false);

  const docs: Record<string, object> = {
    control: { owner: "sweeper", trace_percent: 250, v2_percent: 5 },
    lease: { holder: "vm-1", expires_at: Date.now() + 60000 },
  };
  const db = {
    collection: () => ({ doc: (id: string) => id }),
    getAll: async (...ids: string[]) => ids.map((id) => ({ data: () => docs[id] })),
  } as unknown as admin.firestore.Firestore;
  assert.deepEqual(await functionsOwnPass("iOS", db), { sweep: false, tracePercent: 100, v2Percent: 5 });
});

test("the v2 comparison is off by default and capped", () => {
  const counts = [undefined, "50", -3, NaN, 7.9, 5000].map((v2_shadow_count) => controlFrom({ v2_shadow_count })?.v2_shadow_count);
  assert.deepEqual(counts, [0, 0, 0, 0, 7, 100]);
});

test("functions take over when the lease expired or is missing", () => {
  for (const lease of [
    leaseFrom({ holder: "vm-1", expires_at: NOW - 1 }),
    leaseFrom({ holder: "vm-1", expires_at: String(NOW + 60000) }),
    leaseFrom({ holder: "vm-1", expires_at: NaN }),
    leaseFrom({ holder: "vm-1", expires_at: Infinity }),
    leaseFrom({ holder: "vm-1", expires_at: 9e15 }),
    null,
  ]) {
    const decision = functionsSweep({ control: sweeperOwns, lease }, NOW);
    assert.equal(decision.sweep, true);
    assert.ok(decision.note);
  }
});

test("functions sweep when ownership is unreadable", async () => {
  assert.equal(functionsSweep(undefined, NOW).sweep, true);
  const failing = {
    collection: () => ({ doc: (id: string) => id }),
    getAll: async () => {
      throw new Error("UNAVAILABLE");
    },
  } as unknown as admin.firestore.Firestore;
  assert.deepEqual(await functionsOwnPass("iOS", failing), { sweep: true, tracePercent: 0, v2Percent: 0 });
});

test("bad control values fall back to safe ones", () => {
  const control = controlFrom({ send: "true", write: 1, interval_s: 10, concurrency: -5, max_pass_ratio: NaN, auto_back: "no" });
  assert.deepEqual(
    [control?.send, control?.write, control?.interval_s, control?.concurrency, control?.max_pass_ratio, control?.auto_back],
    [false, false, 60, 500, 0.8, true]
  );
  assert.equal(controlFrom({ interval_s: 86400 })?.interval_s, 600);
});

test("a lease too far ahead does not stop the functions", () => {
  const farLease = leaseFrom({ holder: "vm-1", expires_at: NOW + 365 * 24 * 3600000 });
  for (const control of [controlFrom({ owner: "functions" }), sweeperOwns]) {
    const decision = functionsSweep({ control, lease: farLease }, NOW);
    assert.equal(decision.sweep, true);
    assert.match(decision.note ?? "", /too far ahead/);
  }
  const longest = leaseFrom({ holder: "vm-1", expires_at: NOW + 2 * 600000 });
  assert.equal(functionsSweep({ control: controlFrom({ owner: "sweeper", interval_s: 86400 }), lease: longest }, NOW).sweep, false);
});

test("a lease taken at 600 s still stops the functions after a lower interval", () => {
  const lease = leaseFrom({ holder: "vm-1", expires_at: NOW + 2 * 600000 });
  for (const owner of ["sweeper", "functions"]) {
    assert.equal(functionsSweep({ control: controlFrom({ owner, owner_since: NOW - 600000, interval_s: 60 }), lease }, NOW).sweep, false);
  }
});
