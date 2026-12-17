import { HttpsError } from "firebase-functions/v2/https";
import { isRecord, isWhole } from "./badges";
import { dayOf } from "./points";

export const CALLS_PER_DAY = { begin: 100, end: 20, score: 20, log: 300, judge: 20 };

export type Call = keyof typeof CALLS_PER_DAY;

export type Calls = { day: number } & Partial<Record<Call, number>>;

export function callsToday(raw: unknown, now: number): Calls {
  const day = dayOf(now);
  if (!isRecord(raw) || raw.day !== day) return { day };
  const calls: Calls = { day };
  for (const call of Object.keys(CALLS_PER_DAY) as Call[]) {
    if (isWhole(raw[call])) calls[call] = raw[call] as number;
  }
  return calls;
}

export const callsOut = (raw: unknown, call: Call, now: number) =>
  (callsToday(raw, now)[call] ?? 0) >= CALLS_PER_DAY[call];

export const overLimit = () => new HttpsError("resource-exhausted", "limit", { reason: "limit" });

export function withCall(raw: unknown, call: Call, now: number): Calls {
  const calls = callsToday(raw, now);
  return { ...calls, [call]: (calls[call] ?? 0) + 1 };
}
