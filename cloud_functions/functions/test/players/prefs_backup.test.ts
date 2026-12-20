import { afterEach, beforeEach, mock, test } from "node:test";
import * as assert from "node:assert/strict";
import * as admin from "firebase-admin";
import { Bucket, File } from "@google-cloud/storage";
import { deleteUserPrefs, getImportShare, getUserPrefs, saveUserPrefs } from "../../src/players/prefs_backup";

const emulator = process.env.FIRESTORE_EMULATOR_HOST;
const skip = !emulator;
if (!skip && admin.apps.length === 0) admin.initializeApp({ projectId: "demo-copias" });

const KEY = "abcdefghij123456";
const TWO_HOURS = 2 * 60 * 60 * 1000;
const SCRIPTS = "pda_userScriptsList";
const files = new Map<string, { body: Buffer; at: number }>();
const db = () => admin.firestore();
const backup = () => db().doc("player_backup/7");

const call = async (fn: any, data: unknown, uid = "me") =>
  JSON.parse(await fn.run({ auth: { uid }, data: JSON.stringify(data) }));
const save = (prefs: unknown) => call(saveUserPrefs, { key: KEY, id: 7, prefs });
const load = () => call(getUserPrefs, { key: KEY, id: 7 });
const share = () => call(getImportShare, { shareId: 7, sharePassword: "pass" });
const list = (...names: string[]) => JSON.stringify(names.map((name) => ({ name, source: "code", customApiKey: "own" })));
const notFound = () => Object.assign(new Error("No such object"), { code: 404 });
const shareScripts = (...more: string[]) =>
  backup().update({ ownShareEnabled: true, ownSharePassword: "pass", ownSharePrefs: ["userscripts", ...more] });
const names = (result: any) => JSON.parse(result.prefs[SCRIPTS]).map((script: any) => script.name);

async function saveAsDocs(...scripts: string[]) {
  await backup().set({ last_saved: 1 });
  await Promise.all(JSON.parse(list(...scripts)).map((script: any, i: number) =>
    backup().collection("userscripts").doc(`script_${i}`).set({ scriptJson: JSON.stringify(script) })));
}

async function saveAsField(...scripts: string[]) {
  await backup().set({ last_saved: 1 });
  await backup().collection("prefs").doc(SCRIPTS).set({ prefKey: list(...scripts) });
}

beforeEach(async () => {
  if (skip) return;
  await fetch(`http://${emulator}/emulator/v1/projects/demo-copias/databases/(default)/documents`, { method: "DELETE" });
  process.env.TORN_API_EXTRA = "app=pda";
  files.clear();
  mock.method(File.prototype, "save", async function (this: File, body: Buffer) {
    files.set(this.name, { body, at: Date.now() });
  });
  mock.method(File.prototype, "download", async function (this: File) {
    if (!files.has(this.name)) throw notFound();
    return [files.get(this.name).body];
  });
  mock.method(File.prototype, "delete", async function (this: File) {
    files.delete(this.name);
  });
  const stored = (bucket: Bucket, prefix: string) => [...files].filter(([name]) => name.startsWith(prefix)).map(([name, { at }]) => {
    const file = new File(bucket, name);
    file.metadata = { timeCreated: new Date(at).toISOString() };
    return file;
  });
  mock.method(Bucket.prototype, "getFiles", async function (this: Bucket, { prefix }: { prefix: string }) {
    return [stored(this, prefix)];
  });
  mock.method(Bucket.prototype, "deleteFiles", async function (this: Bucket, { prefix }: { prefix: string }) {
    stored(this, prefix).forEach((file) => files.delete(file.name));
  });
  const realFetch = globalThis.fetch;
  mock.method(globalThis, "fetch", async (url: string, init: RequestInit) => {
    if (!`${url}`.startsWith("https://api.torn.com/")) return realFetch(url, init);
    const good = new URL(url).searchParams.get("key") === KEY;
    return new Response(JSON.stringify(good ? { player_id: 7 } : { error: { code: 2, error: "Incorrect key" } }));
  });
});

