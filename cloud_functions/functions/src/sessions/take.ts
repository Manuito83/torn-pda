import { CheckerAnswer, Checked } from "./checker";
import { BASIC_LEVEL, beatsResult, isRecord, isTask, isWhole } from "./badges";
import { beatsLap } from "./races";
import { aDayInMilliseconds } from "../shared/helpers";

// Taken from the manifest
export interface Header {
  magic: string;
  version: number;
}

const STEPS_PER_SECOND = 120;
const HEADER_BYTES = 20;
const MAX_BYTES = 256 * 1024;
const MAX_BASE64 = Math.ceil(MAX_BYTES / 3) * 4;
const MAX_STEPS = 20 * 60 * STEPS_PER_SECOND;
const MAX_CHANGES = 16000;
export const BASE64 = /^[A-Za-z0-9+/]*={0,2}$/;

// Server clock against recorded time
const CLOCK_SLACK_SECONDS = 3;

export interface Take {
  bytes: Uint8Array;
  seed: number;
  steps: number;
  format: number;
}

// Undefined unless a recording header
export function readTake(raw: unknown, header: Header): Take | undefined {
  if (typeof raw !== "string" || raw.length > MAX_BASE64 || raw.length % 4 !== 0) return undefined;
  if (!BASE64.test(raw)) return undefined;
  const bytes = Buffer.from(raw, "base64");
  if (bytes.length < HEADER_BYTES || bytes.length > MAX_BYTES) return undefined;
  if (bytes.toString("latin1", 0, 3) !== header.magic || bytes[3] !== header.version) return undefined;
  if (bytes.readUInt16LE(4) !== STEPS_PER_SECOND) return undefined;
  const steps = bytes.readUInt32LE(10);
  const changes = bytes.readUInt32LE(14);
  if (steps === 0 || steps > MAX_STEPS || changes > MAX_CHANGES || changes > steps) return undefined;
  return { bytes: new Uint8Array(bytes), seed: bytes.readUInt32LE(6), steps, format: bytes.readUInt16LE(18) };
}

// Minutes past midnight UTC
export interface Hours {
  from: number;
  to: number;
}

const WINDOWED_TICKET_MS = 60 * 60 * 1000;
const isMinute = (value: unknown) => Number.isSafeInteger(value) && (value as number) >= 0 && (value as number) < 1440;

export function hoursFrom(raw: unknown): Record<string, Hours> | undefined {
  if (!isRecord(raw)) return undefined;
  const hours: Record<string, Hours> = {};
  for (const [task, window] of Object.entries(raw)) {
    if (!isTask(task) || !isRecord(window) || !isMinute(window.from) || !isMinute(window.to)) return undefined;
    hours[task] = { from: window.from as number, to: window.to as number };
  }
  return hours;
}

export function withinHours(hours: Hours, at: number): boolean {
  const minute = Math.floor((((at % aDayInMilliseconds) + aDayInMilliseconds) % aDayInMilliseconds) / 60_000);
  return hours.from <= hours.to ? minute >= hours.from && minute < hours.to : minute >= hours.from || minute < hours.to;
}

// Reason to refuse before checking
export function takeRejection(take: Take, seed: number, issuedAt: number, now: number, hours?: Hours): string | undefined {
  if (take.seed !== seed) return "seed";
  if ((now - issuedAt) / 1000 < take.steps / STEPS_PER_SECOND - CLOCK_SLACK_SECONDS) return "clock";
  if (hours === undefined) return undefined;
  if (!withinHours(hours, issuedAt)) return "hour";
  if (now - issuedAt >= WINDOWED_TICKET_MS) return "expired";
  return undefined;
}

export interface Claim {
  score?: number;
  net?: number;
  extra?: number;
  mark?: string;
}

const MAX_SCORE = 100;
const MARK = /^[0-9a-f]{16}$/;

export function readClaim(raw: unknown): Claim | undefined {
  if (!isRecord(raw)) return undefined;
  const claim: Claim = {};
  if (isWhole(raw.score) && (raw.score as number) <= MAX_SCORE) claim.score = raw.score as number;
  if (isWhole(raw.net)) claim.net = raw.net as number;
  if (isWhole(raw.extra)) claim.extra = raw.extra as number;
  if (typeof raw.mark === "string" && MARK.test(raw.mark)) claim.mark = raw.mark;
  return claim;
}

export function claimedPass(claim: Claim | undefined, take: Take, race: boolean): Checked | undefined {
  if (claim?.score === undefined || claim.extra === undefined || claim.mark === undefined) return undefined;
  if (race && claim.net === undefined) return undefined;
  return {
    passed: true, ended: true, score: claim.score, steps: take.steps, end: take.steps, extra: claim.extra,
    mark: claim.mark, format: take.format, ...(race ? { net: claim.net } : {}),
  };
}

export function mayCredit(badge: Record<string, any> | undefined, task: string, race: boolean, take: Take,
  claim: Claim | undefined): boolean {
  if (race) return claim?.net === undefined || beatsLap(badge?.races?.[task], claim.net, take.format);
  return claim?.score === undefined || beatsResult(badge?.tasks?.[task], claim.score);
}

// Reason to refuse the checker's answer
export function answerRejection(answer: CheckerAnswer, take: Take, level: number, assistAllowed = false): string | undefined {
  if (!("checked" in answer)) return "checker";
  const checked = answer.checked;
  if (!checked.ended || !checked.passed) return "failed";
  if (checked.end !== take.steps) return "steps";
  if (checked.format !== take.format) return "format";
  if (checked.extra > 0 && level > BASIC_LEVEL && !assistAllowed) return "extra";
  return undefined;
}
