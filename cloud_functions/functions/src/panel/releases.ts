import { Analytics, every, is, isOneOf, offsetMs, propertyDay } from "./analytics";

const RELEASE_USERS = 150;
const RELEASES = 4;
const HOURS = 48;
const HOUR_MS = 60 * 60 * 1000;
// Crash export lags, Analytics stands in
export const YOUNG_MS = 96 * HOUR_MS;
const EVENTS = ["app_remove", "webview_renderer_gone", "webview_blank_detected", "chat_stuck"];
export const PLATFORMS = ["ios", "android"] as const;
export type Platform = (typeof PLATFORMS)[number];
const PLATFORM_NAMES: Record<Platform, string> = { ios: "iOS", android: "Android" };

export interface DayUsers {
  day: string;
  version: string;
  users: number;
}

export interface Release {
  version: string;
  day: string;
}

export interface Start {
  version: string;
  platform: Platform;
  // Epoch milliseconds
  start: number;
  hourly: Map<string, number>;
}

// Newest public versions with a seen start
export function pickReleases(rows: DayUsers[], firstDay: string, keep = RELEASES): Release[] {
  const first = new Map<string, string>();
  for (const { day, version, users } of rows) {
    if (users < RELEASE_USERS || !/^\d+\.\d+\.\d+$/.test(version)) continue;
    const known = first.get(version);
    if (known === undefined || day < known) first.set(version, day);
  }
  return [...first].filter(([, day]) => day > firstDay)
    .sort((a, b) => b[1].localeCompare(a[1]) || b[0].localeCompare(a[0], undefined, { numeric: true }))
    .slice(0, keep)
    .map(([version, day]) => ({ version, day }));
}

export function firstHour(hourly: Map<string, number>): string | undefined {
  return [...hourly].filter(([, users]) => users >= RELEASE_USERS).map(([hour]) => hour).sort()[0];
}

// yyyymmddhh in property time
export function hourStart(hour: string, zone: string): number {
  const local = Date.UTC(Number(hour.slice(0, 4)), Number(hour.slice(4, 6)) - 1, Number(hour.slice(6, 8)),
    Number(hour.slice(8)));
  // Twice, for clock change days
  return local - offsetMs(local - offsetMs(local, zone), zone);
}

export function hourKeys(start: number, count: number, zone: string): string[] {
  return Array.from({ length: count }, (_, index) => {
    const at = start + index * HOUR_MS;
    return new Date(at + offsetMs(at, zone)).toISOString().slice(0, 13).replace(/[-T]/g, "");
  });
}

const iso = (day: string) => `${day.slice(0, 4)}-${day.slice(4, 6)}-${day.slice(6, 8)}`;

function daysFor(start: number, now: number, zone: string) {
  const end = Math.min(start + 4 * 24 * HOUR_MS, now);
  return { from: iso(propertyDay(start, zone)), to: iso(propertyDay(end, zone)) };
}

const only = (version: string, platform: Platform) =>
  every(is("appVersion", version), is("platform", PLATFORM_NAMES[platform]));

// First hour with enough users, per platform
export async function releaseStarts(ga: Analytics, now: number): Promise<Start[]> {
  const zone = await ga.timeZone();
  // Long enough to hold four releases
  const rows = await ga.report(
    { dimensions: ["date", "appVersion", "platform"], metrics: ["activeUsers"], from: "180daysAgo" });
  const daily = rows.map(({ d: [day, version], m: [users] }) => ({ day, version, users }));
  const firstDay = daily.reduce((oldest, row) => (row.day < oldest ? row.day : oldest), propertyDay(now, zone));
  const starts: Start[] = [];
  for (const { version, day } of pickReleases(daily, firstDay)) {
    for (const platform of PLATFORMS) {
      const found = await ga.report({
        dimensions: ["dateHour"], metrics: ["activeUsers"], filter: only(version, platform),
        ...daysFor(hourStart(`${day}00`, zone), now, zone),
      });
      const hourly = new Map(found.map((row) => [row.d[0], row.m[0]] as [string, number]));
      const hour = firstHour(hourly);
      if (hour) starts.push({ version, platform, start: hourStart(hour, zone), hourly });
    }
  }
  return starts;
}

// Totals within the first hours
export interface Early {
  hours: number;
  users: number;
  events: Record<string, number | null>;
  crashed: number | null;
}

export interface LiveRelease {
  start: number;
  // Users per hour since start
  u: number[];
  u24: number;
  u48: number;
  // Null when the version never sent it
  events: Record<string, number | null>;
  // Users with a crash, accumulated
  crashes: number[] | null;
  // Set while the newest is young
  early: Early | null;
}

// Hours of a start with data
function seenKeys({ start, hourly }: Start, zone: string): string[] {
  const last = [...hourly.keys()].sort().pop() as string;
  return hourKeys(start, HOURS, zone).filter((key) => key <= last);
}

async function liveStats(ga: Analytics, found: Start, now: number, zone: string, age?: number): Promise<LiveRelease> {
  const { version, platform, start, hourly } = found;
  const keys = hourKeys(start, HOURS, zone);
  const seen = seenKeys(found, zone);
  const range = daysFor(start, now, zone);
  const within = (hours: string[], ...more: object[]) =>
    every(only(version, platform), isOneOf("dateHour", hours), ...more);
  const total = async (hours: string[], metric = "activeUsers") =>
    (await ga.report({ metrics: [metric], filter: within(hours), ...range }))[0]?.m[0] ?? 0;
  const eventUsers = async (hours: string[]) => {
    const rows = await ga.report({
      dimensions: ["eventName"], metrics: ["activeUsers"],
      filter: within(hours, isOneOf("eventName", EVENTS)), ...range,
    });
    return Object.fromEntries(EVENTS.map((name) => [name, rows.find((row) => row.d[0] === name)?.m[0] ?? null]));
  };
  let early: Early | null = null;
  if (age) {
    const hours = keys.slice(0, age);
    early = {
      hours: age,
      users: await total(hours),
      events: await eventUsers(hours),
      crashed: platform === "ios" ? await total(hours, "crashAffectedUsers") : null,
    };
  }
  let crashes: number[] | null = null;
  if (platform === "ios" && now - start < YOUNG_MS) {
    const reports = await ga.batch(seen.map((_, hour) =>
      ({ metrics: ["crashAffectedUsers"], filter: within(seen.slice(0, hour + 1)), ...range })));
    crashes = reports.map((rows) => rows[0]?.m[0] ?? 0);
  }
  return {
    start,
    u: seen.map((key) => hourly.get(key) ?? 0),
    u24: await total(keys.slice(0, 24)),
    u48: await total(keys),
    events: await eventUsers(seen),
    crashes,
    early,
  };
}

export async function liveReleases(ga: Analytics, now: number) {
  const zone = await ga.timeZone();
  const starts = await releaseStarts(ga, now);
  // All compared at the newest's age
  const ages: Partial<Record<Platform, number>> = {};
  for (const platform of PLATFORMS) {
    const newest = starts.find((found) => found.platform === platform);
    if (newest && now - newest.start < YOUNG_MS) ages[platform] = seenKeys(newest, zone).length;
  }
  const versions: Record<string, Partial<Record<Platform, LiveRelease>>> = {};
  for (const start of starts) {
    versions[start.version] = versions[start.version] ?? {};
    versions[start.version][start.platform] = await liveStats(ga, start, now, zone, ages[start.platform]);
  }
  // Newest first
  return Object.entries(versions).map(([version, platforms]) => ({ version, ...platforms }));
}
