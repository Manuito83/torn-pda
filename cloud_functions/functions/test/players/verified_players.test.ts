import { afterEach, beforeEach, test } from "node:test";
import * as assert from "node:assert/strict";
import * as admin from "firebase-admin";
import { pauseOversized } from "../../src/players/player_docs";
import { verifyAfterWrite, verifyReason } from "../../src/players/verified_players";
import { retryVerifications } from "../../src/players/verify_retries";

const emulator = process.env.FIRESTORE_EMULATOR_HOST;
const skip = !emulator;
if (!skip && admin.apps.length === 0) admin.initializeApp({ projectId: "demo-players" });

const HOUR = 3600_000;
const OLD_KEY = "a".repeat(16);
const NEW_KEY = "b".repeat(16);
const verified = { verifiedPlayerId: 1, verifiedFaction: 9, verifiedName: "Ana", verifiedAt: 1000 };
const realFetch = global.fetch;
let asked = 0;
let answer: unknown;

const doc = (path: string) => admin.firestore().doc(path);
const player = async () => (await doc("players/phone").get()).data();
const fill = (pool: string) => doc(`rate_limits/verify_${pool}_total`).set({ windowStart: Date.now(), count: 300 });

async function write(before: any, after: any) {
  await doc("players/phone").set(after);
  return verifyAfterWrite("phone", before, after);
}

beforeEach(async () => {
  if (skip) return;
  process.env.TORN_API_EXTRA = "x=1";
  asked = 0;
  answer = { player_id: 1, name: "Ana", faction: { faction_id: 9 } };
  await realFetch(`http://${emulator}/emulator/v1/projects/demo-players/databases/(default)/documents`, { method: "DELETE" });
  global.fetch = (async () => {
    asked++;
    return new Response(JSON.stringify(answer));
  }) as typeof fetch;
});

afterEach(() => {
  global.fetch = realFetch;
});

test("what each player write needs", () => {
  const before = { apiKey: OLD_KEY, active: true, ...verified };
  const reason = (after: object) => verifyReason("phone", before, { ...before, ...after });
  assert.equal(reason({}), undefined);
  assert.equal(reason({ apiKey: NEW_KEY }), "key");
  assert.equal(reason({ faction: 3 }), "check");
  assert.equal(reason({ active: false }), undefined);
  assert.equal(reason({ apiKey: NEW_KEY, active: false }), "clear");
  assert.equal(reason({ apiKey: "short" }), "clear");
  for (const apiKey of [NaN, 5, null, ""]) assert.equal(reason({ apiKey }), "clear");
  assert.equal(verifyReason("phone", {}, { apiKey: "short" }), undefined);
});

test("an unusable key clears without asking Torn", { skip }, async () => {
  const before = { apiKey: OLD_KEY, active: true, ...verified };
  for (const change of [{ apiKey: "short" }, { apiKey: NaN }, { apiKey: NEW_KEY, active: false }]) {
    assert.equal(await write(before, { ...before, ...change }), "cleared");
    assert.equal((await player())?.verifiedPlayerId, undefined);
  }
  assert.equal(asked, 0);
  assert.equal((await admin.firestore().collection("rate_limits").get()).size, 0);
});

test("a check newer than the write stays", { skip }, async () => {
  const before = { apiKey: OLD_KEY, active: true, ...verified };
  await doc("players/phone").set({ ...before, verifiedAt: 2000 });
  assert.equal(await verifyAfterWrite("phone", before, { ...before, apiKey: "" }), "stale");
  assert.equal((await player())?.verifiedPlayerId, 1);
});

test("new players do not use up the checks of known ones", { skip }, async () => {
  await fill("new");
  const before = { apiKey: OLD_KEY, ...verified };
  assert.equal(await write(before, { ...before, apiKey: NEW_KEY }), "verified");
  assert.equal(await write({}, { apiKey: NEW_KEY }), "unavailable");
  assert.equal(asked, 1);
});

test("a key changed at a full hour is verified later", { skip }, async () => {
  await fill("known");
  const before = { apiKey: OLD_KEY, ...verified };
  await write(before, { ...before, apiKey: NEW_KEY });
  assert.equal((await player())?.verifiedPlayerId, undefined);

  await retryVerifications();
  assert.equal(asked, 0);
  await doc("rate_limits/verify_known_total").update({ windowStart: Date.now() - HOUR });
  await retryVerifications();
  assert.equal((await player())?.verifiedPlayerId, 1);
  assert.equal((await admin.firestore().collection("verify_pending").get()).size, 0);
});

test("a check without an answer waits for the next one", { skip }, async () => {
  answer = { error: { code: 17, error: "Backend error" } };
  await doc("players/phone").set({ apiKey: NEW_KEY });
  await doc("verify_pending/phone").set({ new: 1, since: Date.now() });
  await retryVerifications();
  assert.ok((await doc("verify_pending/phone").get()).get("new") > 1);

  answer = { error: { code: 2, error: "Incorrect key" } };
  await retryVerifications();
  assert.equal((await doc("verify_pending/phone").get()).exists, false);
});

test("retries stop while Torn is down", { skip }, async () => {
  answer = { error: { code: 17, error: "Backend error" } };
  const since = Date.now();
  for (const pool of ["known", "new"]) {
    for (let i = 1; i <= 5; i++) {
      await doc(`players/${pool}${i}`).set({ apiKey: NEW_KEY });
      await doc(`verify_pending/${pool}${i}`).set({ [pool]: i, since });
    }
  }
  await retryVerifications();
  assert.equal(asked, 6);
  for (const pool of ["known", "new"]) {
    const line = await admin.firestore().collection("verify_pending").orderBy(pool).get();
    assert.deepEqual(line.docs.map((mark) => mark.id), [4, 5, 1, 2, 3].map((i) => `${pool}${i}`));
  }
});

test("only an oversized player is paused", { skip }, async () => {
  const alerts = Object.fromEntries(Array.from({ length: 400 }, (_, i) => [`arg-Item ${i}`, Date.now()]));
  const save = async (restockActiveAlerts: object) => {
    const data = { active: true, restockActiveAlerts };
    await doc("players/phone").set(data);
    await pauseOversized("phone", data);
    return (await player())?.active;
  };
  assert.equal(await save(alerts), true);
  assert.equal(await save({ list: Array(60000).fill(0) }), false);
});
