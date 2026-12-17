import { Api } from "./google";
import { Platform, Start } from "./releases";

const MAX_BYTES = 10e9;
const HOUR_MS = 60 * 60 * 1000;
const HOURS = 48;
const ISSUES = 5;

const table = (project: string, platform: Platform) =>
  `\`${project}.firebase_crashlytics.com_manuito_tornpda_${platform.toUpperCase()}\``;

const stamp = (ms: number) => `TIMESTAMP '${new Date(ms).toISOString().slice(0, 19).replace("T", " ")}'`;

// Each version within its own 48 hours
function events(project: string, platform: Platform, starts: Start[]): string {
  const own = starts.filter((found) => found.platform === platform);
  const windows = own.map(({ version, start }) => `(application.display_version = '${version}' AND ` +
    `event_timestamp >= ${stamp(start)} AND event_timestamp < ${stamp(start + HOURS * HOUR_MS)})`);
  const times = own.map(({ version, start }) => `WHEN '${version}' THEN ${stamp(start)}`);
  return `SELECT '${platform}' p, application.display_version v, error_type t, installation_uuid u, ` +
    "issue_id i, issue_title title, issue_subtitle subtitle, " +
    `TIMESTAMP_DIFF(event_timestamp, CASE application.display_version ${times.join(" ")} END, HOUR) h ` +
    `FROM ${table(project, platform)} WHERE event_timestamp >= ${stamp(Math.min(...own.map((s) => s.start)))} ` +
    `AND error_type IN ('FATAL', 'ANR') AND (${windows.join(" OR ")})`;
}

async function query(api: Api, project: string, sql: string): Promise<(string | null)[][]> {
  const answer = await api(`https://bigquery.googleapis.com/bigquery/v2/projects/${project}/queries`,
    { query: sql, useLegacySql: false, timeoutMs: 50000, maximumBytesBilled: String(MAX_BYTES) });
  if (!answer.jobComplete) throw new Error("BigQuery job not finished");
  return (answer.rows ?? []).map((row: any) => row.f.map((cell: any) => cell.v));
}

// Running total of first crashes per hour
export function accumulate(rows: (string | null)[][]) {
  const curves: Record<string, Partial<Record<Platform, Record<string, number[]>>>> = {};
  for (const [platform, version, type, hour, count] of rows) {
    const byPlatform = curves[version as string] = curves[version as string] ?? {};
    const byType = byPlatform[platform as Platform] = byPlatform[platform as Platform] ?? {};
    const curve = byType[type as string] = byType[type as string] ?? new Array<number>(HOURS).fill(0);
    for (let index = Number(hour); index < HOURS; index++) curve[index] += Number(count);
  }
  return curves;
}

export async function crashes(api: Api, project: string, starts: Start[]) {
  if (!starts.length) throw new Error("No releases to query");
  const platforms = [...new Set(starts.map((start) => start.platform))];
  const source = `WITH e AS (${platforms.map((p) => events(project, p, starts)).join(" UNION ALL ")})`;

  const firsts = await query(api, project, `${source} SELECT p, v, t, h, COUNT(*) FROM ` +
    "(SELECT p, v, t, u, MIN(h) h FROM e GROUP BY p, v, t, u) GROUP BY p, v, t, h");

  // Top iOS faults, users per version
  const faults = await query(api, project, `${source}, f AS (SELECT i, ANY_VALUE(title) title, ` +
    "ANY_VALUE(subtitle) subtitle, v, COUNT(DISTINCT u) n FROM e WHERE p = 'ios' AND t = 'FATAL' GROUP BY i, v), " +
    `top AS (SELECT i, SUM(n) total FROM f GROUP BY i ORDER BY total DESC LIMIT ${ISSUES}) ` +
    "SELECT f.i, f.title, f.subtitle, f.v, f.n FROM f JOIN top USING (i) ORDER BY top.total DESC");

  const issues = new Map<string, { title: string; users: Record<string, number> }>();
  for (const [id, title, subtitle, version, count] of faults) {
    const issue = issues.get(id as string) ??
      { title: [title, subtitle].filter(Boolean).join(" - ").slice(0, 120), users: {} };
    issue.users[version as string] = Number(count);
    issues.set(id as string, issue);
  }
  return { curves: accumulate(firsts), issues: [...issues.values()] };
}
