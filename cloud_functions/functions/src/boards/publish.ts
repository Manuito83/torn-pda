import { logger } from "firebase-functions/v2";
import { GZIP, R2Client, R2Files, STATE_CACHE, decodeGzip, digest, encodeGzip } from "../shared/r2";
import { anHourInMilliseconds } from "../shared/helpers";
import { isRecord } from "../sessions/badges";
import { Grants } from "../sessions/grants";
import { dayOf } from "../sessions/points";
import { uncheckedOf } from "../sessions/kept_runs";
import { Boards, TOP_SIZE, replayKey, topDocId } from "../sessions/races";
import { FactionLookup, FactionName, refreshFactionNames } from "./factions";
import { RacerRow, factionsDoc, hoursDoc, mergedRows, publishedRows, racersDoc, statsDoc } from "./racer_files";
import { RaceFile, lapOn, raceFile, withEras } from "./race_files";
import { Marks, Reviewed, marksWith, noMarks, reportedLapOf } from "./reports";

export const PREFIX = "squawk/";
export const RACERS_KEY = `${PREFIX}racers.json.gz`;
export const HOURS_KEY = `${PREFIX}hours.json.gz`;
export const FACTIONS_KEY = `${PREFIX}factions.json.gz`;
export const STATS_KEY = `${PREFIX}stats.json.gz`;
export const raceKey = (race: string, era: number) => `${PREFIX}boards/${race}/p${era}.json.gz`;

// Late commits with older updatedAt
const OVERLAP_MS = 2 * 60 * 1000;
const READ_UNTIL_MS = 50_000;
const ASK_UNTIL_MS = 60_000;
const UPLOAD_UNTIL_MS = 90_000;

export type Bucket = R2Files & Pick<R2Client, "remove">;

export interface PublishState {
  cursor: number;
  hourCursor: number;
  fullDay: number;
  fullTried: number;
  eras: Record<string, number[]>;
  published: Record<string, string>;
  marks: Marks;
  hidden: number[];
}

export interface PublishDeps {
  r2: Bucket;
  readState(): Promise<{ state: unknown; names: unknown }>;
  writeState(state: PublishState): Promise<void>;
  writeNames(names: Record<string, FactionName>): Promise<void>;
  badgesSince(since: number, inTime: () => boolean): Promise<Record<string, any>[] | undefined>;
  badgesOf(ids: number[]): Promise<Record<string, any>[]>;
  tops(boards: string[]): Promise<Record<string, unknown>>;
  reportsSince(since: number): Promise<unknown[]>;
  lookup: FactionLookup;
  checker(): { boards: Boards; grants: Grants } | undefined;
  clockMs(): number;
}

const numbers = (raw: unknown) => Object.fromEntries(Object.entries(isRecord(raw) ? raw : {})
  .filter(([, v]) => Number.isSafeInteger(v))) as Record<string, number>;

function stateFrom(raw: unknown): PublishState {
  const state: PublishState = {
    cursor: 0, hourCursor: 0, fullDay: 0, fullTried: 0, eras: {}, published: {}, marks: noMarks(), hidden: [],
  };
  if (!isRecord(raw)) return state;
  for (const field of ["cursor", "hourCursor", "fullDay", "fullTried"] as const) {
    if (Number.isSafeInteger(raw[field])) state[field] = raw[field] as number;
  }
  if (Array.isArray(raw.hidden)) state.hidden = raw.hidden.filter(Number.isSafeInteger);
  if (isRecord(raw.eras)) state.eras = raw.eras as PublishState["eras"];
  if (isRecord(raw.published)) state.published = raw.published as PublishState["published"];
  if (isRecord(raw.marks)) {
    const { reported, removed, banned } = raw.marks;
    state.marks = { reported: numbers(reported), removed: numbers(removed),
      banned: Array.isArray(banned) ? banned.filter(Number.isSafeInteger) : [] };
  }
  return state;
}

async function readJson(r2: R2Files, key: string): Promise<unknown> {
  const raw = await r2.get(key);
  if (raw === null) return undefined;
  try {
    return decodeGzip(raw);
  } catch (e) {
    logger.warn(`publishBoards: ${key} unreadable, rebuilt: ${e}`);
    return undefined;
  }
}

