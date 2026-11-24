import { test } from "node:test";
import * as assert from "node:assert/strict";
import {
  Take, claimedPass, hoursFrom, mayCredit, readClaim, readTake, takeRejection, answerRejection, withinHours,
} from "../../src/sessions/take";
import { Checked } from "../../src/sessions/checker";

const header = { magic: "QXZ", version: 5 };

// Header plus filler bytes, as base64
function recording({ seed = 7, steps = 1200, changes = 0, format = 1, filler = 0, version = header.version } = {}): string {
  const bytes = Buffer.alloc(20 + filler);
  bytes.write(header.magic, 0, "latin1");
  bytes[3] = version;
  bytes.writeUInt16LE(120, 4);
  bytes.writeUInt32LE(seed, 6);
  bytes.writeUInt32LE(steps, 10);
  bytes.writeUInt32LE(changes, 14);
  bytes.writeUInt16LE(format, 18);
  return bytes.toString("base64");
}

const read = (raw: unknown) => readTake(raw, header);
const take: Take = { bytes: new Uint8Array(20), seed: 7, steps: 1200, format: 1 };
const checked: Checked = {
  passed: true, ended: true, score: 80, steps: 1200, end: 1200, extra: 0, mark: "0011223344556677", format: 1,
};

test("header gives seed, steps and format", () => {
  const got = read(recording({ seed: 4294967295, steps: 9000, changes: 40, format: 2, filler: 100 }));
  assert.deepEqual(
    got && { seed: got.seed, steps: got.steps, format: got.format, length: got.bytes.length },
    { seed: 4294967295, steps: 9000, format: 2, length: 120 }
  );
  assert.equal(read(recording({ filler: 256 * 1024 - 20 }))?.bytes.length, 256 * 1024);
});

test("malformed recordings are refused", () => {
  assert.equal(read(recording({ steps: 4_000_000_000 })), undefined);
  assert.equal(read(recording({ steps: 0 })), undefined);
  assert.equal(read(recording({ steps: 10, changes: 11 })), undefined);
  assert.equal(read(recording({ version: 4 })), undefined);
  assert.equal(readTake(recording(), { magic: "ABC", version: 5 }), undefined);
  assert.equal(read(Buffer.alloc(19).toString("base64")), undefined);
  assert.equal(read(recording({ filler: 512 * 1024 })), undefined);
  assert.equal(read(recording({ filler: 256 * 1024 - 19 })), undefined);
  assert.equal(read("not base64!"), undefined);
  assert.equal(read(12345), undefined);
});

test("another seed is refused", () => {
  assert.equal(takeRejection(take, 8, 0, 60_000), "seed");
  assert.equal(takeRejection(take, 7, 0, 60_000), undefined);
});

test("a take longer than the clock is refused", () => {
  // 1200 steps are 10 s recorded
  assert.equal(takeRejection(take, 7, 0, 6_000), "clock");
  assert.equal(takeRejection(take, 7, 0, 7_000), undefined);
});

test("a windowed task counts from the server's start time", () => {
  const night = { from: 20 * 60 + 30, to: 5 * 60 + 30 };
  const at = (hour: number, minute: number, ms = 0) => Date.UTC(2026, 10, 25, hour, minute) + ms;
  const day = 24 * 3600 * 1000;
  assert.equal(takeRejection(take, 7, at(20, 29, 59_999), at(20, 45), night), "hour");
  assert.equal(takeRejection(take, 7, at(20, 30), at(20, 45), night), undefined);
  assert.equal(takeRejection(take, 7, at(0, 0), at(0, 30), night), undefined);
  assert.equal(takeRejection(take, 7, at(5, 29, 59_999), at(6, 0), night), undefined);
  assert.equal(takeRejection(take, 7, at(5, 30), at(6, 0), night), "hour");
  assert.equal(takeRejection(take, 7, at(12, 0), at(12, 30), night), "hour");
  assert.equal(takeRejection(take, 7, at(12, 0), at(12, 0) + day), undefined);
});

test("a windowed ticket lasts an hour", () => {
  const night = { from: 20 * 60 + 30, to: 5 * 60 + 30 };
  const issued = Date.UTC(2026, 10, 25, 23, 0);
  const hour = 60 * 60 * 1000;
  assert.equal(takeRejection(take, 7, issued, issued + hour - 1, night), undefined);
  assert.equal(takeRejection(take, 7, issued, issued + hour, night), "expired");
  assert.equal(takeRejection(take, 7, Date.UTC(2026, 10, 25, 5, 29), Date.UTC(2026, 10, 25, 12, 0), night), "expired");
});

