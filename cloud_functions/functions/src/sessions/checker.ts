import { createHash } from "crypto";
import { readFileSync } from "fs";
import * as path from "path";
import { Worker } from "worker_threads";
import { Levels, isWhole, levelsFrom } from "./badges";
import { Grants, Requires, grantsFrom, requiresFrom } from "./grants";
import { BASE64, Header, Hours, hoursFrom } from "./take";
import { Boards, Scored, acesFrom, boardsFrom, scoredFrom } from "./races";
import { passMarksFrom } from "./points";

// Built locally, never in git
export const CHECKER_DIR = path.join(__dirname, "..", "..", "checker");
const CHECK_TIMEOUT_MS = 15_000;
const WORKER = path.join(__dirname, "checker_worker.js");
const HEAP_MB = 256;

export interface CheckerFiles {
  checker: string;
  data: string;
  build: string;
  format: number;
  header: Header;
  levels: Levels;
  grants: Grants;
  requires: Record<string, Requires>;
  hours: Record<string, Hours>;
  boards: Boards;
  scored: Scored;
  aces: Record<string, number>;
  passMarks: Record<string, number>;
}

export interface Checked {
  passed: boolean;
  ended: boolean;
  score: number;
  steps: number;
  end: number | null;
  extra: number;
  mark: string;
  format: number;
  net?: number;
}

// unavailable: the checker never loaded
export type CheckerAnswer = { checked: Checked } | { error: string } | { unavailable: string };

const sha256 = (file: string) => createHash("sha256").update(readFileSync(file)).digest("hex");

// Error text if missing or altered
export function loadChecker(dir: string): CheckerFiles | string {
  try {
    const manifest = JSON.parse(readFileSync(path.join(dir, "manifest.json"), "utf8"));
    const checker = path.join(dir, path.basename(String(manifest.checker)));
    const data = path.join(dir, path.basename(String(manifest.data)));
    if (!Number.isSafeInteger(manifest.format)) return "manifest without format";
    const { magic, version } = manifest.header ?? {};
    if (typeof magic !== "string" || magic.length !== 3 || !Number.isSafeInteger(version)) {
      return "manifest without header";
    }
    const levels = levelsFrom(manifest.levels);
    if (levels === undefined) return "manifest without levels";
    const grants = grantsFrom(manifest.grants);
    if (grants === undefined) return "manifest without grants";
    const requires = requiresFrom(manifest.requires, grants);
    if (requires === undefined) return "manifest without requires";
    const hours = hoursFrom(manifest.hours);
    if (hours === undefined) return "manifest without hours";
    const boards = boardsFrom(manifest.boards);
    if (boards === undefined) return "manifest without boards";
    const scored = scoredFrom(manifest.scored, levels);
    if (scored === undefined) return "manifest without scored";
    const aces = acesFrom(manifest.ace, boards);
    if (aces === undefined) return "manifest without ace";
    const passMarks = passMarksFrom(manifest.passMarks, levels);
    if (passMarks === undefined) return "manifest without passMarks";
    if (sha256(checker) !== manifest.checkerSha256) return "checker does not match the manifest";
    if (sha256(data) !== manifest.dataSha256) return "data does not match the manifest";
    return {
      checker, data, build: `${manifest.checkerSha256}/${manifest.dataSha256}`,
      format: manifest.format, header: { magic, version }, levels, grants, requires, hours, boards,
      scored, aces, passMarks,
    };
  } catch (e) {
    return `${e}`;
  }
}

// Cached once loaded
export function cachedChecker(dir: string, load = loadChecker): () => CheckerFiles | string {
  let kept: CheckerFiles | undefined;
  return () => {
    if (kept !== undefined) return kept;
    const loaded = load(dir);
    if (typeof loaded !== "string") kept = loaded;
    return loaded;
  };
}

// Only a well formed answer counts
export function answerFrom(text: unknown): CheckerAnswer {
  let raw: any;
  try {
    raw = JSON.parse(String(text));
  } catch {
    return { error: "unreadable answer" };
  }
  if (typeof raw?.error === "string") return { error: raw.error };
  const { passed, ended, score, steps, end, extra, mark, format, net } = raw ?? {};
  if (typeof passed !== "boolean" || typeof ended !== "boolean" || typeof mark !== "string") {
    return { error: "malformed answer" };
  }
  if (!isWhole(score) || !isWhole(steps) || !isWhole(extra) || !isWhole(format)) {
    return { error: "malformed answer" };
  }
  if (end !== null && !isWhole(end)) return { error: "malformed answer" };
  if (net !== undefined && !isWhole(net)) return { error: "malformed answer" };
  return { checked: { passed, ended, score, steps, end, extra, mark, format, ...(net === undefined ? {} : { net }) } };
}

