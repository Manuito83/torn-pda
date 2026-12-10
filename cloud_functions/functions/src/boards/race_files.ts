import { isRecord } from "../sessions/badges";
import { Board, medalOf } from "../sessions/races";
import { FactionName } from "./factions";
import { Marks, reportId } from "./reports";
import { whole } from "./racer_files";

export const MAX_ENTRIES = 1000;

export interface Entry {
  id: number;
  name: string;
  faction: number;
  tag: string;
  net: number;
  at: number;
  medal?: number;
  assisted?: true;
  replay?: true;
  reported?: true;
}

export interface RaceFile {
  generated_at: number;
  race: string;
  era: number;
  total: number;
  entries: Entry[];
}

export interface RaceInput {
  race: string;
  era: number;
  board?: Board;
  marks: Marks;
  names: Record<string, FactionName>;
  replays?: Map<number, number>;
  full: boolean;
  now: number;
}

export function withEras(eras: Record<string, number[]>, badges: Iterable<Record<string, any>>): boolean {
  let changed = false;
  for (const badge of badges) {
    for (const [race, lap] of Object.entries(isRecord(badge.races) ? badge.races : {})) {
      const format = isRecord(lap) ? lap.format : undefined;
      if (!Number.isSafeInteger(format) || (format as number) <= 0 || eras[race]?.includes(format as number)) continue;
      eras[race] = [...(eras[race] ?? []), format as number].sort((a, b) => a - b);
      changed = true;
    }
  }
  return changed;
}

export const lapOn = (badge: Record<string, any>, race: string, era: number) => {
  const lap = badge.races?.[race];
  return isRecord(lap) && lap.format === era && Number.isSafeInteger(lap.net) ? lap : undefined;
};

function baseOf(base: unknown, era: number): RaceFile | undefined {
  if (!isRecord(base) || base.era !== era || !Array.isArray(base.entries)) return undefined;
  return base as unknown as RaceFile;
}

export function raceFile(base: unknown, fresh: Record<string, any>[], input: RaceInput): RaceFile {
  const { race, era, board, marks, names, replays, full, now } = input;
  const published = full ? undefined : baseOf(base, era);
  const entries = new Map<number, Entry>((published?.entries ?? []).map((e) => [e.id, e]));
  for (const badge of fresh) {
    entries.delete(badge.playerId);
    const lap = lapOn(badge, race, era);
    if (lap === undefined) continue;
    entries.set(badge.playerId, {
      id: badge.playerId, name: typeof badge.name === "string" ? badge.name : "", faction: whole(badge.faction), tag: "",
      net: lap.net as number, at: whole(lap.at), medal: board ? medalOf(board, lap.net as number) : undefined,
      assisted: lap.assisted === true ? true : undefined,
    });
  }
  const banned = new Set(marks.banned);
  const list = [...entries.values()]
    .filter((e) => !banned.has(e.id) && marks.removed[reportId(race, era, e.id)] !== e.at)
    .map((e) => ({
      ...e, tag: names[e.faction]?.tag ?? "",
      replay: (replays ? replays.get(e.id) === e.net : e.replay === true) || undefined,
      reported: marks.reported[reportId(race, era, e.id)] === e.at || undefined,
    }))
    .sort((a, b) => a.net - b.net || a.at - b.at || a.id - b.id);
  const capped = published !== undefined && published.entries.length < published.total;
  const total = capped ? Math.max(published.total, list.length) : list.length;
  return { generated_at: now, race, era, total, entries: list.slice(0, MAX_ENTRIES) };
}
