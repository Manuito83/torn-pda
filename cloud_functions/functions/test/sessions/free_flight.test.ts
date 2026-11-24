import { test } from "node:test";
import * as assert from "node:assert/strict";
import { FreeSummary, TIMED_OUT } from "../../src/sessions/checker";
import {
  FreeWindow, creditedSeconds, freeBadgeFrom, isFlownDay, judgeRejection, logRejection, readFreeLog, repeatedLog,
  skippedRun, verdictOf, wantReason, withCreditedTime, withJudgeSpent, withJudgedWindow, withLoggedWindow,
} from "../../src/sessions/free_flight";
import { FREE_LIMITS, freeLimitsFrom } from "../../src/sessions/free_limits";

const NOW = Date.UTC(2026, 11, 5, 15);
const TODAY = 20261205;
const MINUTE = 60 * 1000;
const limits = freeLimitsFrom(undefined);
const fresh = freeBadgeFrom(undefined, NOW);
const issued = (at: number) => ({ issuedAt: at, expiresAt: at + 60 * MINUTE });
const bits = (...bytes: number[]) => Buffer.from(bytes).toString("base64");
const summary = (over: Partial<FreeSummary> = {}): FreeSummary => ({
  places: [], territories: bits(0, 0), territoryCount: 0, airSeconds: 600, digest: "a4e96431a15caaf7", ...over,
});
const window = (over: Partial<FreeWindow> = {}): FreeWindow => ({
  digest: "a4e96431a15caaf7", start: "{\"x\":1}", seconds: 600, day: 20261205, wanted: true, ...over,
});

test("credited time never passes the window or the clock", () => {
  assert.equal(creditedSeconds(600, fresh, issued(NOW - 30 * MINUTE), NOW, limits), 600);
  assert.equal(creditedSeconds(1500, fresh, issued(NOW - 50 * MINUTE), NOW, limits), 20 * 60);
  assert.equal(creditedSeconds(600, { ...fresh, until: NOW - 5 * MINUTE }, issued(NOW - 10 * MINUTE), NOW, limits), 305);
  assert.equal(creditedSeconds(600, { ...fresh, until: NOW + 5 * MINUTE }, issued(NOW - 10 * MINUTE), NOW, limits), 0);
  assert.equal(creditedSeconds(600, { ...fresh, until: NOW - 12 * MINUTE }, issued(NOW - 70 * MINUTE), NOW, limits), 125);
});

test("two tickets at once pay real time only", () => {
  const first = issued(NOW), second = issued(NOW + MINUTE);
  const one = creditedSeconds(1200, fresh, first, NOW + 20 * MINUTE, limits);
  const after = withLoggedWindow(fresh, one, false, first, NOW + 20 * MINUTE);
  const two = creditedSeconds(1200, after, second, NOW + 21 * MINUTE, limits);
  const both = withLoggedWindow(after, two, false, second, NOW + 21 * MINUTE);
  assert.equal(one, 1200);
  assert.equal(two, 60 + limits.clockSlackSeconds);
  assert.equal(both.seconds, 21 * 60 + limits.clockSlackSeconds);
});

test("a retry gets back what was logged", () => {
  assert.deepEqual(repeatedLog(window(), "a4e96431a15caaf7"), { wanted: true });
  assert.deepEqual(repeatedLog(window({ judged: "ok" }), "a4e96431a15caaf7"), { wanted: false });
  assert.deepEqual(repeatedLog(window({ wanted: false }), "a4e96431a15caaf7"), { wanted: false });
  assert.equal(repeatedLog(window(), "477b61c134663938"), undefined);
  assert.equal(repeatedLog(undefined, "a4e96431a15caaf7"), undefined);
});

test("a window or digest is logged once", () => {
  const windows = { 0: window() };
  assert.equal(logRejection(windows, 1, false, limits), undefined);
  assert.equal(logRejection(windows, 0, false, limits), "window");
  assert.equal(logRejection(windows, 1, true, limits), "digest");
  assert.equal(logRejection(windows, 1, false, { ...limits, windowsPerTicket: 1 }), "windows");
});

test("only big flights and top pilots are wanted", () => {
  const known = freeBadgeFrom({ places: ["11L/29R"], territories: bits(255, 1) }, NOW);
  const plain = summary({ places: ["Pier"], territories: bits(0, 2), territoryCount: 9 });
  const none = { hours: false, points: false }, hours = { hours: true, points: false };
  assert.equal(wantReason(plain, known, 0.01, none, NOW, limits), undefined);
  assert.equal(wantReason(plain, known, 0.01, hours, NOW, limits), "top");
  assert.equal(wantReason(plain, known, 0.5, hours, NOW, limits), undefined);
  assert.equal(wantReason(plain, known, 0.99, { hours: false, points: true }, NOW, limits), "top");
  assert.equal(wantReason({ ...plain, territoryCount: 431 }, known, 0.5, none, NOW, limits), "over");
  assert.equal(wantReason({ ...plain, places: ["a", "b", "c", "d", "e"] }, known, 0.5, none, NOW, limits), "over");

  let free = known;
  for (let i = 0; i < limits.judgedPerDay; i++) free = withJudgeSpent(free, NOW);
  assert.equal(wantReason({ ...plain, territoryCount: 431 }, free, 0, hours, NOW, limits), undefined);
  assert.equal(wantReason(plain, free, 0, hours, NOW + 24 * 60 * MINUTE, limits), "top");
});

