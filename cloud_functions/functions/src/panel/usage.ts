import { Analytics, blank, byDay, every, is, isOneOf, lastDays, matches, propertyDay, ranked } from "./analytics";

const DAYS = 90;
const DAY_MS = 24 * 60 * 60 * 1000;
const RETENTION_WEEKS = 11;
const EVENTS = ["notification_receive", "notification_open", "webview_renderer_gone_fg", "app_remove",
  "foreign_stock_upload_failed"];

export async function users(ga: Analytics, now: number) {
  const dates = lastDays(now, DAYS, await ga.timeZone());
  const all = await ga.report({ dimensions: ["date"], metrics: ["activeUsers", "active28DayUsers", "newUsers"] });
  const split = await ga.report({
    dimensions: ["date", "platform"], metrics: ["activeUsers", "newUsers", "crashFreeUsersRate"],
  });
  const platform = (name: string) => {
    const own = split.filter((row) => row.d[1] === name);
    return {
      dau: byDay(dates, own, 0, all),
      new: byDay(dates, own, 1, all),
      crashFree: byDay(dates, own, 2, all).map((rate) => rate === null ? null : Math.round(rate * 10000) / 100),
    };
  };
  return {
    dates, dau: byDay(dates, all, 0), mau: byDay(dates, all, 1), new: byDay(dates, all, 2),
    android: platform("Android"), ios: platform("iOS"),
  };
}

export async function versions(ga: Analytics, now: number) {
  const dates = lastDays(now, DAYS, await ga.timeZone());
  const rows = await ga.report({ dimensions: ["date", "appVersion"], metrics: ["activeUsers"] });
  const sums = new Map<string, number>();
  for (const { d: [day], m: [users] } of rows) sums.set(day, (sums.get(day) ?? 0) + users);
  // Yesterday may not be processed yet
  const last = [...dates].reverse().find((day) => sums.has(day));
  const top = ranked(rows.filter((row) => row.d[0] === last).map((row) => [row.d[1], row.m[0]]), 6);
  return {
    dates,
    total: dates.map((day) => sums.get(day) ?? null),
    series: top.map(([name]) => [name, byDay(dates, rows.filter((row) => row.d[1] === name), 0, rows)]),
  };
}

export async function countries(ga: Analytics) {
  const rows = await ga.report({ dimensions: ["country"], metrics: ["activeUsers"], from: "28daysAgo" });
  return ranked(rows.map((row) => [row.d[0], row.m[0]]), 7);
}

// Monday first, weekly average sessions
export async function heat(ga: Analytics) {
  const rows = await ga.report({ dimensions: ["dayOfWeek", "hour"], metrics: ["sessions"], from: "28daysAgo" });
  const grid = Array.from({ length: 7 }, () => new Array<number>(24).fill(0));
  for (const row of rows) grid[(Number(row.d[0]) + 6) % 7][Number(row.d[1])] = Math.floor(row.m[0] / 4);
  return grid;
}

export async function events(ga: Analytics, now: number) {
  const dates = lastDays(now, DAYS, await ga.timeZone());
  const rows = await ga.report({
    dimensions: ["date", "eventName"], metrics: ["totalUsers"],
    filter: isOneOf("eventName", EVENTS),
  });
  return Object.fromEntries(EVENTS.map((name) =>
    [name, byDay(dates, rows.filter((row) => row.d[1] === name), 0, rows)]));
}

// Install weeks that already have day 7
export function cohortWeeks(now: number, count: number, zone: string) {
  const iso = (ms: number) => new Date(ms).toISOString().slice(0, 10);
  const day = propertyDay(now - 8 * DAY_MS, zone);
  const last = Date.UTC(Number(day.slice(0, 4)), Number(day.slice(4, 6)) - 1, Number(day.slice(6)));
  // Sunday of the last full week
  const sunday = last - new Date(last).getUTCDay() * DAY_MS;
  return Array.from({ length: count }, (_, index) => {
    const start = sunday - (count - 1 - index) * 7 * DAY_MS - 6 * DAY_MS;
    return { name: iso(start), startDate: iso(start), endDate: iso(start + 6 * DAY_MS) };
  });
}

export async function retention(ga: Analytics, now: number) {
  const weeks = cohortWeeks(now, RETENTION_WEEKS, await ga.timeZone());
  const rows = await ga.report({
    dimensions: ["cohort", "cohortNthDay"], metrics: ["cohortActiveUsers", "cohortTotalUsers"],
    cohorts: {
      cohorts: weeks.map(({ name, startDate, endDate }) =>
        ({ name, dimension: "firstSessionDate", dateRange: { startDate, endDate } })),
      cohortsRange: { granularity: "DAILY", endOffset: 7 },
    },
  });
  const share = (week: string, day: number) => {
    const row = rows.find((found) => found.d[0] === week && Number(found.d[1]) === day);
    return row && row.m[1] ? Math.round(row.m[0] / row.m[1] * 1000) / 10 : null;
  };
  return weeks.map(({ name }) => [name, share(name, 1), share(name, 7)])
    .filter(([, next, week]) => next !== null && week !== null);
}

export async function devices(ga: Analytics) {
  const os = await ga.report({ dimensions: ["operatingSystemWithVersion"], metrics: ["activeUsers"], from: "7daysAgo" });
  const models = await ga.report({
    dimensions: ["mobileDeviceModel", "mobileDeviceMarketingName"], metrics: ["activeUsers"], from: "7daysAgo",
  });
  return {
    // Major version only
    os: ranked(os.map((row) => [/^\S+ \d+/.exec(row.d[0])?.[0] ?? row.d[0], row.m[0]]), 11),
    models: ranked(models.map((row) => [blank(row.d[1]) ? row.d[0] : row.d[1], row.m[0]]), 10),
  };
}

// Users with each game step
export async function flight(ga: Analytics) {
  const feature = (pattern: string) => matches("customEvent:feature", pattern);
  // Old and current names, any vehicle
  const steps = [
    [feature("(flight|squawk)_(hangar|lobby)_visible")],
    [feature("(flight|squawk)_.*_tap"), { notExpression: feature(".*_(hangar|lobby)_tap") }],
    [feature("(flight|squawk)_board")],
    [feature(".*_start_first_solo")],
    [feature("(flight|squawk)_pass_.*")],
  ];
  const reports = await ga.batch(steps.map((filters) => ({
    metrics: ["totalUsers"], from: "28daysAgo",
    filter: every(is("eventName", "map_usage_daily"), ...filters),
  })));
  return reports.map((rows) => rows[0]?.m[0] ?? 0);
}
