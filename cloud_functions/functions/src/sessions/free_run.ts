import { isRecord, isWhole } from "./badges";
import { FreeSummary, TIMED_OUT, isBits, isDigest, isPlace } from "./checker";
import { dayOf, firstKept } from "./points";
import { FreeLimits } from "./free_limits";

const PLACE_POINTS = 10;
const TERRITORIES_PER_POINT = 10;
export const PLAYED_DAY_SECONDS = 5 * 60;
const MAX_SAMPLES = 1200;
const MAX_SAMPLES_TEXT = 150 * 1024;
const MAX_START = 1024;
const MAX_WINDOW_ID = 100_000;

const startText = (start: unknown) => {
  if (!isRecord(start)) return undefined;
  const text = JSON.stringify(start);
  return text.length <= MAX_START ? text : undefined;
};

const windowIdFrom = (raw: unknown) => (isWhole(raw) && (raw as number) <= MAX_WINDOW_ID ? (raw as number) : undefined);

export interface FreeLog {
  ticket: unknown;
  windowId: number;
  airSeconds: number;
  samples: string;
  digest: string;
  start: string;
}

export function readFreeLog(data: unknown): FreeLog | undefined {
  if (!isRecord(data)) return undefined;
  const { ticket, airSeconds, samples, digest } = data;
  const windowId = windowIdFrom(data.windowId), start = startText(data.start);
  if (windowId === undefined || start === undefined || !isWhole(airSeconds)) return undefined;
  if (!Array.isArray(samples) || samples.length === 0 || samples.length > MAX_SAMPLES) return undefined;
  const text = JSON.stringify(samples);
  if (text.length > MAX_SAMPLES_TEXT || !isDigest(digest)) return undefined;
  return { ticket, windowId, airSeconds: airSeconds as number, samples: text, digest, start };
}

export function readFreeJudge(data: unknown): { ticket: unknown; windowId: number; start: string } | undefined {
  if (!isRecord(data)) return undefined;
  const windowId = windowIdFrom(data.windowId), start = startText(data.start);
  return windowId === undefined || start === undefined ? undefined : { ticket: data.ticket, windowId, start };
}

export interface FreeDay {
  seconds: number;
  judged: number;
}

export interface FreeBadge {
  seconds: number;
  minutes: number;
  days: Record<string, FreeDay>;
  places: string[];
  territories: string;
  flagged: boolean;
  until: number;
}

export function freeBadgeFrom(raw: unknown, now: number): FreeBadge {
  const free = isRecord(raw) ? raw : {};
  const seconds = isWhole(free.seconds) ? (free.seconds as number) : 0;
  const first = firstKept(now);
  const days: Record<string, FreeDay> = {};
  if (isRecord(free.days)) {
    for (const [day, kept] of Object.entries(free.days)) {
      if (Number(day) >= first && isRecord(kept) && isWhole(kept.seconds) && isWhole(kept.judged)) {
        days[day] = { seconds: kept.seconds as number, judged: kept.judged as number };
      }
    }
  }
  return {
    seconds,
    minutes: Math.floor(seconds / 60),
    days,
    places: Array.isArray(free.places) ? free.places.filter(isPlace) : [],
    territories: isBits(free.territories) ? free.territories : "",
    flagged: free.flagged === true,
    until: isWhole(free.until) ? (free.until as number) : 0,
  };
}

export type Verdict = "ok" | "flagged" | "kept" | "rejected";

export interface FreeWindow {
  digest: string;
  start: string;
  seconds: number;
  day: number;
  wanted: boolean;
  judged?: Verdict;
}

export interface FreeSpan {
  issuedAt: number;
  expiresAt: number;
}

const countedFrom = (free: FreeBadge, ticket: FreeSpan) => Math.max(free.until, ticket.issuedAt);

export function creditedSeconds(airSeconds: number, free: FreeBadge, ticket: FreeSpan, now: number,
  limits: FreeLimits): number {
  const age = Math.floor((Math.min(now, ticket.expiresAt) - countedFrom(free, ticket)) / 1000);
  return Math.max(0, Math.min(airSeconds, limits.windowSeconds, age + limits.clockSlackSeconds));
}

export function repeatedLog(window: FreeWindow | undefined, digest: string): { wanted: boolean } | undefined {
  if (window?.digest !== digest) return undefined;
  return { wanted: window.wanted && window.judged === undefined };
}

