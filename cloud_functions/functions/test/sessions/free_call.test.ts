import { beforeEach, test } from "node:test";
import * as assert from "node:assert/strict";
import { existsSync, mkdtempSync, readFileSync, writeFileSync } from "fs";
import { tmpdir } from "os";
import * as path from "path";
import * as admin from "firebase-admin";
import { CheckerFiles, loadChecker } from "../../src/sessions/checker";
import { FreeContext, judgeWindow, logWindow } from "../../src/sessions/free_call";
import { readFreeJudge, readFreeLog } from "../../src/sessions/free_run";
import { freeLimitsFrom } from "../../src/sessions/free_limits";
import { dayOf } from "../../src/sessions/points";
import { readTake } from "../../src/sessions/take";
import { newTicket, signTicket } from "../../src/sessions/ticket";

// Golden from the private judge tool
const BUILT = path.join(__dirname, "../../../checker");
const golden = process.env.FREE_GOLDEN;
const emulator = process.env.FIRESTORE_EMULATOR_HOST;
const skip = !emulator || golden === undefined || !existsSync(path.join(BUILT, "manifest.json"));
if (!skip && admin.apps.length === 0) admin.initializeApp({ projectId: "demo-free" });

const KEY = "test key";
const MINUTE = 60 * 1000;
const player = { playerId: 42, name: "Racer", faction: 7 };
const runs = skip ? [] : JSON.parse(readFileSync(golden as string, "utf8")).flights;
const [island, parked] = runs;
const issuedAt: number = island?.ticket.issuedAt;
const ticket = skip ? "" : signTicket(newTicket("uid42", 42, "free", 7, island.ticket.metar, issuedAt), KEY);

const context = (minutes: number): FreeContext => ({
  uid: "uid42", player, key: KEY, now: issuedAt + minutes * MINUTE, limits: freeLimitsFrom(undefined),
});
const log = (run: any, windowId: number, over: Record<string, unknown> = {}) => readFreeLog({
  ticket, windowId, airSeconds: run.tally.airSeconds, samples: run.samples, digest: run.tally.digest,
  start: run.start, ...over,
})!;
const window = (windowId: number, run: any) => readFreeJudge({ ticket, windowId, start: run.start })!;
const judge = (checker: CheckerFiles, minutes: number, windowId: number, run: any, recording: string) =>
  judgeWindow(context(minutes), window(windowId, run), { checker, take: readTake(recording, checker.header)! });
const badge = async () => (await admin.firestore().doc("badges/42").get()).data();
const windowsLogged = async () => (await admin.firestore().collection("free_tickets").get()).docs[0].get("windows");
const windowOf = async (id: string) => (await windowsLogged())[id];

beforeEach(async () => {
  if (skip) return;
  await fetch(`http://${emulator}/emulator/v1/projects/demo-free/databases/(default)/documents`, { method: "DELETE" });
});

test("two golden windows log and judge", { skip }, async () => {
  const checker = loadChecker(BUILT) as CheckerFiles;
  assert.deepEqual(await logWindow(context(21), checker, log(island, 0), 0.5), { status: "ok", wanted: true });
  assert.deepEqual(await logWindow(context(21), checker, log(island, 0), 0.5), { status: "ok", wanted: true });
  assert.deepEqual(await logWindow(context(21), checker, log(island, 5), 0.5), { status: "rejected", wanted: false });
  assert.equal((await badge())?.free.seconds, 0);
  assert.deepEqual(await judge(checker, 22, 0, island, island.recording), { status: "ok", points: 10 + 4 });
  assert.deepEqual(await logWindow(context(22), checker, log(island, 0), 0.5), { status: "ok", wanted: false });

  assert.deepEqual(await logWindow(context(42), checker, log(parked, 1), 0.1), { status: "ok", wanted: true });
  assert.deepEqual(await judge(checker, 43, 1, parked, parked.recording), { status: "ok", points: 0 });
  assert.deepEqual(await judge(checker, 43, 1, parked, parked.recording), { status: "rejected" });

  const saved = await badge();
  assert.equal(saved?.free.seconds, 469);
  assert.equal(saved?.free.minutes, 7);
  assert.deepEqual(saved?.free.places, ["11L/29R"]);
  assert.equal(saved?.free.territories, island.tally.territories);
  assert.equal(saved?.free.flagged, false);
  assert.equal(saved?.points.total, 14);
  assert.deepEqual(saved?.flownDays, [20261204]);
  assert.deepEqual(Object.keys(await windowsLogged()), ["0", "1"]);
});

