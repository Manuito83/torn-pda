import { randomUUID } from "crypto";
import { gunzipSync, gzipSync } from "zlib";
import * as admin from "firebase-admin";
import { logger } from "firebase-functions/v2";
import { bucket } from "../shared/bucket";
import { GZIP } from "../shared/r2";
import { anHourInMilliseconds } from "../shared/helpers";

const MB = 1024 * 1024;
const MAX_DOC_BYTES = 900_000;
const ROOT = "player_backup";

export const SCRIPTS = "pda_userScriptsList";

// Together they fit a 32 MB reply
const LIMITS = new Map([
  ["pda_activeShortcutsList", { name: "shortcuts", maxBytes: MB / 2, about: "400 KB" }],
  ["pda_shortcutTile", { name: "shortcuts", maxBytes: MB / 2, about: "400 KB" }],
  ["pda_shortcutMenu", { name: "shortcuts", maxBytes: MB / 2, about: "400 KB" }],
  [SCRIPTS, { name: "user scripts", maxBytes: 24 * MB, about: "15 MB" }],
  ["pda_userScriptsModes", { name: "script modes", maxBytes: MB / 2, about: "400 KB" }],
  ["pda_targetsList", { name: "targets", maxBytes: 4 * MB, about: "3 MB" }],
]);

export type Prefs = Record<string, unknown>;

interface Loaded {
  prefs: Prefs;
  lost: string[];
}

type BackupRef = admin.firestore.DocumentReference;

export const backupRef = (id: number): BackupRef => admin.firestore().collection(ROOT).doc(String(id));

// Null means nothing to save
export function knownPrefs(prefs: Prefs): Prefs {
  return Object.fromEntries(Object.entries(prefs).filter(([key, value]) => LIMITS.has(key) && value !== null));
}

// Calls carry JSON inside JSON
const callBytes = (value: unknown) => Buffer.byteLength(JSON.stringify(JSON.stringify(value)));

export function tooBigMessage(prefs: Prefs): string | undefined {
  for (const [key, value] of Object.entries(prefs)) {
    const { name, maxBytes, about } = LIMITS.get(key);
    if (callBytes(value) > maxBytes) return `Your ${name} are too big to save online, the limit is around ${about}`;
  }
  return undefined;
}

export const settingNames = (keys: string[]) => [...new Set(keys.map((key) => LIMITS.get(key)?.name ?? key))].join(" and ");

function scriptsIn(list: unknown): any[] | undefined {
  try {
    const scripts = JSON.parse(list as string);
    return Array.isArray(scripts) ? scripts : undefined;
  } catch {
    return undefined;
  }
}

export const isScriptList = (list: unknown) => scriptsIn(list) !== undefined;

export function withoutScriptKeys(list: unknown): string | undefined {
  const scripts = scriptsIn(list)?.filter((script) => typeof script === "object" && script !== null);
  return scripts && JSON.stringify(scripts.map((script) => ({ ...script, customApiKey: "" })));
}

async function writeFile(id: string, key: string, value: unknown): Promise<string> {
  const file = bucket().file(`${ROOT}/${id}/${key}-${randomUUID()}.json.gz`);
  const body = gzipSync(Buffer.from(JSON.stringify(value)));
  await file.save(body, { contentType: GZIP, resumable: false });
  const [stored] = await file.download();
  if (!stored.equals(body)) throw new Error("The backup was not stored correctly, please try again");
  return file.name;
}

// Undefined when the file is lost
async function readFile(name: string): Promise<unknown> {
  let body: Buffer;
  try {
    [body] = await bucket().file(name).download();
  } catch (e) {
    logger.warn(`Backup file ${name} not downloaded: ${e}`);
    if (e.code === 404) return undefined;
    throw new Error("The backup can't be read right now, please try again later");
  }
  try {
    return JSON.parse(gunzipSync(body).toString());
  } catch (e) {
    logger.warn(`Backup file ${name} is damaged: ${e}`);
    return undefined;
  }
}

