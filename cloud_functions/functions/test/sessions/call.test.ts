import { beforeEach, mock, test } from "node:test";
import * as assert from "node:assert/strict";
import { existsSync, readFileSync } from "fs";
import * as path from "path";
import * as admin from "firebase-admin";
import { endSigned } from "../../src/sessions/hand_in";
import { CheckerFiles, loadChecker } from "../../src/sessions/checker";
import { BASIC_GRANT } from "../../src/sessions/grants";
import { signedTask } from "../../src/sessions/races";
import { readTake } from "../../src/sessions/take";
import { newTicket, signTicket } from "../../src/sessions/ticket";

// Laps from tool/exam_judge/race_flight.dart
const BUILT = path.join(__dirname, "../../../checker");
const golden = process.env.RACE_GOLDEN;
const emulator = process.env.FIRESTORE_EMULATOR_HOST;
const skip = !emulator || golden === undefined || !existsSync(path.join(BUILT, "manifest.json"));
// Own project, other files run alongside
if (!skip && admin.apps.length === 0) admin.initializeApp({ projectId: "demo-race" });

const TASK = "rings_river";
const CONTRACT = "contracts/smuggle_2_night";
const MINUTE = 60 * 1000;
const player = { playerId: 42, name: "Pilot", faction: 7 };
const flights = skip ? [] : JSON.parse(readFileSync(golden as string, "utf8")).flights;
const lap = (name: string) => flights.find((f: any) => f.name === name);
const db = () => admin.firestore();
const badge = async () => (await db().doc("badges/42").get()).data();
const checker = () => loadChecker(BUILT) as CheckerFiles;

async function hand(recording: string, claim?: Record<string, unknown>,
  { task = TASK, metar = null as string | null, issuedAt = Date.now() - 10 * MINUTE } = {}) {
  process.env.FLIGHT_TICKET_KEY = "test key";
  const files = checker();
  const ticket = signTicket(newTicket("uid42", 0, task, 0, metar, issuedAt), "test key");
  const take = readTake(recording, files.header)!;
  return endSigned(files, "uid42", player, task, signedTask(files, task)!, take, ticket, claim);
}

async function handContract(claim: Record<string, unknown>) {
  const flight = lap("contract_with_ticket");
  mock.timers.enable({ apis: ["Date"], now: flight.ticket.issuedAt + 20 * MINUTE });
  try {
    return await hand(flight.recording, claim, { task: CONTRACT, ...flight.ticket });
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
  await db().doc(`race_tops/${TASK}_p3`).set({
    entries: Array.from({ length: 10 }, (_, i) => ({ playerId: i + 1, net: 100 + i })),
  });
  const claim = { score: 90, net: 1200, extra: 0, mark: "00000000000000aa" };
  assert.equal((await hand(lap("rings_river_clean").recording, claim)).status, "ok");
  const race = (await badge())?.races?.[TASK];
  assert.equal(race.net, 1200);
  assert.equal(race.mark, "00000000000000aa");
  assert.equal((await db().doc(`race_tops/${TASK}_p3`).get()).get("entries")[0].playerId, 1);
});

const honest = (flight: any) => ({
  score: flight.expected.score, net: flight.expected.net, extra: flight.expected.assistSteps, mark: flight.expected.print,
});

test("a top ten claim is judged", { skip }, async () => {
  const flight = lap("rings_river_clean");
  assert.equal((await hand(flight.recording, honest(flight))).status, "ok");
  assert.equal((await badge())?.races?.[TASK].net, flight.expected.net);
  assert.deepEqual((await db().doc(`race_tops/${TASK}_p3`).get()).get("entries"), [
    { playerId: 42, net: flight.expected.net },
  ]);
});

test("a false claim voids the lap and flags", { skip }, async () => {
  const flight = lap("rings_river_clean");
  assert.deepEqual(await hand(flight.recording, { ...honest(flight), net: 900 }), { status: "flagged" });
  const saved = await badge();
  assert.equal(saved?.flagged, true);
  assert.equal(saved?.races, undefined);
  assert.equal((await db().doc(`race_tops/${TASK}_p3`).get()).exists, false);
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

test("a false contract claim flags the pilot", { skip }, async () => {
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
