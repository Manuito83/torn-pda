import { BASIC_LEVEL, Levels, StoredResult, contractRun, isRecord, levelOfTask } from "./badges";
import { aDayInMilliseconds } from "../shared/helpers";
import type { Scored } from "./races";

const LESSON_POINTS = 10;
const EXAM_POINTS = 25;
const EXAM_BONUS = 25;
const CHECKRIDE_POINTS = 100;
const GRADED_CAP = 25;
export const ACE_POINTS = 100;
const GRANT_POINTS: Record<string, number> = { basic: 50, night: 40, fog: 40, rotor: 60, duke: 120, manuito: 300 };
// None, bronze, silver, gold
const EASY_MEDALS = [0, 20, 40, 70];
const HARD_MEDALS = [0, 60, 120, 200];
export const DAYS_KEPT = 30;

export interface Points {
  total: number;
  days: Record<string, number>;
}

export type TaskKind = "lesson" | "exam" | "checkride" | "graded";

export const dayOf = (at: number) => Number(new Date(at).toISOString().slice(0, 10).replace(/-/g, ""));

export const halved = (points: number, assisted: boolean) => (assisted ? Math.floor(points / 2) : points);

export function taskKind(task: string, levels: Levels, scored: Scored): TaskKind | undefined {
  if ([scored.missions, scored.contracts, scored.jobs, scored.board].some((tasks) => tasks.includes(task))) return "graded";
  if (levels[BASIC_LEVEL].includes(task)) return "lesson";
  const top = Math.max(...Object.keys(levels).map(Number));
  if (top > BASIC_LEVEL && levels[top].includes(task)) return "checkride";
  return Object.values(levels).some((tasks) => tasks.includes(task)) ? "exam" : undefined;
}

export function passMarksFrom(raw: unknown, levels: Levels): Record<string, number> | undefined {
  if (!isRecord(raw)) return undefined;
  const marks: Record<string, number> = {};
  for (const [task, mark] of Object.entries(raw)) {
    if (levelOfTask(levels, contractRun(task) ?? task) === undefined) return undefined;
    if (!Number.isSafeInteger(mark) || (mark as number) < 0 || (mark as number) >= 100) return undefined;
    marks[task] = mark as number;
  }
  return marks;
}

export function examPoints(score: number, pass: number | undefined): number {
  if (pass === undefined) return EXAM_POINTS;
  const bonus = Math.floor((EXAM_BONUS * Math.max(0, score - pass)) / (100 - pass));
  return EXAM_POINTS + Math.min(EXAM_BONUS, bonus);
}

function fullPoints(kind: TaskKind, score: number, pass: number | undefined): number {
  switch (kind) {
    case "lesson":
      return LESSON_POINTS;
    case "exam":
      return examPoints(score, pass);
    case "checkride":
      return CHECKRIDE_POINTS;
    case "graded":
      return Math.min(GRADED_CAP, Math.floor(score / 4));
  }
}

export function taskPoints(kind: TaskKind | undefined, result: StoredResult | undefined, pass?: number): number {
  if (kind === undefined || result === undefined) return 0;
  return halved(fullPoints(kind, result.score, pass), result.extra > 0);
}

export const taskDelta = (kind: TaskKind | undefined, old: StoredResult | undefined, kept: StoredResult | undefined,
  pass?: number) => Math.max(0, taskPoints(kind, kept, pass) - taskPoints(kind, old, pass));

export const grantPoints = (due: string[]) => due.reduce((sum, id) => sum + (GRANT_POINTS[id] ?? 0), 0);

export function medalPoints(medal: number, hard: boolean, assisted: boolean): number {
  return halved((hard ? HARD_MEDALS : EASY_MEDALS)[medal] ?? 0, assisted);
}

export const firstKept = (now: number) => dayOf(now - (DAYS_KEPT - 1) * aDayInMilliseconds);

export function withPoints(raw: unknown, delta: number, now: number): Points {
  const total = isRecord(raw) && Number.isSafeInteger(raw.total) ? (raw.total as number) : 0;
  const first = firstKept(now);
  const days: Record<string, number> = {};
  if (isRecord(raw) && isRecord(raw.days)) {
    for (const [day, points] of Object.entries(raw.days)) {
      if (Number(day) >= first && Number.isSafeInteger(points)) days[day] = points as number;
    }
  }
  const today = `${dayOf(now)}`;
  if (delta > 0) days[today] = (days[today] ?? 0) + delta;
  return { total: total + delta, days };
}

export function withFlownDay(raw: unknown, now: number, flown = dayOf(now)): number[] {
  const first = firstKept(now);
  const days = new Set(Array.isArray(raw) ? raw.filter((day) => Number.isSafeInteger(day) && day >= first) : []);
  days.add(flown);
  return [...days].sort((a, b) => a - b);
}

export function entryFields(badge: Record<string, unknown> | undefined, delta: number, faction: number, now: number) {
  return { points: withPoints(badge?.points, delta, now), flownDays: withFlownDay(badge?.flownDays, now), faction };
}
