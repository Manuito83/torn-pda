import { isRecord, isWhole } from "../sessions/badges";
import { BASIC_GRANT, Grants } from "../sessions/grants";
import { firstKept } from "../sessions/points";
import { FactionName } from "./factions";

export const ACTIVE_DAYS = 3;
export const MIN_LISTED = 3;
export const HOUR_MILESTONES = [10, 50, 100, 250];

export interface Licence {
  at: number;
  mark?: number;
}

export interface PilotRow {
  id: number;
  name: string;
  faction: number;
  points: number;
  at: number;
  points30: number;
  active: boolean;
  licences: Record<string, Licence>;
  secrets: number;
  minutes: number;
  minutesAt: number;
  flagged: boolean;
}

export interface RaceLeader {
  id: number;
  name: string;
  faction: number;
  net: number;
}

export const whole = (value: unknown) => (isWhole(value) ? (value as number) : 0);

function licencesFrom(badge: Record<string, any>, base: PilotRow | undefined, grants: Grants | undefined) {
  const dates: Record<string, number> = {};
  if (isRecord(badge.basic)) dates[BASIC_GRANT] = whole(badge.basic.at);
  if (isRecord(badge.grants)) {
    for (const [id, grant] of Object.entries(badge.grants)) dates[id] = whole(isRecord(grant) ? grant.at : 0);
  }
  const licences: Record<string, Licence> = {};
  for (const [id, at] of Object.entries(dates)) {
    const scores = grants?.[id]?.tasks.map((task) => badge.tasks?.[task]?.score).filter(Number.isFinite);
    const mark = scores?.length ? Math.round(scores.reduce((a: number, b: number) => a + b, 0) / scores.length)
      : base?.licences[id]?.mark;
    licences[id] = mark === undefined ? { at } : { at, mark };
  }
  return licences;
}

export function rowFrom(badge: Record<string, any>, base: PilotRow | undefined, grants: Grants | undefined,
  now: number): PilotRow {
  const updatedAt = whole(badge.updatedAt);
  const first = firstKept(now);
  const points = whole(badge.points?.total);
  const minutes = whole(badge.free?.minutes);
  const days = isRecord(badge.points?.days) ? Object.entries(badge.points.days) : [];
  const flown = Array.isArray(badge.flownDays) ? badge.flownDays.filter((day) => Number.isSafeInteger(day) && day >= first) : [];
  return {
    id: badge.playerId,
    name: typeof badge.name === "string" ? badge.name : base?.name ?? "",
    faction: whole(badge.faction),
    points,
    at: base !== undefined && base.points === points ? base.at : updatedAt,
    points30: days.reduce((sum, [day, n]) => (Number(day) >= first ? sum + whole(n) : sum), 0),
    active: new Set(flown).size >= ACTIVE_DAYS,
    licences: licencesFrom(badge, base, grants),
    secrets: isRecord(badge.secrets) ? Object.keys(badge.secrets).length : 0,
    minutes,
    minutesAt: base !== undefined && base.minutes === minutes ? base.minutesAt : updatedAt,
    flagged: badge.flagged === true || !!badge.free?.flagged,
  };
}

export function publishedRows(pilots: unknown, hours: unknown): Map<number, PilotRow> {
  const rows = new Map<number, PilotRow>();
  if (!isRecord(pilots) || !Array.isArray(pilots.pilots)) return rows;
  for (const p of pilots.pilots) {
    if (!isRecord(p) || !Number.isSafeInteger(p.id) || !isRecord(p.licences)) continue;
    const licences = Object.fromEntries(Object.entries(p.licences)
      .map(([id, l]: [string, any]) => [id, l?.mark === undefined ? { at: whole(l?.at) } : { at: whole(l.at), mark: l.mark }]));
    rows.set(p.id as number, {
      id: p.id as number, name: String(p.name ?? ""), faction: whole(p.faction), points: whole(p.points), at: whole(p.at),
      points30: whole(p.points30), active: p.active === true, licences, secrets: whole(p.secrets),
      minutes: 0, minutesAt: 0, flagged: p.flagged === true,
    });
  }
  for (const h of isRecord(hours) && Array.isArray(hours.pilots) ? hours.pilots : []) {
    const row = rows.get(h?.id);
    if (row !== undefined) {
      Object.assign(row, { minutes: whole(h.minutes), minutesAt: whole(h.at), flagged: row.flagged || h.flagged === true });
    }
  }
  return rows;
}

