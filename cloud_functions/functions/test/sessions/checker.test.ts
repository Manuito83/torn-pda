import { test } from "node:test";
import * as assert from "node:assert/strict";
import { createHash } from "crypto";
import { existsSync, mkdtempSync, writeFileSync } from "fs";
import { tmpdir } from "os";
import * as path from "path";
import { CheckerFiles, answerFrom, cachedChecker, loadChecker, runChecker } from "../../src/sessions/checker";
import { signedTask } from "../../src/sessions/races";

const BUILT = path.join(__dirname, "../../../checker");

const sha256 = (text: string) => createHash("sha256").update(text).digest("hex");

// Fake checker folder
function fakeChecker(source: string, manifest: Record<string, unknown> = {}): string {
  const dir = mkdtempSync(path.join(tmpdir(), "fake-checker-"));
  const data = "fake data";
  writeFileSync(path.join(dir, "checker.js"), source);
  writeFileSync(path.join(dir, "data.bin"), data);
  writeFileSync(path.join(dir, "manifest.json"), JSON.stringify({
    format: 1, header: { magic: "QXZ", version: 5 }, checker: "checker.js", checkerSha256: sha256(source),
    data: "data.bin", dataSha256: sha256(data), levels: { "2": ["a", "b", "c"] },
    grants: { basic: { level: 2, tasks: ["a", "b", "c"], needs: [] } }, requires: {}, hours: {}, boards: {},
    scored: { missions: [], contracts: [], jobs: [], board: [] }, ace: {}, passMarks: {}, ...manifest,
  }));
  return dir;
}

const echo = `globalThis.sessionCheck = (data) => (task, recording, seed) => JSON.stringify({
  passed: true, ended: true, score: 90, steps: recording.length, end: recording.length, extra: 0,
  mark: task + ":" + seed + ":" + data.length, format: 1 });`;

const loaded = (dir: string) => loadChecker(dir) as CheckerFiles;

test("a missing or altered checker does not load", () => {
  assert.equal(typeof loadChecker(path.join(tmpdir(), "no-such-checker")), "string");
  assert.equal(loadChecker(fakeChecker(echo, { checkerSha256: sha256("other") })), "checker does not match the manifest");
  assert.equal(loadChecker(fakeChecker(echo, { dataSha256: sha256("other") })), "data does not match the manifest");
  assert.equal(loadChecker(fakeChecker(echo, { format: "1" })), "manifest without format");
  assert.equal(loadChecker(fakeChecker(echo, { header: { magic: "AB", version: 5 } })), "manifest without header");
  assert.equal(loadChecker(fakeChecker(echo, { header: undefined })), "manifest without header");
  assert.equal(loaded(fakeChecker(echo)).format, 1);
  assert.deepEqual(loaded(fakeChecker(echo)).header, { magic: "QXZ", version: 5 });
});

test("the manifest must list the tasks", () => {
  assert.deepEqual(loaded(fakeChecker(echo)).levels, { 2: ["a", "b", "c"] });
  assert.deepEqual(loaded(fakeChecker(echo, { levels: { "2": ["a"], "3": ["d"] } })).levels, { 2: ["a"], 3: ["d"] });
  assert.deepEqual(loaded(fakeChecker(echo, { levels: { "2": ["a"], "4": [] } })).levels, { 2: ["a"], 4: [] });
  const bad: unknown[] = [
    undefined, [], { "3": ["d"] }, { "2": [] }, { "2": [7] }, { "2": "a" }, { "9": ["a"] },
    { "1": ["a"], "2": ["d"] },
  ];
  for (const levels of bad) {
    assert.equal(loadChecker(fakeChecker(echo, { levels })), "manifest without levels", JSON.stringify(levels));
  }
});

test("the manifest must carry grants and hours", () => {
  assert.deepEqual(loaded(fakeChecker(echo, { hours: { b: { from: 1230, to: 330 } } })).hours, { b: { from: 1230, to: 330 } });
  assert.equal(loadChecker(fakeChecker(echo, { grants: undefined })), "manifest without grants");
  assert.equal(loadChecker(fakeChecker(echo, { grants: { other: { level: 2, tasks: ["a"], needs: [] } } })),
    "manifest without grants");
  assert.equal(loadChecker(fakeChecker(echo, { hours: undefined })), "manifest without hours");
  assert.equal(loadChecker(fakeChecker(echo, { requires: { b: { badges: ["other"], tasks: [] } } })),
    "manifest without requires");
});

test("races need an ace, contracts a tier", () => {
  const boards = { r: { level: 2, gold: 100, silver: 120, bronze: 150 } };
  assert.equal(loaded(fakeChecker(echo, { boards, ace: { r: 90 } })).boards.r.hard, false);
  assert.equal(loadChecker(fakeChecker(echo, { boards, ace: {} })), "manifest without ace");
  assert.equal(loadChecker(fakeChecker(echo, { boards: { r: { ...boards.r, gold: 130 } }, ace: { r: 90 } })),
    "manifest without boards");
  const scored = { missions: ["a"], contracts: ["contracts/b"], jobs: ["jobs/land"], board: ["board_fog"] };
  assert.deepEqual(loaded(fakeChecker(echo, { scored })).scored, scored);
  for (const bad of [{ contracts: ["contracts/zz"] }, { jobs: ["land"] }, { board: ["free"] }, { jobs: undefined }]) {
    assert.equal(loadChecker(fakeChecker(echo, { scored: { ...scored, ...bad } })), "manifest without scored");
  }
  assert.deepEqual(loaded(fakeChecker(echo, { passMarks: { b: 70, "contracts/b": 65 } })).passMarks,
    { b: 70, "contracts/b": 65 });
  for (const passMarks of [undefined, { zz: 70 }, { "contracts/zz": 70 }, { b: 100 }, { b: "70" }]) {
    assert.equal(loadChecker(fakeChecker(echo, { passMarks })), "manifest without passMarks");
  }
});