test("a false log is refused, a swapped recording flags", { skip }, async () => {
  const checker = loadChecker(BUILT) as CheckerFiles;
  const off = { airSeconds: island.tally.airSeconds + 60 };
  assert.deepEqual(await logWindow(context(21), checker, log(island, 0, off), 0.5), { status: "rejected", wanted: false });
  assert.deepEqual(await logWindow(context(3), checker, log(island, 0), 0.5), { status: "ok", wanted: true });
  assert.equal((await windowOf("0")).seconds, 185);

  assert.deepEqual(await judge(checker, 22, 0, island, parked.recording), { status: "flagged" });
  const saved = await badge();
  assert.equal(saved?.free.seconds, 0);
  assert.equal(saved?.free.flagged, true);
  assert.deepEqual(saved?.free.places, []);
  assert.equal(saved?.points, undefined);
});

test("a broken judge rejects without flagging", { skip }, async () => {
  const checker = loadChecker(BUILT) as CheckerFiles;
  assert.deepEqual(await logWindow(context(21), checker, log(island, 0), 0.5), { status: "ok", wanted: true });
  const throwing = path.join(mkdtempSync(path.join(tmpdir(), "free-judge-")), "checker.js");
  writeFileSync(throwing, `globalThis.freeCheck = () => () => { throw new Error("judge broke"); };`);
  assert.deepEqual(await judge({ ...checker, checker: throwing }, 22, 0, island, island.recording), { status: "rejected" });
  assert.equal((await windowOf("0")).judged, "rejected");
  assert.deepEqual(await judge(checker, 23, 0, island, island.recording), { status: "rejected" });
  const saved = await badge();
  assert.equal(saved?.free.seconds, 0);
  assert.equal(saved?.free.flagged, false);
  assert.equal(saved?.free.days?.[`${dayOf(issuedAt)}`]?.judged ?? 0, 0);
});

test("below the top a window counts unjudged", { skip }, async () => {
  const checker = loadChecker(BUILT) as CheckerFiles;
  for (let id = 1; id <= 10; id++) {
    await admin.firestore().doc(`badges/${id}`).set({ points: { total: 1e6 }, free: { minutes: 1e6 } });
  }
  assert.deepEqual(await logWindow(context(21), checker, log(island, 0), 0), { status: "ok", wanted: false });
  const saved = await badge();
  assert.equal(saved?.free.seconds, 469);
  assert.deepEqual(saved?.free.places, ["11L/29R"]);
  assert.equal(saved?.points.total, 10 + 4);
});

test("a window logged twice at once counts once", { skip }, async () => {
  const checker = loadChecker(BUILT) as CheckerFiles;
  const both = await Promise.all([0, 1].map(() => logWindow(context(21), checker, log(island, 0), 0.5)));
  assert.deepEqual(both, [{ status: "ok", wanted: true }, { status: "ok", wanted: true }]);
  assert.deepEqual(Object.keys(await windowsLogged()), ["0"]);
});

test("missing bundle keeps the time, newer format does not", { skip }, async () => {
  const checker = loadChecker(BUILT) as CheckerFiles;
  assert.deepEqual(await logWindow(context(21), checker, log(island, 0), 0.5), { status: "ok", wanted: true });
  assert.deepEqual(await judgeWindow(context(22), window(0, island), undefined), { status: "ok", points: 0 });
  assert.equal((await windowOf("0")).judged, "kept");
  assert.equal((await badge())?.free.seconds, 469);

  assert.deepEqual(await logWindow(context(42), checker, log(parked, 1), 0), { status: "ok", wanted: true });
  const take = readTake(parked.recording, checker.header)!;
  const newer = { checker, take: { ...take, format: checker.format + 1 } };
  assert.deepEqual(await judgeWindow(context(43), window(1, parked), newer), { status: "rejected" });
  assert.equal((await windowOf("1")).judged, "rejected");
  const saved = await badge();
  assert.equal(saved?.free.seconds, 469);
  assert.equal(saved?.free.flagged, false);
  assert.deepEqual(saved?.free.places, []);
});

test("with no judging left, points that reach the top wait", { skip }, async () => {
  const checker = loadChecker(BUILT) as CheckerFiles;
  const day = dayOf(issuedAt + 21 * MINUTE);
  await admin.firestore().doc("badges/42").set({ free: { days: { [day]: { seconds: 0, judged: 5 } } } });
  assert.deepEqual(await logWindow(context(21), checker, log(island, 0), 0), { status: "ok", wanted: false });
  const saved = await badge();
  assert.equal(saved?.points, undefined);
  assert.deepEqual(saved?.free.places, []);
  assert.equal(saved?.free.seconds, 469);
});
