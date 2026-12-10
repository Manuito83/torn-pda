import { test } from "node:test";
import * as assert from "node:assert/strict";
import { marksWith, noMarks, reportRejection, reviewEffect, withReport } from "../../src/boards/reports";

const lap = { race: "rings_river", format: 2, playerId: 7, at: 100, net: 900 };
const ID = "rings_river_p2_7";

test("reports add up on the same lap", () => {
  const first = withReport(undefined, lap, 1, "impossible", 10);
  assert.deepEqual([first?.status, first?.count], ["open", 1]);
  assert.equal(withReport(first, lap, 1, "other", 20), undefined);
  const second = withReport(first, lap, 2, "other", 20);
  assert.deepEqual([second?.count, Object.keys(second?.reporters ?? {})], [2, ["1", "2"]]);
});

test("a reviewed lap is not reopened, a new lap is", () => {
  const kept = { ...withReport(undefined, lap, 1, "impossible", 10), status: "kept" };
  assert.equal(withReport(kept, lap, 2, "impossible", 20), undefined);
  const newer = withReport(kept, { ...lap, at: 200, net: 850 }, 2, "impossible", 20);
  assert.deepEqual([newer?.status, newer?.count, newer?.net], ["open", 1, 850]);
});

test("a ban is never undone by a report", () => {
  const banned = { ...withReport(undefined, lap, 1, "impossible", 10), status: "banned" };
  assert.equal(withReport(banned, { ...lap, at: 300 }, 2, "other", 20), undefined);
});

test("marks follow each review", () => {
  const open = marksWith(noMarks(), [{ ...lap, status: "open" }]);
  assert.deepEqual(open, { reported: { [ID]: 100 }, removed: {}, banned: [] });
  const removed = marksWith(open, [{ ...lap, status: "removed" }]);
  assert.deepEqual(removed, { reported: {}, removed: { [ID]: 100 }, banned: [] });
  const reported = marksWith(removed, [{ ...lap, at: 200, status: "open" }]);
  assert.deepEqual(reported, { reported: { [ID]: 200 }, removed: { [ID]: 100 }, banned: [] });
  assert.deepEqual(marksWith(reported, [{ ...lap, status: "kept" }]), { reported: { [ID]: 200 }, removed: {}, banned: [] });
  const twice = marksWith(noMarks(), [{ ...lap, status: "banned" }, { ...lap, status: "banned" }]);
  assert.deepEqual(twice.banned, [7]);
});

test("report guards", () => {
  const on = (format: number, net = 900) => ({ races: { rings_river: { format, net, at: 100 } } });
  const top = { entries: [{ playerId: 7, net: 900 }] };
  const refusal = (reporter: number, mine: unknown, theirs: unknown, t: unknown = top) =>
    reportRejection("rings_river", 2, 7, reporter, mine, theirs, t);
  assert.equal(refusal(7, on(2), on(2)), "own_entry");
  assert.equal(refusal(1, on(1), on(2)), "not_on_board");
  assert.equal(refusal(1, undefined, on(2)), "not_on_board");
  assert.equal(refusal(1, on(2), on(3)), "no_entry");
  assert.equal(refusal(1, on(2), on(2, 850)), "no_replay");
  assert.equal(refusal(1, on(2), on(2), {}), "no_replay");
  assert.equal(refusal(1, on(2), on(2)), undefined);
});

test("a review on an improved lap has no effect", () => {
  const record = (format: number, at: number) => ({ format, at, net: 800 });
  assert.deepEqual(reviewEffect(lap, record(2, 100), "removed"), { effect: true, dropLap: true });
  assert.deepEqual(reviewEffect(lap, record(2, 150), "removed"), { effect: false, dropLap: false });
  assert.deepEqual(reviewEffect(lap, undefined, "kept"), { effect: false, dropLap: false });
  assert.deepEqual(reviewEffect(lap, record(3, 150), "removed"), { effect: true, dropLap: false });
  assert.deepEqual(reviewEffect(lap, record(2, 150), "banned"), { effect: true, dropLap: false });
});
