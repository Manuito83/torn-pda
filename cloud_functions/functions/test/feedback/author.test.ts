import { afterEach, beforeEach, test } from "node:test";
import * as assert from "node:assert/strict";
import * as admin from "firebase-admin";
import { setPinFromApp } from "../../src/feedback/auth";
import { mine } from "../../src/feedback/mine";
import { get } from "../../src/feedback/reads";
import { verifyPlayer } from "../../src/players/verified_players";

const emulator = process.env.FIRESTORE_EMULATOR_HOST;
const skip = !emulator;
if (!skip && admin.apps.length === 0) admin.initializeApp({ projectId: "demo-feedback" });
const db = () => admin.firestore();

const HOUR = 3600_000;
const realFetch = global.fetch;
let asked = 0;

function torn(answer: unknown) {
  global.fetch = (async (url: string) => {
    if (!`${url}`.includes("comment=PDA-Profile")) throw new Error("not the key check");
    asked++;
    if (answer === undefined) throw new Error("down");
    return new Response(JSON.stringify(answer));
  }) as typeof fetch;
}
const checkedAgo = (hours: number) => db().doc("players/phone").set({
  apiKey: "key", verifiedPlayerId: 1, verifiedName: "Ana", verifiedFaction: 0, verifiedAt: Date.now() - hours * HOUR,
});
const call = (callable: any, data = {}) => callable.run({ auth: { uid: "phone" }, data });
const reasonOf = (promise: Promise<unknown>) => promise.then(() => "ok", (e: any) => e.details?.reason ?? e.code);
const saved = async () => (await db().doc("players/phone").get()).data();

beforeEach(async () => {
  if (skip) return;
  process.env.TORN_API_EXTRA = "x=1";
  asked = 0;
  await realFetch(`http://${emulator}/emulator/v1/projects/demo-feedback/databases/(default)/documents`, { method: "DELETE" });
  await db().doc("feedback/open").set({ visibility: "public", title: "Open", authorPlayerId: 2 });
  await db().doc("feedback/report").set({ visibility: "report", report: true, title: "Mine", authorPlayerId: 1 });
});

afterEach(() => {
  global.fetch = realFetch;
});

test("a good answer is not asked again", { skip }, async () => {
  torn({ player_id: 1, name: "Ana", faction: { faction_id: 0 } });
  await checkedAgo(7);
  assert.equal((await call(get, { feedbackId: "report" })).feedback.title, "Mine");
  await call(mine);
  assert.equal(asked, 1);
});

test("Torn down keeps the last check for a day", { skip }, async () => {
  torn(undefined);
  await checkedAgo(7);
  assert.equal(await reasonOf(call(mine)), "ok");
  await checkedAgo(25);
  assert.equal(await reasonOf(call(mine)), "torn_unavailable");
});

test("public items stay readable while Torn is down", { skip }, async () => {
  torn(undefined);
  await checkedAgo(25);
  assert.equal((await call(get, { feedbackId: "open" })).feedback.title, "Open");
  assert.equal(await reasonOf(call(get, { feedbackId: "report" })), "torn_unavailable");
});

test("a rejected key only reads public items", { skip }, async () => {
  torn({ error: { code: 2, error: "Incorrect key" } });
  await checkedAgo(7);
  assert.equal(await reasonOf(call(mine)), "not_verified");
  assert.equal((await saved())?.verifiedPlayerId, undefined);
  assert.equal(await reasonOf(call(get, { feedbackId: "open" })), "ok");
  assert.equal(await reasonOf(call(get, { feedbackId: "report" })), "not_verified");
});

test("an answer without player id changes nothing", { skip }, async () => {
  torn({ name: "Ana" });
  await checkedAgo(25);
  const before = await saved();
  assert.equal(await reasonOf(call(mine)), "torn_unavailable");
  assert.deepEqual(await saved(), before);
});

test("a new key without an answer drops the old player", { skip }, async () => {
  torn({ name: "Ana" });
  await checkedAgo(1);
  assert.equal(await verifyPlayer("phone", "key", 1, true), "unavailable");
  assert.equal((await saved())?.verifiedPlayerId, undefined);
});

test("the hourly checks of a player run out", { skip }, async () => {
  torn(undefined);
  await checkedAgo(25);
  await db().doc("rate_limits/verify_phone").set({ windowStart: Date.now(), count: 10 });
  assert.equal(await reasonOf(call(mine)), "rate_limited");
});

test("a first PIN asks Torn once and needs its answer", { skip }, async () => {
  torn(undefined);
  await checkedAgo(7);
  assert.equal(await reasonOf(call(setPinFromApp, { newPin: "123456" })), "torn_unavailable");
  assert.equal(asked, 1);
  assert.equal((await db().doc("feedback_pins/1").get()).exists, false);
});
