import * as admin from "firebase-admin";
import { isRecord } from "./badges";
import { Checked } from "./checker";
import { Points, dayOf } from "./points";
import { Claim } from "./take";

export type Unchecked = Record<string, { points: number; at: number }>;

export interface KeptRun {
  playerId: number;
  task: string;
  recording: Buffer;
  seed: number;
  conditions: string | null;
  claim: Claim;
  at: number;
  // Best run before the unchecked ones
  before: Record<string, unknown> | null;
  build: string;
  tries: number;
}

export const keptRunRef = (playerId: number, task: string) =>
  admin.firestore().collection("kept_runs").doc(`${playerId}_${task.replace("/", "-")}`);

export const uncheckedOf = (badge: Record<string, any> | undefined): Unchecked =>
  (isRecord(badge?.unchecked) ? badge.unchecked : {}) as Unchecked;

export function withUnchecked(old: Unchecked, task: string, points: number, at: number): Unchecked {
  return { ...old, [task]: { points: (old[task]?.points ?? 0) + points, at } };
}

export function withoutTask(old: Unchecked, task: string): Unchecked {
  return Object.fromEntries(Object.entries(old).filter(([kept]) => kept !== task));
}

export function claimRefusal(claimed: Claim | undefined, checked: Checked, race: boolean): "net" | "claim" | undefined {
  if (race && checked.net === undefined) return "net";
  const differs = claimed !== undefined && (checked.score !== claimed.score || checked.net !== claimed.net ||
    checked.extra !== claimed.extra || checked.mark !== claimed.mark);
  return differs ? "claim" : undefined;
}

export const isFalse = (reason: string) => !["checker", "net"].includes(reason);

export function lessPoints(points: Points, taken: { points: number; at: number }): Points {
  const day = `${dayOf(taken.at)}`;
  const days = { ...points.days };
  if (days[day] !== undefined) days[day] = Math.max(0, days[day] - taken.points);
  return { total: Math.max(0, points.total - taken.points), days };
}

// The badge once a kept run fails
export function voided(badge: Record<string, any>, run: Pick<KeptRun, "task" | "at" | "before">, race: boolean) {
  const field = race ? "races" : "tasks";
  const taken = uncheckedOf(badge)[run.task];
  const points = lessPoints({ total: badge.points?.total ?? 0, days: badge.points?.days ?? {} }, taken);
  const runs = { ...badge[field] };
  if (runs[run.task]?.at === run.at) {
    if (run.before === null) delete runs[run.task];
    else runs[run.task] = run.before;
  }
  return { points, [field]: runs };
}