function replayNets(entries: unknown): Map<number, number> {
  const nets = new Map<number, number>();
  for (const e of Array.isArray(entries) ? entries : []) {
    if (Number.isSafeInteger(e?.playerId) && Number.isSafeInteger(e?.net)) nets.set(e.playerId, e.net);
  }
  return nets;
}

async function uncheckedTop(rows: RacerRow[], deps: PublishDeps): Promise<number[]> {
  const ids = [...rows].sort((a, b) => b.points - a.points).slice(0, TOP_SIZE).map((row) => row.id);
  const badges = ids.length ? await deps.badgesOf(ids) : [];
  return badges.filter((b) => Object.keys(uncheckedOf(b)).length > 0).map((b) => b.playerId);
}

function factionCounts(factions: number[]): Map<number, number> {
  const counts = new Map<number, number>();
  for (const id of factions) counts.set(id, (counts.get(id) ?? 0) + 1);
  return counts;
}

function goneReplays(reports: Reviewed[], eras: Record<string, number[]>, tops: Record<string, unknown>) {
  const keys = new Set<string>();
  for (const r of reports) {
    const back = replayNets(tops[topDocId(r.race, r.format)]).has(r.playerId);
    if (r.status === "removed" && !back) keys.add(replayKey(r.race, r.format, r.playerId));
    if (r.status !== "banned") continue;
    for (const [race, list] of Object.entries(eras)) for (const era of list) keys.add(replayKey(race, era, r.playerId));
  }
  return [...keys];
}

