import { afterEach, beforeEach, test } from "node:test";
import * as assert from "node:assert/strict";
import * as admin from "firebase-admin";
import { requireAuthor } from "../../src/feedback/author";
import { recheckSaved } from "../../src/sessions/call";

const emulator = process.env.FIRESTORE_EMULATOR_HOST;
const skip = !emulator;
if (!skip && admin.apps.length === 0) admin.initializeApp({ projectId: "demo-recheck" });

const DAY = 24 * 3600_000;
const realFetch = global.fetch;
let answer: unknown;
let asked = 0;

const checkedAgo = (days: number) => admin.firestore().doc("players/phone").set({
  apiKey: "a".repeat(16), verifiedPlayerId: 1, verifiedName: "Ana", verifiedFaction: 0, verifiedAt: Date.now() - days * DAY,
});
const reasonOf = (promise: Promise<unknown>) => promise.then(() => "ok", (e: any) => e.details?.reason ?? `${e}`);

beforeEach(async () => {
  if (skip) return;
  process.env.TORN_API_EXTRA = "x=1";
  asked = 0;
  answer = undefined;
  await realFetch(`http://${emulator}/emulator/v1/projects/demo-recheck/databases/(default)/documents`, { method: "DELETE" });
  global.fetch = (async () => {
    asked++;
    if (answer === undefined) throw new Error("down");
    return new Response(JSON.stringify(answer));
  }) as typeof fetch;
});

afterEach(() => {
  global.fetch = realFetch;
});

test("a session starts while Torn is down", { skip }, async () => {
  await checkedAgo(20);
  assert.equal(await reasonOf(recheckSaved("phone")), "ok");
  assert.equal(asked, 1);
});

test("a full cap does not stop a session", { skip }, async () => {
  await checkedAgo(20);
  await admin.firestore().doc("rate_limits/session_recheck_total").set({ windowStart: Date.now(), count: 600 });
  assert.equal(await reasonOf(recheckSaved("phone")), "ok");
  assert.equal(asked, 0);
});

test("a rejected key clears the player and the session starts", { skip }, async () => {
  answer = { error: { code: 2, error: "Incorrect key" } };
  await checkedAgo(20);
  assert.equal(await reasonOf(recheckSaved("phone")), "ok");
  assert.equal((await admin.firestore().doc("players/phone").get()).get("verifiedPlayerId"), undefined);
  assert.equal(await reasonOf(requireAuthor("phone")), "not_verified");
});

test("a session starts when the player cannot be read", { skip }, async (t) => {
  t.mock.method(admin.firestore(), "collection", () => {
    throw new Error("unavailable");
  });
  assert.equal(await reasonOf(recheckSaved("phone")), "ok");
});

test("players never verified start without a check", { skip }, async () => {
  assert.equal(await reasonOf(recheckSaved("phone")), "ok");
  assert.equal(asked, 0);
});

test("a finished session keeps the saved player", { skip }, async () => {
  await checkedAgo(20);
  assert.equal((await requireAuthor("phone")).playerId, 1);
  assert.equal(asked, 0);
});