afterEach(() => {
  mock.restoreAll();
  delete process.env.TORN_API_EXTRA;
});

test("a script over 1 MB comes back whole", { skip }, async () => {
  const scripts = JSON.stringify([{ name: "Big", source: "ñ\"\n".repeat(700_000), customApiKey: "own" }]);
  const targets = Array.from({ length: 5000 }, (_, i) => JSON.stringify({ id: i, note: "x".repeat(250) }));
  const prefs = { [SCRIPTS]: scripts, pda_targetsList: targets, pda_shortcutTile: "both" };
  assert.equal((await save(prefs)).success, true);
  assert.deepEqual((await load()).prefs, prefs);
});

for (const [form, saveOld] of Object.entries({ docs: saveAsDocs, field: saveAsField })) {
  test(`scripts saved as ${form} are read, shared and moved to a file`, { skip }, async () => {
    await saveOld("Old");
    await shareScripts();
    assert.deepEqual(names(await load()), ["Old"]);
    assert.equal(JSON.parse((await share()).prefs[SCRIPTS])[0].customApiKey, "");

    await save({ [SCRIPTS]: list("New") });
    assert.deepEqual(names(await load()), ["New"]);
    assert.equal(JSON.parse((await load()).prefs[SCRIPTS])[0].customApiKey, "own");
    assert.equal(JSON.parse((await share()).prefs[SCRIPTS])[0].customApiKey, "");
    assert.equal((await backup().collection("userscripts").get()).size, 0);
    assert.equal((await backup().collection("prefs").doc(SCRIPTS).get()).get("prefKey"), undefined);
  });
}

for (const [form, saveOld] of Object.entries({
  docs: saveAsDocs, field: saveAsField, file: (...scripts: string[]) => save({ [SCRIPTS]: list(...scripts) }),
})) {
  test(`a failed save keeps the scripts saved as ${form}`, { skip }, async () => {
    await saveOld("One", "Two");

    const upload = mock.method(File.prototype, "save", async () => { throw new Error("Upload failed"); });
    assert.equal((await save({ [SCRIPTS]: list("New") })).success, false);
    upload.mock.restore();
    assert.deepEqual(names(await load()), ["One", "Two"]);

    const commit = mock.method(admin.firestore.WriteBatch.prototype, "commit", async () => { throw new Error("Commit failed"); });
    assert.equal((await save({ [SCRIPTS]: list("New") })).success, false);
    commit.mock.restore();
    assert.deepEqual(names(await load()), ["One", "Two"]);
  });
}

test("a file cut short on upload is not used", { skip }, async () => {
  await save({ [SCRIPTS]: list("Old") });
  const upload = mock.method(File.prototype, "save", async function (this: File, body: Buffer) {
    files.set(this.name, { body: body.subarray(0, 10), at: Date.now() });
  });
  assert.equal((await save({ [SCRIPTS]: list("New") })).success, false);
  upload.mock.restore();
  assert.deepEqual(names(await load()), ["Old"]);
});

test("the new scripts win when the old ones stay behind", { skip }, async () => {
  await saveAsDocs("Old");
  const remove = mock.method(admin.firestore.Firestore.prototype, "recursiveDelete", async () => { throw new Error("Unavailable"); });
  assert.equal((await save({ [SCRIPTS]: list("New") })).success, true);
  remove.mock.restore();
  assert.equal((await backup().collection("userscripts").get()).size, 1);
  assert.deepEqual(names(await load()), ["New"]);
});

test("a Storage failure is an error, also when sharing", { skip }, async () => {
  await save({ [SCRIPTS]: list("New") });
  await shareScripts();
  await backup().collection("userscripts").doc("script_0").set({ scriptJson: '{"name":"Old"}' });
  mock.method(File.prototype, "download", async () => { throw new Error("Unavailable"); });
  for (const result of [await load(), await share()]) {
    assert.equal(result.success, false);
    assert.equal(result.prefs, null);
  }
});