test("grant tasks sit at the grant's level", { skip: !existsSync(path.join(BUILT, "manifest.json")) }, () => {
  const files = loaded(BUILT);
  for (const [id, grant] of Object.entries(files.grants)) {
    for (const task of grant.tasks) assert.ok(files.levels[grant.level]?.includes(task), `${id}: ${task} not at level ${grant.level}`);
  }
});

test("unjudged tasks never open classes or tiers", { skip: !existsSync(path.join(BUILT, "manifest.json")) }, () => {
  const files = loaded(BUILT);
  const unjudged = (task: string) => signedTask(files, task) !== undefined;
  for (const [id, grant] of Object.entries(files.grants)) {
    assert.deepEqual(grant.tasks.filter(unjudged), [], `grant ${id}`);
  }
  for (const [task, requires] of Object.entries(files.requires)) {
    assert.deepEqual(requires.tasks.filter(unjudged), [], `requires of ${task}`);
  }
  assert.ok(files.scored.missions.every(unjudged));
});

test("a good load is kept and a failed one retried", () => {
  const files = {
    checker: "c", data: "d", format: 1, header: { magic: "QXZ", version: 5 }, levels: { 2: ["a"] },
    grants: { basic: { level: 2, tasks: ["a"], needs: [] as string[] } }, requires: {}, hours: {}, boards: {},
    scored: { missions: [] as string[], contracts: [] as string[], jobs: [] as string[], board: [] as string[] },
    aces: {}, passMarks: {}, build: "a/b",
  };
  const answers: Array<CheckerFiles | string> = ["no", files];
  let calls = 0;
  const load = cachedChecker("dir", () => answers[calls++]);
  assert.equal(load(), "no");
  assert.equal(load(), files);
  assert.equal(load(), files);
  assert.equal(calls, 2);
});

test("the worker checks the recording", async () => {
  const answer = await runChecker(loaded(fakeChecker(echo)), "b", new Uint8Array(30), 4294967295);
  assert.deepEqual(answer, {
    checked: {
      passed: true, ended: true, score: 90, steps: 30, end: 30, extra: 0,
      mark: "b:4294967295:9", format: 1,
    },
  });
});

test("the ticket's sky reaches the checker", async () => {
  const sky = `globalThis.sessionCheck = () => (task, recording, seed, ticket) => JSON.stringify({
    passed: true, ended: true, score: 80, steps: 1, end: 1, extra: 0, mark: JSON.parse(ticket).metar, format: 1, net: 1234 });`;
  const answer = await runChecker(loaded(fakeChecker(sky)), "b", new Uint8Array(30), 1,
    JSON.stringify({ metar: "KBPT 041853Z", issuedAt: 5 }));
  assert.ok("checked" in answer);
  assert.equal(answer.checked.mark, "KBPT 041853Z");
  assert.equal(answer.checked.net, 1234);
});

test("the checker's error comes back", async () => {
  const failing = `globalThis.sessionCheck = () => () => JSON.stringify({ error: "checker error" });`;
  assert.deepEqual(await runChecker(loaded(fakeChecker(failing)), "b", new Uint8Array(30), 1),
    { error: "checker error" });
});

test("a checker past its time is killed", async () => {
  const slow = `globalThis.sessionCheck = () => () => { for (;;) {} };`;
  const started = Date.now();
  assert.deepEqual(await runChecker(loaded(fakeChecker(slow)), "b", new Uint8Array(30), 1, undefined, 300), { error: "timeout" });
  assert.ok(Date.now() - started < 3000);
});

test("a checker past its memory is killed", async () => {
  const greedy = `globalThis.sessionCheck = () => () => { const a = []; for (;;) a.push(new Array(1e5).fill(1.5)); };`;
  const answer = await runChecker(loaded(fakeChecker(greedy)), "b", new Uint8Array(30), 1, undefined, 10_000);
  assert.ok("error" in answer && answer.error !== "timeout", JSON.stringify(answer));
});

test("a worker or checker that never loads is unavailable", async () => {
  const answer = await runChecker(loaded(fakeChecker(echo)), "b", new Uint8Array(30), 1, undefined, 5_000, "/no/such/worker.js");
  assert.ok("unavailable" in answer, JSON.stringify(answer));
  const bad = loaded(fakeChecker(`throw new Error("bad bundle");`));
  for (const files of [bad, { ...loaded(fakeChecker(echo)), checker: "/no/such/checker.js" }]) {
    const answer = await runChecker(files, "b", new Uint8Array(30), 1, undefined, 5_000);
    assert.ok("unavailable" in answer, JSON.stringify(answer));
  }
});

test("a checker that throws is an error", async () => {
  const broken = `globalThis.sessionCheck = () => () => { throw new Error("boom"); };`;
  assert.deepEqual(await runChecker(loaded(fakeChecker(broken)), "b", new Uint8Array(30), 1), { error: "Error: boom" });
});

test("a malformed answer is not a result", () => {
  assert.deepEqual(answerFrom("nope"), { error: "unreadable answer" });
  assert.deepEqual(answerFrom(JSON.stringify({ passed: "yes", ended: true })), { error: "malformed answer" });
  assert.deepEqual(answerFrom(JSON.stringify({
    passed: true, ended: true, score: -1, steps: 1, end: 1, extra: 0, mark: "x", format: 1,
  })), { error: "malformed answer" });
});
