import {
  BASIC_LEVEL, FREE_LEVEL, Levels, StoredResult, contractRun, isJob, isRecord, isTask, levelFrom, levelOfTask, withResult,
} from "./badges";
import { Requires } from "./grants";
import { ACE_POINTS, dayOf, entryFields, medalPoints, taskDelta } from "./points";
import { FREE_TASK } from "./ticket";

// Times in tenths
export interface Board {
  level: number;
  gold: number;
  silver: number;
  bronze: number;
  hard: boolean;
}

export type Boards = Record<string, Board>;

export interface Scored {
  missions: string[];
  contracts: string[];
  jobs: string[];
  board: string[];
}

const isTenths = (value: unknown) => Number.isSafeInteger(value) && (value as number) > 0;

export function boardsFrom(raw: unknown): Boards | undefined {
  if (!isRecord(raw)) return undefined;
  const boards: Boards = {};
  for (const [task, board] of Object.entries(raw)) {
    if (!isTask(task) || !isRecord(board)) return undefined;
    const { level, gold, silver, bronze, hard } = board;
    if (typeof level !== "number" || levelFrom(level) !== level || level < 2) return undefined;
    if (![gold, silver, bronze].every(isTenths)) return undefined;
    if (!((gold as number) <= (silver as number) && (silver as number) <= (bronze as number))) return undefined;
    if (hard !== undefined && typeof hard !== "boolean") return undefined;
    boards[task] = { level, gold: gold as number, silver: silver as number, bronze: bronze as number, hard: hard === true };
  }
  return boards;
}

export function acesFrom(raw: unknown, boards: Boards): Record<string, number> | undefined {
  if (!isRecord(raw)) return undefined;
  const aces: Record<string, number> = {};
  for (const task of Object.keys(boards)) {
    if (!isTenths(raw[task])) return undefined;
    aces[task] = raw[task] as number;
  }
  return aces;
}

export function scoredFrom(raw: unknown, levels: Levels): Scored | undefined {
  if (!isRecord(raw)) return undefined;
  const { missions, contracts, jobs, board } = raw;
  if (![missions, contracts, jobs, board].every(Array.isArray)) return undefined;
  if (!(missions as unknown[]).every(isTask) || !(jobs as unknown[]).every(isJob)) return undefined;
  if (!(board as unknown[]).every((task) => isTask(task) && task !== FREE_TASK)) return undefined;
  if (!(contracts as unknown[]).every((task) =>
    typeof task === "string" && levelOfTask(levels, contractRun(task) ?? "") !== undefined)) {
    return undefined;
  }
  return {
    missions: missions as string[], contracts: contracts as string[], jobs: jobs as string[], board: board as string[],
  };
}

export interface SignedTask {
  kind: "race" | "mission" | "contract" | "job" | "board" | "free";
  level: number;
  requires?: Requires;
}

export function signedTask(
  files: { boards: Boards; scored: Scored; levels: Levels; requires: Record<string, Requires> },
  task: string
): SignedTask | undefined {
  if (task === FREE_TASK) return { kind: "free", level: FREE_LEVEL };
  const board = files.boards[task];
  if (board !== undefined) return { kind: "race", level: board.level, requires: files.requires[task] };
  const mission = files.scored.missions.includes(task) ? levelOfTask(files.levels, task) : undefined;
  if (mission !== undefined) return { kind: "mission", level: mission, requires: files.requires[task] };
  if (files.scored.jobs.includes(task)) return { kind: "job", level: BASIC_LEVEL };
  if (files.scored.board.includes(task)) return { kind: "board", level: BASIC_LEVEL };
  if (!files.scored.contracts.includes(task)) return undefined;
  const run = contractRun(task) as string;
  const level = levelOfTask(files.levels, run) as number;
  return { kind: "contract", level, requires: { badges: [], tasks: [run] } };
}

export interface RaceRecord {
  net: number;
  at: number;
  mark: string;
  format: number;
  assisted: boolean;
  ace: boolean;
}

function raceRecordOf(raw: unknown): RaceRecord | undefined {
  if (!isRecord(raw) || !Number.isSafeInteger(raw.net) || !Number.isSafeInteger(raw.format)) return undefined;
  return raw as unknown as RaceRecord;
}