for (const [state, lose] of Object.entries({
  missing: () => files.clear(),
  damaged: () => files.forEach((file) => file.body = Buffer.from("broken")),
})) {
  test(`a ${state} file leaves out only its setting`, { skip }, async () => {
    await save({ [SCRIPTS]: list("New") });
    await shareScripts("shortcuts");
    lose();
    const alone = await share();
    assert.deepEqual([alone.success, alone.message], [false, "The shared user scripts could not be read"]);

    await save({ pda_shortcutTile: "both" });
    const { success, message, prefs } = await load();
    assert.deepEqual([success, message], [true, "Your user scripts could not be read"]);
    assert.deepEqual(prefs, { [SCRIPTS]: null, pda_shortcutTile: "both" });
    assert.deepEqual((await share()).prefs, { pda_shortcutTile: "both" });

    await save({ [SCRIPTS]: list("Again") });
    assert.deepEqual(names(await load()), ["Again"]);
  });
}

test("a file replaced while reading is read again", { skip }, async () => {
  await save({ [SCRIPTS]: list("Old") });
  const read = mock.method(File.prototype, "download", async () => {
    read.mock.restore();
    files.clear();
    await save({ [SCRIPTS]: list("New") });
    throw notFound();
  });
  assert.deepEqual(names(await load()), ["New"]);
});

test("a value written next to a file wins", { skip }, async () => {
  await save({ [SCRIPTS]: list("Old"), pda_targetsList: ["x".repeat(1_000_000)] });
  await backup().collection("prefs").doc("pda_targetsList").update({ prefKey: ["new"] });
  await backup().collection("prefs").doc(SCRIPTS).update({ prefKey: list("New") });
  assert.deepEqual((await load()).prefs.pda_targetsList, ["new"]);
  assert.deepEqual(names(await load()), ["New"]);
});

test("scripts saved as docs after a file are read", { skip }, async () => {
  await save({ [SCRIPTS]: list("Old") });
  await saveAsDocs("New");
  await backup().collection("prefs").doc(SCRIPTS).delete();
  assert.deepEqual(names(await load()), ["New"]);
});

test("a broken script does not hide the others", { skip }, async () => {
  await saveAsDocs("One", "Two");
  await backup().collection("userscripts").doc("script_0").set({ scriptJson: "{broken" });
  assert.deepEqual(names(await load()), ["Two"]);
});

test("replaced files go away, recent ones stay", { skip }, async () => {
  await save({ [SCRIPTS]: list("One") });
  const [first] = files.keys();
  files.get(first).at -= TWO_HOURS;
  await save({ [SCRIPTS]: list("Two") });
  assert.equal(files.has(first), false);
  await save({ [SCRIPTS]: list("Three") });
  assert.equal(files.size, 2);
  assert.deepEqual(names(await load()), ["Three"]);
});

test("delete removes the three forms", { skip }, async () => {
  await save({ [SCRIPTS]: list("New"), pda_shortcutTile: "both" });
  await backup().collection("userscripts").doc("script_0").set({ scriptJson: '{"name":"Old"}' });
  files.set("player_backup/77/other.json.gz", { body: Buffer.from(""), at: 0 });
  assert.equal((await call(deleteUserPrefs, { key: KEY, id: 7 })).success, true);
  assert.deepEqual([...files.keys()], ["player_backup/77/other.json.gz"]);
  assert.deepEqual(await backup().listCollections(), []);
  assert.deepEqual((await load()).prefs, {});
});

test("key check limit", { skip }, async () => {
  const attempt = async (key: string) => (await call(getUserPrefs, { key, id: 7 }, "caller")).message;
  const down = [async () => { throw new Error("timeout"); }, async () => new Response("<html>", { status: 502 }),
    async () => new Response('{"error":{"code":5,"error":"Too many requests"}}')];
  for (const answer of down) {
    const torn = mock.method(globalThis, "fetch", answer);
    for (let i = 0; i < 31; i++) assert.equal(await attempt(KEY), "Torn could not check your key, please try again later");
    torn.mock.restore();
  }
  for (let i = 0; i < 30; i++) assert.equal(await attempt("x".repeat(16)), "User id & key mismatch");
  assert.equal(await attempt(KEY), "Too many attempts, please try again later");
});
