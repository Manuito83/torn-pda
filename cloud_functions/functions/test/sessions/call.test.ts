import { beforeEach, mock, test } from "node:test";
import * as assert from "node:assert/strict";
import { existsSync, readFileSync } from "fs";
import * as path from "path";
import * as admin from "firebase-admin";
import { endSigned } from "../../src/sessions/hand_in";
import { reviewTop } from "../../src/sessions/review_runs";
import { CheckerFiles, loadChecker } from "../../src/sessions/checker";
import { BASIC_GRANT } from "../../src/sessions/grants";
import { signedTask } from "../../src/sessions/races";
import { readTake } from "../../src/sessions/take";
import { newTicket, signTicket } from "../../src/sessions/ticket";

// Laps from the private judge tool
const BUILT = path.join(__dirname, "../../../checker");
const golden = process.env.RACE_GOLDEN;
const emulator = process.env.FIRESTORE_EMULATOR_HOST;
const skip = !emulator || golden === undefined || !existsSync(path.join(BUILT, "manifest.json"));
// Own project, other files run alongside
if (!skip && admin.apps.length === 0) admin.initializeApp({ projectId: "demo-race" });

const TASK = "rings_river";
const CONTRACT = "contracts/smuggle_2_night";
const MINUTE = 60 * 1000;
const player = { playerId: 42, name: "Racer", faction: 7 };
const runs = skip ? [] : JSON.parse(readFileSync(golden as string, "utf8")).flights;
const lap = (name: string) => runs.find((f: any) => f.name === name);
const db = () => admin.firestore();
const badge = async () => (await db().doc("badges/42").get()).data();
const checker = () => loadChecker(BUILT) as CheckerFiles;

async function hand(recording: string, claim?: Record<string, unknown>,
  { task = TASK, metar = null as string | null, issuedAt = Date.now() - 10 * MINUTE } = {}) {
  process.env.SQUAWK_TICKET_KEY = "test key";
  const files = checker();
  const ticket = signTicket(newTicket("uid42", 0, task, 0, metar, issuedAt), "test key");
  const take = readTake(recording, files.header)!;
  return endSigned(files, "uid42", player, task, signedTask(files, task)!, take, ticket, claim);
}

async function handContract(claim: Record<string, unknown>) {
  const run = lap("contract_with_ticket");
  mock.timers.enable({ apis: ["Date"], now: run.ticket.issuedAt + 20 * MINUTE });
  try {
    return await hand(run.recording, claim, { task: CONTRACT, ...run.ticket });
  } finally {
    mock.timers.reset();
  }
}

beforeEach(async () => {
  if (skip) return;
  await fetch(`http://${emulator}/emulator/v1/projects/demo-race/databases/(default)/documents`, { method: "DELETE" });
  const files = checker();
  const requires = [TASK, CONTRACT].map((task) => signedTask(files, task)?.requires ?? { badges: [], tasks: [] });
  const result = { score: 100, end: 1, extra: 0, mark: "0000000000000000", format: files.format, at: 1 };
  await db().doc("badges/42").set({
    playerId: 42,
    tasks: Object.fromEntries(requires.flatMap((r) => r.tasks).map((task) => [task, result])),
    grants: Object.fromEntries(Object.keys(files.grants).filter((id) => id !== BASIC_GRANT).map((id) => [id, { at: 1 }])),
    basic: { at: 1 },
  });
  for (let id = 1; id <= 10; id++) await db().doc(`badges/${id}`).set({ playerId: id, points: { total: 1e6 } });
});

const emptyPointsTable = () => Promise.all(Array.from({ length: 10 }, (_, i) => db().doc(`badges/${i + 1}`).delete()));

test("claims off the top ten skip the judge", { skip }, async () => {
  await db().doc(`race_tops/${TASK}_p4`).set({
    entries: Array.from({ length: 10 }, (_, i) => ({ playerId: i + 1, net: 100 + i })),
  });
  const claim = { score: 90, net: 1200, extra: 0, mark: "00000000000000aa" };
  assert.equal((await hand(lap("rings_river_clean").recording, claim)).status, "ok");
  const race = (await badge())?.races?.[TASK];
  assert.equal(race.net, 1200);
  assert.equal(race.mark, "00000000000000aa");
  assert.equal((await db().doc(`race_tops/${TASK}_p4`).get()).get("entries")[0].playerId, 1);
});

const honest = (run: any) => ({
  score: run.expected.score, net: run.expected.net, extra: run.expected.assistSteps, mark: run.expected.print,
});

test("a top ten claim is judged", { skip }, async () => {
  const run = lap("rings_river_clean");
  assert.equal((await hand(run.recording, honest(run))).status, "ok");
  assert.equal((await badge())?.races?.[TASK].net, run.expected.net);
  assert.deepEqual((await db().doc(`race_tops/${TASK}_p4`).get()).get("entries"), [
    { playerId: 42, net: run.expected.net },
  ]);
});