export function mergedRows(base: Map<number, PilotRow>, fresh: Record<string, any>[], banned: Set<number>,
  grants: Grants | undefined, now: number, full: boolean): PilotRow[] {
  const rows = new Map(full ? [] : base);
  for (const badge of fresh) rows.set(badge.playerId, rowFrom(badge, base.get(badge.playerId), grants, now));
  return [...rows.values()].filter((row) => !banned.has(row.id));
}

function ranked(rows: PilotRow[], value: (row: PilotRow) => number, at: (row: PilotRow) => number) {
  return [...rows].sort((a, b) => value(b) - value(a) || at(a) - at(b) || a.id - b.id);
}

const tagOf = (names: Record<string, FactionName>, faction: number) => names[faction]?.tag ?? "";

function countLicences(rows: PilotRow[]) {
  const counts: Record<string, number> = {};
  for (const row of rows) for (const id of Object.keys(row.licences)) counts[id] = (counts[id] ?? 0) + 1;
  return counts;
}

export function pilotsDoc(rows: PilotRow[], names: Record<string, FactionName>, now: number) {
  const order = new Map<string, number>();
  for (const id of Object.keys(countLicences(rows))) {
    rows.filter((row) => row.licences[id] !== undefined)
      .sort((a, b) => a.licences[id].at - b.licences[id].at || a.id - b.id)
      .forEach((row, i) => order.set(`${id}/${row.id}`, i + 1));
  }
  const rank30 = new Map(ranked(rows, (r) => r.points30, (r) => r.at).map((r, i) => [r.id, i + 1]));
  const pilots = ranked(rows, (r) => r.points, (r) => r.at).map((r, i) => ({
    id: r.id, name: r.name, faction: r.faction, tag: tagOf(names, r.faction), points: r.points, at: r.at,
    points30: r.points30, rank: i + 1, rank30: rank30.get(r.id),
    licences: Object.fromEntries(Object.entries(r.licences).map(([id, l]) => [id, { ...l, n: order.get(`${id}/${r.id}`) }])),
    secrets: r.secrets, active: r.active, ...(r.flagged ? { flagged: true } : {}),
  }));
  return { generated_at: now, pilots };
}

export function hoursDoc(rows: PilotRow[], names: Record<string, FactionName>, now: number) {
  const pilots = ranked(rows.filter((r) => r.minutes > 0), (r) => r.minutes, (r) => r.minutesAt).map((r, i) => ({
    id: r.id, name: r.name, faction: r.faction, tag: tagOf(names, r.faction), minutes: r.minutes, at: r.minutesAt,
    rank: i + 1, ...(r.flagged ? { flagged: true } : {}),
  }));
  return { generated_at: now, milestones: HOUR_MILESTONES, pilots };
}

export function factionsDoc(rows: PilotRow[], names: Record<string, FactionName>,
  leaders: Record<string, RaceLeader[]>, now: number) {
  const members = new Map<number, PilotRow[]>();
  for (const row of rows) if (row.faction > 0) members.set(row.faction, [...(members.get(row.faction) ?? []), row]);
  const factions = [...members].map(([id, list]) => {
    const active = list.filter((r) => r.active).length;
    const points = list.reduce((sum, r) => sum + r.points, 0);
    const points30 = list.reduce((sum, r) => sum + r.points30, 0);
    const top = ranked(list, (r) => r.points, (r) => r.at)[0];
    const races: Record<string, { id: number; name: string; net: number }> = {};
    for (const [race, entries] of Object.entries(leaders)) {
      const lap = entries.find((e) => e.faction === id);
      if (lap) races[race] = { id: lap.id, name: lap.name, net: lap.net };
    }
    return {
      id, name: names[id]?.name ?? "", tag: tagOf(names, id), pilots: list.length, active,
      licences: countLicences(list), points, points30,
      average: Math.round(points / list.length), average30: active ? Math.round(points30 / active) : 0,
      best: { id: top.id, name: top.name, points: top.points }, races, listed: list.length >= MIN_LISTED,
    };
  });
  return { generated_at: now, factions: factions.sort((a, b) => b.points - a.points || a.id - b.id) };
}

export function statsDoc(rows: PilotRow[], races: Record<string, { era: number; eras: number[]; total: number }>,
  now: number) {
  return {
    generated_at: now, pilots: rows.length, active: rows.filter((r) => r.active).length, licences: countLicences(rows),
    hours: Math.floor(rows.reduce((sum, r) => sum + r.minutes, 0) / 60), races,
  };
}
