import { isRecord } from "../sessions/badges";
import { topDocId } from "../sessions/races";

export const REASONS = ["impossible", "other"];
export const STATUS_OF: ReadonlyMap<unknown, Status> = new Map([["keep", "kept"], ["remove", "removed"], ["ban", "banned"]]);

export type Status = "open" | "kept" | "removed" | "banned";

export interface ReportedLap {
  race: string;
  format: number;
  playerId: number;
  at: number;
  net: number;
}

export interface Report extends ReportedLap {
  status: Status;
  reporters: Record<string, { reason: string; at: number }>;
  count: number;
  updatedAt: number;
}

export interface Marks {
  reported: Record<string, number>;
  removed: Record<string, number>;
  banned: number[];
}

export const reportId = (race: string, format: number, playerId: number) => `${topDocId(race, format)}_${playerId}`;

export const noMarks = (): Marks => ({ reported: {}, removed: {}, banned: [] });

export type Reviewed = ReportedLap & { status: unknown };

export function reportedLapOf(doc: unknown): Reviewed | undefined {
  if (!isRecord(doc) || typeof doc.race !== "string" || !Number.isSafeInteger(doc.format)) return undefined;
  if (!Number.isSafeInteger(doc.playerId) || !Number.isSafeInteger(doc.at)) return undefined;
  return doc as unknown as Reviewed;
}

export function withReport(old: unknown, lap: ReportedLap, reporter: number, reason: string, now: number):
  Report | undefined {
  if (isRecord(old) && old.status === "banned") return undefined;
  const same = isRecord(old) && old.at === lap.at && isRecord(old.reporters) ? old as unknown as Report : undefined;
  if (same !== undefined && (same.status !== "open" || same.reporters[reporter] !== undefined)) return undefined;
  const reporters = { ...same?.reporters, [reporter]: { reason, at: now } };
  return { ...lap, status: "open", reporters, count: Object.keys(reporters).length, updatedAt: now };
}

export function marksWith(old: Marks, docs: unknown[]): Marks {
  const marks: Marks = { reported: { ...old.reported }, removed: { ...old.removed }, banned: [...old.banned] };
  for (const doc of docs) {
    const lap = reportedLapOf(doc);
    if (lap === undefined) continue;
    const id = reportId(lap.race, lap.format, lap.playerId);
    if (lap.status !== "open" && marks.reported[id] === lap.at) delete marks.reported[id];
    if (lap.status === "open") marks.reported[id] = lap.at;
    else if (lap.status === "removed") marks.removed[id] = lap.at;
    else if (lap.status === "kept" && marks.removed[id] === lap.at) delete marks.removed[id];
    else if (lap.status === "banned" && !marks.banned.includes(lap.playerId)) marks.banned.push(lap.playerId);
  }
  return marks;
}

export function reportRejection(race: string, format: number, playerId: number, reporter: number,
  mine: unknown, theirs: unknown, top: unknown): string | undefined {
  if (reporter === playerId) return "own_entry";
  const lapOf = (badge: unknown) => (isRecord(badge) && isRecord(badge.races) ? badge.races[race] : undefined);
  const own = lapOf(mine);
  if (!isRecord(own) || own.format !== format) return "not_on_board";
  const record = lapOf(theirs);
  if (!isRecord(record) || record.format !== format || !Number.isSafeInteger(record.net)) return "no_entry";
  const entries = isRecord(top) ? top.entries : undefined;
  if (!Array.isArray(entries) || !entries.some((e) => e?.playerId === playerId && e?.net === record.net)) {
    return "no_replay";
  }
  return undefined;
}

export function reviewEffect(report: ReportedLap, record: unknown, status: Status) {
  const shown = isRecord(record) && record.format === report.format && record.at === report.at;
  const hallOfFame = isRecord(record) && Number(record.format) > report.format;
  return { effect: status === "banned" || shown || hallOfFame, dropLap: status === "removed" && shown };
}