test("a false claim voids the lap and flags", { skip }, async () => {
  const run = lap("rings_river_clean");
  assert.deepEqual(await hand(run.recording, { ...honest(run), net: 900 }), { status: "flagged" });
  const saved = await badge();
  assert.equal(saved?.flagged, true);
  assert.equal(saved?.races, undefined);
  assert.equal((await db().doc(`race_tops/${TASK}_p4`).get()).exists, false);
});

test("an unreadable recording is refused, not flagged", { skip }, async () => {
  const claim = honest(lap("rings_river_clean"));
  assert.deepEqual(await hand(lap("rings_skyline_clean").recording, claim), { status: "rejected" });
  assert.deepEqual(await hand(lap("rings_skyline_clean").recording), { status: "rejected" });
  assert.equal((await badge())?.flagged, undefined);
});

const contractClaim = () => {
  const { expected } = lap("contract_with_ticket");
  return { score: expected.score, extra: expected.assistSteps, mark: expected.print };
};

test("a top contract is judged and stands", { skip }, async () => {
  await emptyPointsTable();
  assert.deepEqual(await handContract(contractClaim()), { status: "ok", points: (await badge())?.points.total });
  assert.equal((await badge())?.tasks[CONTRACT].score, contractClaim().score);
});

test("a false contract claim flags the racer", { skip }, async () => {
  await emptyPointsTable();
  const claim = contractClaim();
  assert.deepEqual(await handContract({ ...claim, score: claim.score + 5 }), { status: "flagged" });
  const saved = await badge();
  assert.equal(saved?.flagged, true);
  assert.equal(saved?.tasks[CONTRACT], undefined);
});

test("a contract below the top skips the judge", { skip }, async () => {
  const claim = { ...contractClaim(), mark: "00000000000000aa" };
  assert.equal((await handContract(claim)).status, "ok");
  assert.equal((await badge())?.tasks[CONTRACT].mark, claim.mark);
});

const keptRuns = async () => (await db().collection("kept_runs").get()).size;

test("an honest contract is reviewed once its racer reaches the top", { skip }, async () => {
  const { points } = await handContract(contractClaim()) as { points: number };
  assert.equal((await badge())?.unchecked[CONTRACT].points, points);
  await emptyPointsTable();
  assert.equal(await reviewTop(checker(), () => true), 1);
  const saved = await badge();
  assert.equal(saved?.points.total, points);
  assert.deepEqual(saved?.unchecked, {});
  assert.equal(saved?.flagged, undefined);
  assert.equal(await keptRuns(), 0);
});

test("a false contract loses its points at the top, and the run before comes back", { skip }, async () => {
  const before = { score: 40, end: 1, extra: 0, mark: "00000000000000bb", format: 4, at: 1 };
  await db().doc("badges/42").set({ tasks: { [CONTRACT]: before }, points: { total: 10, days: {} } }, { merge: true });
  await handContract({ ...contractClaim(), score: 100, mark: "00000000000000aa" });
  assert.ok((await badge())?.points.total > 10);
  await emptyPointsTable();
  await reviewTop(checker(), () => true);
  const saved = await badge();
  assert.equal(saved?.points.total, 10);
  assert.deepEqual(saved?.tasks[CONTRACT], before);
  assert.equal(saved?.flagged, true);
  assert.equal(await keptRuns(), 0);
});

test("a judged run leaves nothing to review", { skip }, async () => {
  const claim = contractClaim();
  await handContract({ ...claim, score: claim.score - 20 });
  await emptyPointsTable();
  assert.equal((await handContract(claim)).status, "ok");
  assert.deepEqual((await badge())?.unchecked, {});
  assert.equal(await keptRuns(), 0);
});

test("a worse honest run does not clear the kept one", { skip }, async () => {
  const claim = contractClaim();
  await handContract({ ...claim, score: 100, mark: "00000000000000aa" });
  const { unchecked } = (await badge())!;
  await handContract({});
  assert.deepEqual((await badge())?.unchecked, unchecked);
  assert.equal(await keptRuns(), 1);
});

test("a recording the judge cannot read is tried three times, never flagged", { skip }, async () => {
  await handContract(contractClaim());
  await emptyPointsTable();
  const kept = (await db().collection("kept_runs").get()).docs[0].ref;
  const recording = Buffer.from((await kept.get()).get("recording"));
  await kept.update({ recording: recording.subarray(0, recording.length - 40) });
  assert.equal(await reviewTop(checker(), () => true), 0);
  assert.equal(await reviewTop(checker(), () => true), 0);
  assert.equal(await reviewTop(checker(), () => true), 1);
  const saved = await badge();
  assert.equal(saved?.points.total, 0);
  assert.equal(saved?.flagged, undefined);
});

test("another build of the judge takes nothing back", { skip }, async () => {
  const { points } = await handContract({ ...contractClaim(), mark: "00000000000000aa" }) as { points: number };
  await emptyPointsTable();
  await reviewTop({ ...checker(), build: "next" }, () => true);
  const saved = await badge();
  assert.equal(saved?.points.total, points);
  assert.equal(saved?.flagged, undefined);
});
