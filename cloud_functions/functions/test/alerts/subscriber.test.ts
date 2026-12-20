import { test } from "node:test";
import * as assert from "node:assert/strict";
import * as admin from "firebase-admin";
import { SUBSCRIBER_QUERIES, readSubscribers } from "../../src/alerts/pass";
import { SUBSCRIBER_FIELDS } from "../../src/alerts/subscriber";

const skip = !process.env.FIRESTORE_EMULATOR_HOST;
if (!skip && admin.apps.length === 0) admin.initializeApp({ projectId: "demo-subscribers" });

const saved = Object.fromEntries(SUBSCRIBER_FIELDS.map((field) => [field, `${field} value`]));
const inQueries: Record<string, any> = { active: true, alertsEnabled: true, platform: "android" };

test("the pass reads every field its checks use", { skip }, async () => {
  const players = admin.firestore().collection("players");
  for (const level of [10, 50, 60]) {
    await players.doc(`p${level}`).set({ ...saved, ...inQueries, level, notes: Array(1000).fill(0) });
  }
  const [high] = SUBSCRIBER_QUERIES.filter((query) => query.label === "Android High");
  assert.deepEqual(await readSubscribers(high), [{ ...saved, uid: "p50" }, { ...saved, uid: "p60" }]);
});