test("hours from the manifest are checked", () => {
  assert.deepEqual(hoursFrom({ a: { from: 1230, to: 330 } }), { a: { from: 1230, to: 330 } });
  assert.deepEqual(hoursFrom({}), {});
  const bad: unknown[] = [undefined, [], { a: { from: 1440, to: 0 } }, { a: { from: "1", to: 0 } }, { "a b": { from: 1, to: 2 } }];
  for (const raw of bad) assert.equal(hoursFrom(raw), undefined, JSON.stringify(raw));
});

test("a window inside one day does not wrap", () => {
  assert.equal(withinHours({ from: 60, to: 120 }, Date.UTC(2026, 0, 1, 1, 30)), true);
  assert.equal(withinHours({ from: 60, to: 120 }, Date.UTC(2026, 0, 1, 2, 0)), false);
});

test("only a passed answer at the end counts", () => {
  assert.equal(answerRejection({ checked }, take, 2), undefined);
  assert.equal(answerRejection({ checked: { ...checked, passed: false } }, take, 2), "failed");
  assert.equal(answerRejection({ checked: { ...checked, ended: false, end: null } }, take, 2), "failed");
  assert.equal(answerRejection({ checked: { ...checked, end: 900 } }, take, 2), "steps");
  assert.equal(answerRejection({ checked: { ...checked, format: 2 } }, take, 2), "format");
  assert.equal(answerRejection({ unavailable: "worker exit 1" }, take, 2), "checker");
  assert.equal(answerRejection({ error: "checker error" }, take, 2), "checker");
  assert.equal(answerRejection({ error: "timeout" }, take, 2), "checker");
});

test("extra above the basic level is refused", () => {
  const withExtra = { checked: { ...checked, extra: 300 } };
  assert.equal(answerRejection(withExtra, take, 2), undefined);
  assert.equal(answerRejection(withExtra, take, 3), "extra");
});

test("races and contracts take assisted flights", () => {
  const withExtra = { checked: { ...checked, extra: 300 } };
  assert.equal(answerRejection(withExtra, take, 3, true), undefined);
  assert.equal(answerRejection({ checked: { ...checked, passed: false } }, take, 3, true), "failed");
});

test("a claim that beats nothing skips the judge", () => {
  const badge = { tasks: { lesson: { score: 80 } }, races: { rings: { net: 900, format: 1 } } };
  assert.equal(mayCredit(badge, "lesson", false, take, { score: 80 }), false);
  assert.equal(mayCredit(badge, "lesson", false, take, { score: 81 }), true);
  assert.equal(mayCredit(badge, "rings", true, take, { net: 900 }), false);
  assert.equal(mayCredit(badge, "rings", true, take, { net: 899 }), true);
  assert.equal(mayCredit(badge, "rings", true, { ...take, format: 2 }, { net: 950 }), true);
  assert.equal(mayCredit(badge, "other", false, take, { score: 1 }), true);
});

test("no claim, or a race claim without net, is judged", () => {
  const badge = { tasks: { lesson: { score: 100 } }, races: { rings: { net: 900, format: 1 } } };
  assert.equal(mayCredit(badge, "lesson", false, take, readClaim(undefined)), true);
  assert.equal(mayCredit(badge, "lesson", false, take, readClaim({ score: "100" })), true);
  assert.equal(mayCredit(badge, "rings", true, take, readClaim({ score: 0 })), true);
});

test("only a whole, sane claim stands for the judge", () => {
  const whole = { score: 80, extra: 0, mark: "0011223344556677", net: 900 };
  assert.deepEqual(claimedPass(readClaim(whole), take, false), checked);
  assert.equal(claimedPass(readClaim(whole), take, true)?.net, 900);
  for (const bad of [{ score: 101 }, { mark: "0011" }, { mark: "001122334455667G" }, { extra: -1 }]) {
    assert.equal(claimedPass(readClaim({ ...whole, ...bad }), take, false), undefined, JSON.stringify(bad));
  }
  assert.equal(claimedPass(readClaim({ ...whole, net: undefined }), take, true), undefined);
});