test("junk windows never judged leave the cap alone", () => {
  let free = fresh;
  for (let i = 0; i < 5; i++) free = withLoggedWindow(free, 0, true, issued(NOW), NOW);
  assert.equal(wantReason(summary(), free, 0.5, { hours: false, points: true }, NOW, limits), "top");
  assert.equal(free.seconds, 0);
});

test("five minutes in a day make a flown day", () => {
  const free = withLoggedWindow(fresh, 299, false, issued(NOW), NOW);
  assert.equal(isFlownDay(free, TODAY), false);
  const more = withLoggedWindow(free, 1, false, issued(NOW), NOW);
  assert.equal(isFlownDay(more, TODAY), true);
  assert.equal(more.minutes, 5);
  assert.equal(isFlownDay(more, TODAY + 1), false);
});

test("a kept place or territory pays nothing again", () => {
  const first = withJudgedWindow(freeBadgeFrom(undefined, NOW), summary({ places: ["Pier"], territories: bits(255, 3) }));
  assert.equal(first.points, 10 + 1);
  const again = withJudgedWindow(first.free, summary({ places: ["Pier"], territories: bits(255, 3) }));
  assert.equal(again.points, 0);
  const next = withJudgedWindow(first.free, summary({ places: ["Pier", "Dam"], territories: bits(0, 0, 255) }));
  assert.equal(next.points, 10);
  assert.deepEqual(next.free.places, ["Dam", "Pier"]);
});

test("a wanted window's time waits for the judge", () => {
  const ticket = issued(NOW - 30 * MINUTE);
  const logged = withLoggedWindow(withLoggedWindow(fresh, 120, false, ticket, NOW), 600, true, ticket, NOW);
  assert.equal(logged.seconds, 120);
  assert.equal(logged.until, ticket.issuedAt + 720 * 1000);
  assert.deepEqual(logged.days[`${TODAY}`], { seconds: 120, judged: 0 });
  const confirmed = withCreditedTime(withJudgeSpent(logged, NOW), 600, TODAY);
  assert.equal(confirmed.minutes, 12);
  assert.deepEqual(confirmed.days[`${TODAY}`], { seconds: 720, judged: 1 });
  assert.equal(isFlownDay(confirmed, TODAY), true);
});

test("only a digest that does not match flags", () => {
  const run = (digest: string, format = 3) => ({ checked: { format }, summary: summary({ digest }) });
  assert.equal(verdictOf(run("a4e96431a15caaf7"), "a4e96431a15caaf7", 3), "ok");
  assert.equal(verdictOf(run("477b61c134663938"), "a4e96431a15caaf7", 3), "flagged");
  assert.equal(verdictOf(run("a4e96431a15caaf7", 2), "a4e96431a15caaf7", 3), "flagged");
  assert.equal(verdictOf({ error: TIMED_OUT }, "a4e96431a15caaf7", 3), "kept");
  assert.equal(verdictOf({ unavailable: "worker exit 1" }, "a4e96431a15caaf7", 3), "kept");
  assert.equal(verdictOf({ error: "Error: bad recording" }, "a4e96431a15caaf7", 3), "rejected");
});

test("no bundle keeps the time, a newer recording is refused", () => {
  assert.equal(verdictOf(skippedRun(undefined)!, "a4e96431a15caaf7", 0), "kept");
  const judge = (format: number) => ({ checker: { format: 3 }, take: { format } });
  assert.equal(verdictOf(skippedRun(judge(4))!, "a4e96431a15caaf7", 4), "rejected");
  assert.equal(skippedRun(judge(3)), undefined);
});

test("only a wanted window is judged, once, from its start", () => {
  assert.equal(judgeRejection(window(), "{\"x\":1}"), undefined);
  assert.equal(judgeRejection(undefined, "{\"x\":1}"), "window");
  assert.equal(judgeRejection(window({ wanted: false }), "{\"x\":1}"), "unwanted");
  assert.equal(judgeRejection(window({ judged: "ok" }), "{\"x\":1}"), "judged");
  assert.equal(judgeRejection(window(), "{\"x\":2}"), "start");
});

test("a log needs every field well formed", () => {
  const log = { ticket: "t", windowId: 3, airSeconds: 60, samples: [[0, 1]], digest: "a4e96431a15caaf7", start: { x: 1 } };
  assert.equal(readFreeLog(log)?.start, "{\"x\":1}");
  const heavy = Array.from({ length: 1000 }, () => "x".repeat(160));
  for (const bad of [{ windowId: -1 }, { samples: [] as number[] }, { digest: "A4E9" }, { airSeconds: 1.5 },
    { start: "x" }, { samples: heavy }]) {
    assert.equal(readFreeLog({ ...log, ...bad }), undefined, JSON.stringify(bad).slice(0, 40));
  }
  assert.notEqual(readFreeLog({ ...log, samples: heavy.slice(0, 900) }), undefined);
});

test("the config document overrides only sane values", () => {
  assert.deepEqual(freeLimitsFrom({ topRate: 0.2, judgedPerDay: 8 }), { ...FREE_LIMITS, topRate: 0.2, judgedPerDay: 8 });
  assert.deepEqual(freeLimitsFrom({ topRate: 2, judgedPerDay: 1.5, topPilots: -1, maxPlaces: "9" }), FREE_LIMITS);
});