const MAX_BITS = 1024;
const DIGEST = /^[0-9a-f]{16}$/;

export const isPlace = (place: unknown): place is string =>
  typeof place === "string" && place.length > 0 && place.length <= 80;
export const isBits = (bits: unknown): bits is string =>
  typeof bits === "string" && bits.length <= MAX_BITS && BASE64.test(bits);
export const isDigest = (digest: unknown): digest is string => typeof digest === "string" && DIGEST.test(digest);

export interface FreeSummary {
  places: string[];
  territories: string;
  territoryCount: number;
  airSeconds: number;
  digest: string;
}

export function summaryAnswerFrom(text: unknown): { summary: FreeSummary } | { error: string } {
  let raw: any;
  try {
    raw = JSON.parse(String(text));
  } catch {
    return { error: "unreadable answer" };
  }
  if (typeof raw?.error === "string") return { error: raw.error };
  const { places, territories, territoryCount, airSeconds, digest } = raw ?? {};
  if (!Array.isArray(places) || !places.every(isPlace) || !isBits(territories)) return { error: "malformed summary" };
  if (!isWhole(territoryCount) || !isWhole(airSeconds) || !isDigest(digest)) return { error: "malformed summary" };
  return { summary: { places, territories, territoryCount, airSeconds, digest } };
}

export const TIMED_OUT = "timeout";

type Entry = "sessionCheck" | "summaryCheck" | "freeCheck";
type Ran<T> = T | { error: string } | { unavailable: string };

// One take per worker, killed late
function runEntry<T>(
  files: CheckerFiles,
  entry: Entry,
  args: unknown[],
  read: (text: unknown) => T | { error: string },
  timeoutMs: number,
  workerFile: string
): Promise<Ran<T>> {
  return new Promise((resolve) => {
    let worker: Worker;
    try {
      worker = new Worker(workerFile, {
        workerData: { checker: files.checker, data: files.data, entry, args },
        resourceLimits: { maxOldGenerationSizeMb: HEAP_MB },
        env: {},
      });
    } catch (e) {
      resolve({ unavailable: `worker not created: ${e}` });
      return;
    }
    let done = false;
    let loaded = false;
    const finish = (answer: Ran<T>) => {
      if (done) return;
      done = true;
      clearTimeout(timer);
      worker.terminate();
      resolve(answer);
    };
    const failed = (text: string) => finish(loaded ? { error: text } : { unavailable: text });
    const timer = setTimeout(() => finish({ error: TIMED_OUT }), timeoutMs);
    worker.on("message", (text) => {
      if (typeof text === "object" && text?.loaded === true) loaded = true;
      else finish(read(text));
    });
    worker.once("error", (e) => failed(`worker: ${e}`));
    worker.once("exit", (code) => failed(`worker exit ${code}`));
  });
}

export function runChecker(
  files: CheckerFiles,
  task: string,
  recording: Uint8Array,
  seed: number,
  ticket?: string,
  timeoutMs = CHECK_TIMEOUT_MS,
  workerFile = WORKER
): Promise<CheckerAnswer> {
  const args = ticket === undefined ? [task, recording, seed] : [task, recording, seed, ticket];
  return runEntry(files, "sessionCheck", args, answerFrom, timeoutMs, workerFile);
}

export function runSummary(files: CheckerFiles, samples: string, start: string, ticket: string,
  timeoutMs = CHECK_TIMEOUT_MS, workerFile = WORKER): Promise<Ran<{ summary: FreeSummary }>> {
  return runEntry(files, "summaryCheck", [samples, start, ticket], summaryAnswerFrom, timeoutMs, workerFile);
}

export function runFreeCheck(files: CheckerFiles, recording: Uint8Array, seed: number, ticket: string, start: string,
  timeoutMs = CHECK_TIMEOUT_MS, workerFile = WORKER): Promise<Ran<{ checked: Checked; summary: FreeSummary }>> {
  const read = (text: unknown) => {
    const answer = answerFrom(text);
    if (!("checked" in answer)) return answer;
    const summary = summaryAnswerFrom(text);
    return "error" in summary ? summary : { checked: answer.checked, summary: summary.summary };
  };
  return runEntry(files, "freeCheck", [recording, seed, ticket, start], read, timeoutMs, workerFile);
}