export async function runPublish(deps: PublishDeps): Promise<void> {
  const startMs = deps.clockMs();
  const before = (limitMs: number) => () => deps.clockMs() - startMs < limitMs;
  const saved = await deps.readState();
  const state = stateFrom(saved.state);
  const names: Record<string, FactionName> = isRecord(saved.names) ? { ...saved.names } as any : {};
  const checker = deps.checker();
  const read = async (key: string) => {
    const doc = await readJson(deps.r2, key);
    if (doc === undefined && key in state.published) {
      delete state.published[key];
      state.fullDay = 0;
    }
    return doc;
  };
  const fullDue = startMs - state.fullTried >= anHourInMilliseconds;
  let full = fullDue && state.fullDay !== dayOf(startMs);
  let slow = full || startMs - state.hourCursor >= anHourInMilliseconds;
  const racersFile = slow ? await read(RACERS_KEY) : undefined;
  const hoursFile = slow ? await read(HOURS_KEY) : undefined;
  if (slow && racersFile === undefined) {
    full = fullDue;
    slow = fullDue;
  }
  if (full) {
    state.fullTried = startMs;
    await deps.writeState(state);
  }
  const since = full ? -1 : (slow ? state.hourCursor : state.cursor) - OVERLAP_MS;

  const badges = await deps.badgesSince(since, before(READ_UNTIL_MS));
  if (badges === undefined) {
    logger.warn(`publishBoards: badges since ${since} not read in time, skipped`);
    return;
  }
  const fresh = new Map(badges.filter((b) => Number.isSafeInteger(b.playerId) && b.playerId > 0)
    .map((b) => [b.playerId as number, b]));
  const reports = (await deps.reportsSince(state.cursor - OVERLAP_MS)).map(reportedLapOf)
    .filter((r): r is Reviewed => r !== undefined);
  const reviewed = [...new Set([...reports.map((r) => r.playerId), ...(slow ? state.hidden : [])])]
    .filter((id) => !fresh.has(id));
  for (const badge of reviewed.length ? await deps.badgesOf(reviewed) : []) fresh.set(badge.playerId, badge);
  const freshList = [...fresh.values()];
  state.marks = marksWith(state.marks, reports);
  const { marks } = state;
  withEras(state.eras, freshList);

  const rows = slow ? mergedRows(publishedRows(racersFile, hoursFile), freshList, new Set(marks.banned), checker?.grants,
    startMs, full) : [];
  const asked = factionCounts((slow ? rows : freshList).map((r) => r.faction));
  const tagsBefore = [...asked.keys()].map((id) => names[id]?.tag);
  const cacheChanged = await refreshFactionNames(asked, names, deps.lookup, startMs, before(ASK_UNTIL_MS));
  const retagged = [...asked.keys()].some((id, i) => names[id]?.tag !== tagsBefore[i]);

  const reviewedOn = (race: string, era: number) => new Set(reports
    .filter((r) => r.status === "banned" || (r.race === race && r.format === era)).map((r) => r.playerId));
  const current = Object.entries(state.eras).map(([race, eras]) => {
    const era = Math.max(...eras);
    return { race, era, newLaps: full || freshList.some((b) => lapOn(b, race, era) !== undefined) };
  }).filter((r) => r.newLaps || slow || retagged || reviewedOn(r.race, r.era).size > 0);
  const frozen = Object.entries(state.eras)
    .flatMap(([race, eras]) => eras.filter((era) => era < Math.max(...eras)).map((era) => ({ race, era })))
    .map((r) => ({ ...r, players: reviewedOn(r.race, r.era) }))
    .filter((r) => r.players.size > 0);
  const topIds = [...new Set([...current.filter((r) => r.newLaps).map((r) => topDocId(r.race, r.era)),
    ...reports.filter((r) => r.status === "removed").map((r) => topDocId(r.race, r.format))])];
  const tops = topIds.length ? await deps.tops(topIds) : {};

  const boards: RaceFile[] = [];
  for (const { race, era, newLaps } of current) {
    const base = full ? undefined : await read(raceKey(race, era));
    boards.push(raceFile(base, freshList, {
      race, era, board: checker?.boards[race], marks, names, full, now: startMs,
      replays: newLaps ? replayNets(tops[topDocId(race, era)]) : undefined,
    }));
  }
  const halls: RaceFile[] = [];
  for (const { race, era, players } of frozen) {
    const base = await readJson(deps.r2, raceKey(race, era));
    const entries = isRecord(base) && Array.isArray(base.entries) ? base.entries : [];
    if (!entries.some((e) => players.has(e?.id))) continue;
    halls.push(raceFile(base, [], { race, era, marks, names, full: false, now: startMs }));
  }

  const hidden = slow ? await uncheckedTop(rows, deps) : [];
  const files: { key: string; doc: Record<string, unknown>; hourly?: true }[] = [...boards, ...halls]
    .map((b) => ({ key: raceKey(b.race, b.era), doc: b as unknown as Record<string, unknown> }));
  if (slow) {
    const leaders = Object.fromEntries(boards.map((b) => [b.race, b.entries]));
    const totals = Object.fromEntries(boards.map((b) => [b.race, { era: b.era, eras: state.eras[b.race], total: b.total }]));
    const shown = rows.filter((row) => !hidden.includes(row.id));
    files.push({ key: RACERS_KEY, doc: racersDoc(shown, names, startMs), hourly: true });
    files.push({ key: HOURS_KEY, doc: hoursDoc(rows, names, startMs), hourly: true });
    files.push({ key: FACTIONS_KEY, doc: factionsDoc(rows, names, leaders, startMs), hourly: true });
    files.push({ key: STATS_KEY, doc: statsDoc(rows, totals, startMs), hourly: true });
  }

  let boardsUp = true;
  let hourlyUp = true;
  let sent = 0;
  for (const { key, doc, hourly } of files) {
    const hash = digest(doc, STATE_CACHE);
    if (state.published[key] === hash) continue;
    try {
      if (!before(UPLOAD_UNTIL_MS)()) throw new Error("out of time");
      await deps.r2.put(key, encodeGzip(doc), GZIP, STATE_CACHE);
      state.published[key] = hash;
      sent++;
    } catch (e) {
      if (hourly) hourlyUp = false;
      else boardsUp = false;
      logger.error(`publishBoards: upload of ${key} failed: ${e}`);
    }
  }
  for (const key of goneReplays(reports, state.eras, tops)) {
    try {
      await deps.r2.remove(key);
    } catch (e) {
      boardsUp = false;
      logger.error(`publishBoards: replay ${key} not removed: ${e}`);
    }
  }
  if (slow) state.hidden = hourlyUp ? hidden : [...new Set([...state.hidden, ...hidden])];
  if (boardsUp) state.cursor = startMs;
  if (slow && boardsUp && hourlyUp) state.hourCursor = startMs;
  if (full && boardsUp && hourlyUp) state.fullDay = dayOf(startMs);
  if (cacheChanged) await deps.writeNames(names);
  if (JSON.stringify(stateFrom(saved.state)) !== JSON.stringify(state)) await deps.writeState(state);
  logger.info(`publishBoards: ${fresh.size} racers read, ${sent} files up` +
    `${full ? ", full" : slow ? ", hourly" : ""}, ${((deps.clockMs() - startMs) / 1000).toFixed(1)} s`);
}