export const medalOf = (board: Board, net: number) =>
  net <= board.gold ? 3 : net <= board.silver ? 2 : net <= board.bronze ? 1 : 0;

export interface Lap {
  net: number;
  at: number;
  mark: string;
  format: number;
  assisted: boolean;
}

export function beatsLap(old: unknown, net: number, format: number): boolean {
  const kept = raceRecordOf(old);
  return kept === undefined || kept.format < format || kept.net > net;
}

export function raceUpdate(old: unknown, lap: Lap, board: Board, ace: number): { record: RaceRecord; points: number } | undefined {
  if (!beatsLap(old, lap.net, lap.format)) return undefined;
  const kept = raceRecordOf(old);
  const aced = !lap.assisted && lap.net <= ace;
  const record = { ...lap, ace: kept?.ace === true || aced };
  const medals = (r: RaceRecord) => medalPoints(medalOf(board, r.net), board.hard, r.assisted);
  const medalDelta = Math.max(0, medals(record) - (kept === undefined ? 0 : medals(kept)));
  return { record, points: medalDelta + (aced && kept?.ace !== true ? ACE_POINTS : 0) };
}

export const TOP_SIZE = 10;

export interface TopLap {
  playerId: number;
  net: number;
}

export function withTopLap(raw: unknown, playerId: number, net: number): TopLap[] | undefined {
  const laps = (Array.isArray(raw) ? raw : []).filter((lap): lap is TopLap =>
    isRecord(lap) && Number.isSafeInteger(lap.playerId) && Number.isSafeInteger(lap.net));
  const own = laps.find((lap) => lap.playerId === playerId);
  if (own !== undefined && own.net <= net) return undefined;
  const others = laps.filter((lap) => lap.playerId !== playerId);
  // Ties keep the earlier lap ahead
  const at = others.findIndex((lap) => lap.net > net);
  const top = [...others];
  top.splice(at === -1 ? top.length : at, 0, { playerId, net });
  return top.slice(0, TOP_SIZE).some((lap) => lap.playerId === playerId) ? top.slice(0, TOP_SIZE) : undefined;
}

export const topDocId = (task: string, format: number) => `${task}_p${format}`;

export const replayKey = (task: string, format: number, playerId: number) =>
  `squawk/replays/${task}/p${format}/${playerId}.bin`;

export interface SignedRun {
  task: string;
  signed: SignedTask;
  result: StoredResult;
  net?: number;
}

export interface SignedEntry {
  write?: Record<string, unknown>;
  points: number;
  top?: TopLap[];
}

export function signedEntry(
  badge: Record<string, any> | undefined,
  run: SignedRun,
  files: { boards: Boards; aces: Record<string, number> },
  top: unknown,
  player: { playerId: number; name: string },
  faction: number
): SignedEntry {
  const { task, result, net } = run;
  const fields: Record<string, unknown> = {};
  let points = 0;
  let laps: TopLap[] | undefined;
  if (run.signed.kind === "race" && net !== undefined) {
    const lap = { net, at: result.at, mark: result.mark, format: result.format, assisted: result.extra > 0 };
    const update = raceUpdate(badge?.races?.[task], lap, files.boards[task], files.aces[task]);
    if (update !== undefined) {
      fields.races = { [task]: update.record };
      points = update.points;
      laps = withTopLap(top, player.playerId, net);
    }
  } else if (run.signed.kind !== "race" && run.signed.kind !== "free") {
    const tasks = withResult(badge?.tasks, task, result);
    if (tasks !== badge?.tasks) {
      fields.tasks = tasks;
      points = taskDelta("graded", badge?.tasks?.[task], tasks[task]);
    }
  }
  const entry = entryFields(badge, points, faction, result.at);
  const playedToday = Array.isArray(badge?.flownDays) && badge.flownDays.includes(dayOf(result.at));
  if (Object.keys(fields).length === 0 && playedToday && badge?.faction === faction) return { points, top: laps };
  return { write: { playerId: player.playerId, name: player.name, updatedAt: result.at, ...fields, ...entry }, points, top: laps };
}