const needsFile = (key: string, value: unknown) =>
  key === SCRIPTS || Buffer.byteLength(JSON.stringify(value)) > MAX_DOC_BYTES;

export async function savePrefs(ref: BackupRef, prefs: Prefs) {
  const docs = await Promise.all(Object.entries(prefs).map(async ([key, value]) =>
    ({ key, data: needsFile(key, value) ? { file: await writeFile(ref.id, key, value) } : { prefKey: value } })));
  const batch = admin.firestore().batch();
  batch.set(ref, { last_saved: Date.now() }, { merge: true });
  docs.forEach(({ key, data }) => batch.set(ref.collection("prefs").doc(key), data));
  await batch.commit();
  try {
    if (SCRIPTS in prefs) await admin.firestore().recursiveDelete(ref.collection("userscripts"));
    await deleteUnusedFiles(ref);
  } catch (e) {
    logger.warn(`Old backup of ${ref.id} not fully removed: ${e}`);
  }
}

// Recent files may belong to another save
async function deleteUnusedFiles(ref: BackupRef) {
  const [files] = await bucket().getFiles({ prefix: `${ROOT}/${ref.id}/` });
  const inUse = (await ref.collection("prefs").get()).docs.map((doc) => doc.get("file"));
  const old = files.filter((file) => !inUse.includes(file.name)
    && Date.parse(`${file.metadata.timeCreated}`) < Date.now() - anHourInMilliseconds);
  await Promise.all(old.map((file) => file.delete({ ignoreNotFound: true })));
}

function scriptIn(doc: admin.firestore.DocumentSnapshot): unknown[] {
  try {
    return doc.get("scriptJson") ? [JSON.parse(doc.get("scriptJson"))] : [];
  } catch (e) {
    logger.warn(`Script ${doc.ref.path} skipped: ${e}`);
    return [];
  }
}

// Everything saved when no keys given
export async function loadPrefs(ref: BackupRef, keys?: string[]): Promise<Loaded> {
  const first = await readPrefs(ref, keys);
  if (first.lost.length === 0) return first;
  // Another save may have replaced the file
  const second = await readPrefs(ref, keys);
  if (second.lost.length > 0) logger.error(`Backup of ${ref.id} lost ${second.lost.join(", ")}`);
  return second;
}

async function readPrefs(ref: BackupRef, keys?: string[]): Promise<Loaded> {
  const wanted = (key: string) => keys === undefined || keys.includes(key);
  const { docs, scripts } = await admin.firestore().runTransaction(async (t) => {
    const docs = (await t.get(ref.collection("prefs"))).docs.filter((doc) => wanted(doc.id));
    const hadFile = docs.some((doc) => doc.id === SCRIPTS && doc.get("file") !== undefined);
    const scripts = hadFile || !wanted(SCRIPTS) ? [] : (await t.get(ref.collection("userscripts"))).docs;
    return { docs, scripts };
  }, { readOnly: true });

  const prefs: Prefs = {};
  const lost: string[] = [];
  for (const doc of docs) {
    const { prefKey, file } = doc.data();
    const value = prefKey === undefined && file !== undefined ? await readFile(file) : prefKey;
    if (value === undefined) lost.push(doc.id);
    else prefs[doc.id] = value;
  }
  if (scripts.length > 0) {
    prefs[SCRIPTS] = JSON.stringify(scripts.flatMap(scriptIn));
  }
  // An empty list counts as not saved
  if (prefs[SCRIPTS] === "[]") delete prefs[SCRIPTS];
  return { prefs, lost };
}

// The player document last, to allow retries
export async function deletePrefs(ref: BackupRef) {
  await admin.firestore().recursiveDelete(ref.collection("prefs"));
  await admin.firestore().recursiveDelete(ref.collection("userscripts"));
  await bucket().deleteFiles({ prefix: `${ROOT}/${ref.id}/`, force: true });
  await ref.delete();
}
