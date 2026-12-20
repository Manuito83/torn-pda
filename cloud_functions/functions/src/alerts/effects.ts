import { createHash } from "crypto";
import { logger } from "firebase-functions/v2";
import type { Reference } from "firebase-admin/database";
import { inTime } from "../shared/helpers";

const RTDB_READ_WAIT_MS = 10 * 1000;

export interface PassEffects {
  who: "functions" | "sweeper";
  send: boolean;
  write: boolean;
  sends: Record<string, number>;
  writes: Record<string, number>;
  onPlayerUpdate?: (uid: string, updates: Record<string, any>) => void;
  uid?: string;
  tracePercent: number;
  v2Percent: number;
  // Alerts left out by bad v2 data
  skips: Record<string, number>;
  // Sends of the traced player
  sent?: string[];
  // Slowest finished step of this player
  slowest?: { phase: string; ms: number };
  // Players still being checked, with start time
  running?: Map<string, number>;
  // Torn's answer, for the v2 comparison
  onStats?: (userStats: any) => void;
}

export function passEffects(
  who: "functions" | "sweeper",
  send: boolean,
  write: boolean,
  onPlayerUpdate?: (uid: string, updates: Record<string, any>) => void,
  tracePercent = 0,
  v2Percent = 0
): PassEffects {
  return { who, send, write, sends: {}, writes: {}, skips: {}, onPlayerUpdate, tracePercent, v2Percent };
}

export function playerHash(uid: string): string {
  return createHash("sha256").update(uid).digest("hex").slice(0, 10);
}

export function inPhase<T>(effects: PassEffects | undefined, phase: string, call: Promise<T>): Promise<T> {
  const slowest = effects?.slowest;
  if (!slowest) return call;
  const startedMs = Date.now();
  return call.finally(() => {
    const ms = Date.now() - startedMs;
    if (ms > slowest.ms) Object.assign(slowest, { phase, ms });
  });
}

export function readOnce(effects: PassEffects | undefined, ref: Reference) {
  return inPhase(effects, "rtdb", inTime(ref.once("value"), RTDB_READ_WAIT_MS, "RTDB timeout"));
}

// No effects means the functions: always act
export function mayAct(effects: PassEffects | undefined, kind: "send" | "write", what: string): boolean {
  if (!effects) return true;
  const counts = kind === "send" ? effects.sends : effects.writes;
  counts[what] = (counts[what] ?? 0) + 1;
  if (kind === "send" && effects.uid !== undefined) {
    logger.info(`Alert sent: ${effects.who} ${playerHash(effects.uid)} ${new Date().toISOString()} ${what}`);
    effects.sent?.push(what);
  }
  return effects[kind];
}

export function countsLine(counts: Record<string, number>): string {
  const keys = Object.keys(counts).sort();
  const total = keys.reduce((sum, key) => sum + counts[key], 0);
  return keys.length === 0 ? "0" : `${total} (${keys.map((key) => `${key}: ${counts[key]}`).join(", ")})`;
}

// Torn code, else the error text
export function countTornErrors(errors: any[]): Record<string, number> {
  const counts: Record<string, number> = {};
  for (const error of errors) {
    const key = typeof error?.code === "number" ? String(error.code) : String(error?.error ?? "unknown");
    counts[key] = (counts[key] ?? 0) + 1;
  }
  return counts;
}

export function tornErrorsLine(label: string, counts: Record<string, number>): string {
  const keys = Object.keys(counts).sort((a, b) => {
    const [na, nb] = [Number(a), Number(b)];
    if (Number.isInteger(na) && Number.isInteger(nb)) return na - nb;
    if (Number.isInteger(na) !== Number.isInteger(nb)) return Number.isInteger(na) ? -1 : 1;
    return a.localeCompare(b);
  });
  const total = keys.reduce((sum, key) => sum + counts[key], 0);
  const detail = keys.map((key) => `${key}: ${counts[key]}`).join(", ");
  return `${label} Torn errors: ${total}${total > 0 ? ` (${detail})` : ""}`;
}
