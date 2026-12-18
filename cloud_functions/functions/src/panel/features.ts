import { Analytics, blank, byDay, every, is, lastDays, ranked, Row } from "./analytics";

const DAYS = 90;
// Share of today's base needed to compare
const MIN_PAST_BASE = 0.1;
// Internal ones and identifiers
const PRIVATE_PROPERTY = /^firebase_|_id$/;

const ADOPTION: [string, string, string][] = [
  ["screens", "screen_view", "unifiedScreenName"],
  ["settings", "app_setting_daily", "customEvent:setting"],
  ["chat", "chat_usage_daily", "customEvent:feature"],
];

const GROUPS: [string, string | null, string, number][] = [
  ["screens", "screen_view", "unifiedScreenName", 60],
  ["settings", "app_setting_daily", "customEvent:setting", 60],
  ["chat", "chat_usage_daily", "customEvent:feature", 60],
  ["map", "map_usage_daily", "customEvent:feature", 60],
  ["events", null, "eventName", 70],
];

// Daily users per key and platform
export async function explore(ga: Analytics, now: number) {
  const dates = lastDays(now, DAYS, await ga.timeZone());
  const recent = new Set(dates.slice(-28));
  const groups: Record<string, Record<string, { a: (number | null)[]; i: (number | null)[] }>> = {};
  for (const [group, event, dimension, keep] of GROUPS) {
    const rows = await ga.report({
      dimensions: ["date", "platform", dimension], metrics: ["activeUsers"],
      ...(event ? { filter: is("eventName", event) } : {}),
    });
    const top = ranked(rows.map((row) => [row.d[2], recent.has(row.d[0]) ? row.m[0] : 0]), keep);
    const byKey = new Map(top.map(([key]) => [key, [] as Row[]]));
    for (const row of rows) byKey.get(row.d[2])?.push(row);
    groups[group] = Object.fromEntries([...byKey].map(([key, own]) => {
      const ios = own.filter((row) => row.d[1] === "iOS");
      const android = own.filter((row) => row.d[1] !== "iOS");
      return [key, { a: byDay(dates, android, 0, rows, own), i: byDay(dates, ios, 0, rows, own) }];
    }));
  }
  return groups;
}

// Weekly share of the main version
export async function adoption(ga: Analytics) {
  const used = await ga.report({ dimensions: ["appVersion"], metrics: ["activeUsers"], from: "7daysAgo", top: 5 });
  const version = used.map((row) => row.d[0]).find((name) => !blank(name));
  if (!version) throw new Error("No app version in Analytics");
  const ranges: [string, string][] = [["7daysAgo", "yesterday"], ["28daysAgo", "22daysAgo"]];
  const filter = is("appVersion", version);
  const base = [0, 0];
  for (const row of await ga.report({ metrics: ["activeUsers"], ranges, filter })) {
    base[row.d[0] === "date_range_1" ? 1 : 0] = row.m[0];
  }
  const comparable = base[1] > base[0] * MIN_PAST_BASE;
  const share = (count: number, week: number) => Math.round(count / base[week] * 10000) / 100;

  const result: Record<string, unknown> = { version };
  for (const [name, event, dimension] of ADOPTION) {
    const rows = await ga.report({
      dimensions: [dimension], metrics: ["activeUsers"], ranges, filter: every(filter, is("eventName", event)),
    });
    const counts: Record<string, number[]> = {};
    for (const { d: [key, range], m: [count] } of rows) {
      if (blank(key)) continue;
      counts[key] = counts[key] ?? [0, 0];
      counts[key][range === "date_range_1" ? 1 : 0] = count;
    }
    result[name] = Object.entries(counts).filter(([, [current]]) => current > 0)
      .map(([key, [current, past]]) => [key, share(current, 0), comparable ? share(past, 1) : null]);
  }
  return result;
}

// What users have set, new properties included
export async function profile(ga: Analytics) {
  const names = (await ga.userProperties()).filter((name) => !PRIVATE_PROPERTY.test(name));
  const reports = await ga.batch(names.map((name) => ({
    dimensions: [`customUser:${name}`], metrics: ["activeUsers"], from: "7daysAgo",
  })));
  return Object.fromEntries(names.map((name, index) =>
    [name, ranked(reports[index].map((row) => [row.d[0], row.m[0]]), 10)]));
}

export async function errors(ga: Analytics) {
  const [api, kind] = await ga.batch(["customEvent:api", "customEvent:kind"].map((dimension) => ({
    dimensions: [dimension], metrics: ["totalUsers"], from: "7daysAgo", filter: is("eventName", "api_error_daily"),
  })));
  const top = (rows: typeof api) =>
    ranked(rows.filter((row) => row.d[0] !== "other").map((row) => [row.d[0], row.m[0]]), 6);
  return { api: top(api), kind: top(kind) };
}
