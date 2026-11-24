export const FREE_LEVEL = 1;
export const BASIC_LEVEL = 2;
export const MAX_LEVEL = 4;

// Task ids per level, from the manifest
export type Levels = Record<number, string[]>;

export const isTask = (task: unknown) => typeof task === "string" && /^\w{1,40}$/.test(task);
export const isJob = (task: unknown) => typeof task === "string" && /^jobs\/\w{1,40}$/.test(task);

export const contractRun = (task: string) => /^contracts\/(\w{1,40})$/.exec(task)?.[1];
export const isRecord = (raw: unknown): raw is Record<string, unknown> =>
  typeof raw === "object" && raw !== null && !Array.isArray(raw);
export const isWhole = (value: unknown) => Number.isSafeInteger(value) && (value as number) >= 0;

const KEPT_MAPS = ["grants", "races"];

export function writePaths(fields: Record<string, unknown>): string[] {
  return Object.entries(fields).flatMap(([field, value]) =>
    KEPT_MAPS.includes(field) && isRecord(value) ? Object.keys(value).map((key) => `${field}.${key}`) : [field]);
}

// Undefined if malformed
export function levelsFrom(raw: unknown): Levels | undefined {
  if (!isRecord(raw)) return undefined;
  const levels: Levels = {};
  for (const [key, tasks] of Object.entries(raw)) {
    const level = Number(key);
    if (!Number.isSafeInteger(level) || level < BASIC_LEVEL || level > MAX_LEVEL || `${level}` !== key) return undefined;
    if (!Array.isArray(tasks) || (tasks.length === 0 && level === BASIC_LEVEL)) return undefined;
    if (!tasks.every(isTask)) return undefined;
    levels[level] = tasks;
  }
  return levels[BASIC_LEVEL] === undefined ? undefined : levels;
}

// Lowest level that lists the task
export function levelOfTask(levels: Levels, task: string): number | undefined {
  for (const [level, tasks] of Object.entries(levels)) {
    if (tasks.includes(task)) return Number(level);
  }
  return undefined;
}

// What the checker said
export interface StoredResult {
  score: number;
  end: number;
  extra: number;
  mark: string;
  format: number;
  at: number;
}

// Level in range, else shut
export function levelFrom(raw: unknown): number {
  return typeof raw === "number" && Number.isFinite(raw) ? Math.min(Math.max(Math.trunc(raw), 0), MAX_LEVEL) : 0;
}

// Higher of Remote Config and list
export function effectiveLevel(remote: unknown, listed: unknown): number {
  return Math.max(levelFrom(remote), levelFrom(listed));
}

export const beatsResult = (kept: StoredResult | undefined, score: number) => kept === undefined || score > kept.score;

// Best result per task
export function withResult(
  results: Record<string, StoredResult> | undefined,
  task: string,
  result: StoredResult
): Record<string, StoredResult> {
  if (results !== undefined && !beatsResult(results[task], result.score)) return results;
  return { ...results, [task]: result };
}

// Undefined if malformed or reserved
export function tokenFrom(raw: unknown): string | undefined {
  return typeof raw === "string" && /^[\w-]{20,64}$/.test(raw) && !/^__.*__$/.test(raw) ? raw : undefined;
}

export interface StoredToken {
  uid: string;
  playerId: number;
  task: string;
  seed: number;
  issuedAt: number;
  expireAt: { toMillis(): number };
}

// Same session, player and task
export function tokenIsValid(
  saved: StoredToken | undefined,
  uid: string,
  playerId: number,
  task: string,
  now: number
): saved is StoredToken {
  return saved !== undefined && saved.uid === uid && saved.playerId === playerId &&
    saved.task === task && saved.expireAt.toMillis() > now;
}

// Basic level tasks without a result
export function missingTasks(levels: Levels, results: Record<string, StoredResult> | undefined): string[] {
  return levels[BASIC_LEVEL].filter((task) => results?.[task] === undefined);
}