export function logRejection(windows: Record<string, FreeWindow>, windowId: number, digestTaken: boolean,
  limits: FreeLimits): string | undefined {
  if (windows[`${windowId}`] !== undefined) return "window";
  if (digestTaken) return "digest";
  if (Object.keys(windows).length >= limits.windowsPerTicket) return "windows";
  return undefined;
}

const bitsOf = (text: string) => Buffer.from(text, "base64");

const bitCount = (bits: Buffer) => bits.reduce((sum, byte) => {
  let count = 0;
  for (let b = byte; b > 0; b &= b - 1) count++;
  return sum + count;
}, 0);

function union(a: Buffer, b: Buffer): Buffer {
  const out = Buffer.alloc(Math.max(a.length, b.length));
  for (let i = 0; i < out.length; i++) out[i] = (a[i] ?? 0) | (b[i] ?? 0);
  return out;
}

export type WantReason = "over" | "top";

export interface TopPlace {
  hours: boolean;
  points: boolean;
}

export const isOver = (summary: FreeSummary, limits: FreeLimits) =>
  summary.territoryCount > limits.maxTerritories || summary.places.length > limits.maxPlaces;

export const judgedToday = (free: FreeBadge, now: number) => free.days[`${dayOf(now)}`]?.judged ?? 0;

export const judgedOut = (free: FreeBadge, now: number, limits: FreeLimits) =>
  judgedToday(free, now) >= limits.judgedPerDay;

export function wantReason(summary: FreeSummary, free: FreeBadge, roll: number, top: TopPlace, now: number,
  limits: FreeLimits): WantReason | undefined {
  if (judgedOut(free, now, limits)) return undefined;
  if (isOver(summary, limits)) return "over";
  if (top.points) return "top";
  return top.hours && roll < limits.topRate ? "top" : undefined;
}

const dayIn = (free: FreeBadge, day: number) => free.days[`${day}`] ?? { seconds: 0, judged: 0 };

export function withCreditedTime(free: FreeBadge, seconds: number, day: number): FreeBadge {
  const kept = dayIn(free, day);
  const total = free.seconds + seconds;
  const days = { ...free.days, [`${day}`]: { ...kept, seconds: kept.seconds + seconds } };
  return { ...free, seconds: total, minutes: Math.floor(total / 60), days };
}

export function withLoggedWindow(free: FreeBadge, seconds: number, wanted: boolean, ticket: FreeSpan,
  now: number): FreeBadge {
  const taken = { ...free, until: countedFrom(free, ticket) + seconds * 1000 };
  return wanted ? taken : withCreditedTime(taken, seconds, dayOf(now));
}

export function withJudgeSpent(free: FreeBadge, now: number): FreeBadge {
  const day = dayOf(now);
  const kept = dayIn(free, day);
  return { ...free, days: { ...free.days, [`${day}`]: { ...kept, judged: kept.judged + 1 } } };
}

export const isPlayedDay = (free: FreeBadge, day: number) => dayIn(free, day).seconds >= PLAYED_DAY_SECONDS;

export function withJudgedWindow(free: FreeBadge, summary: FreeSummary): { free: FreeBadge; points: number } {
  const places = [...new Set([...free.places, ...summary.places])].sort();
  const kept = bitsOf(free.territories), bits = union(kept, bitsOf(summary.territories));
  const territoryPoints = (b: Buffer) => Math.floor(bitCount(b) / TERRITORIES_PER_POINT);
  const points = (places.length - free.places.length) * PLACE_POINTS + territoryPoints(bits) - territoryPoints(kept);
  return { free: { ...free, places, territories: bits.toString("base64") }, points };
}

type FreeRun = { unavailable: string } | { error: string } | { checked: { format: number }; summary: FreeSummary };

export function skippedRun(judge: { checker: { format: number }; take: { format: number } } | undefined):
  FreeRun | undefined {
  if (judge === undefined) return { unavailable: "checker missing" };
  const { checker, take } = judge;
  return take.format > checker.format ? { error: `format ${take.format} after ${checker.format}` } : undefined;
}

export function verdictOf(run: FreeRun, digest: string | undefined, format: number): Verdict {
  if ("unavailable" in run) return "kept";
  if ("error" in run) return run.error === TIMED_OUT ? "kept" : "rejected";
  return run.summary.digest === digest && run.checked.format === format ? "ok" : "flagged";
}

export function judgeRejection(window: FreeWindow | undefined, start: string): string | undefined {
  if (window === undefined) return "window";
  if (!window.wanted) return "unwanted";
  if (window.judged !== undefined) return "judged";
  if (window.start !== start) return "start";
  return undefined;
}
