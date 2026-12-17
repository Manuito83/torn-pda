import { Api } from "./google";

const DATA_API = "https://analyticsdata.googleapis.com/v1beta/properties";
const DAY_MS = 24 * 60 * 60 * 1000;

export interface Row {
  d: string[];
  m: number[];
}

export interface Query {
  dimensions?: string[];
  metrics: string[];
  from?: string;
  to?: string;
  ranges?: [string, string][];
  filter?: object;
  top?: number;
  cohorts?: object;
}

export interface Analytics {
  report(query: Query): Promise<Row[]>;
  batch(queries: Query[]): Promise<Row[][]>;
  userProperties(): Promise<string[]>;
  timeZone(): Promise<string>;
}

export function body(query: Query): object {
  const ranges = query.ranges ?? [[query.from ?? "90daysAgo", query.to ?? "yesterday"]];
  return {
    dimensions: (query.dimensions ?? []).map((name) => ({ name })),
    metrics: query.metrics.map((name) => ({ name })),
    ...(query.cohorts ? { cohortSpec: query.cohorts } : { dateRanges: ranges.map(([startDate, endDate]) => ({ startDate, endDate })) }),
    ...(query.filter ? { dimensionFilter: query.filter } : {}),
    ...(query.top ? { orderBys: [{ metric: { metricName: query.metrics[0] }, desc: true }] } : {}),
    limit: query.top ?? 100000,
  };
}

function rows(report: any): Row[] {
  return (report.rows ?? []).map((row: any) => ({
    d: (row.dimensionValues ?? []).map((value: any) => value.value),
    m: row.metricValues.map((value: any) => Number(value.value)),
  }));
}

export function analyticsClient(api: Api, property: string): Analytics {
  let zone: Promise<string> | undefined;
  // Every report names the property zone
  const readZone = async () => (await api(`${DATA_API}/${property}:runReport`,
    body({ metrics: ["activeUsers"], from: "yesterday" }))).metadata.timeZone as string;
  return {
    timeZone: () => zone = zone ?? readZone().catch((error) => {
      zone = undefined;
      throw error;
    }),
    report: async (query) => rows(await api(`${DATA_API}/${property}:runReport`, body(query))),
    // The API takes five at most
    batch: async (queries) => {
      const all: Row[][] = [];
      for (let start = 0; start < queries.length; start += 5) {
        const requests = queries.slice(start, start + 5).map(body);
        const answer = await api(`${DATA_API}/${property}:batchRunReports`, { requests });
        all.push(...answer.reports.map(rows));
      }
      return all;
    },
    userProperties: async () => (await api(`${DATA_API}/${property}/metadata`)).dimensions
      .map((dimension: { apiName: string }) => dimension.apiName)
      .filter((name: string) => name.startsWith("customUser:"))
      .map((name: string) => name.slice("customUser:".length)),
  };
}

export const is = (fieldName: string, value: string) => ({ filter: { fieldName, stringFilter: { value } } });
export const isOneOf = (fieldName: string, values: string[]) => ({ filter: { fieldName, inListFilter: { values } } });
export const matches = (fieldName: string, value: string) =>
  ({ filter: { fieldName, stringFilter: { matchType: "FULL_REGEXP", value } } });
export const every = (...expressions: object[]) => ({ andGroup: { expressions } });

export const blank = (value: string) => value === "" || value === "(not set)" || value === "(other)";

// Like GMT+02:00
export function zoneName(ms: number, zone: string): string {
  const format = new Intl.DateTimeFormat("en-US", { timeZone: zone, timeZoneName: "longOffset" });
  return format.formatToParts(ms).find((part) => part.type === "timeZoneName")?.value as string;
}

export function offsetMs(ms: number, zone: string): number {
  // Plain GMT means zero
  const [, sign, hours, minutes] = /([+-])(\d\d):(\d\d)/.exec(zoneName(ms, zone)) ?? ["", "+", "0", "0"];
  return (sign === "-" ? -1 : 1) * (Number(hours) * 60 + Number(minutes)) * 60000;
}

// Day in property time, yyyymmdd
export const propertyDay = (ms: number, zone: string) =>
  new Date(ms + offsetMs(ms, zone)).toISOString().slice(0, 10).replace(/-/g, "");

// Complete days, oldest first
export function lastDays(now: number, count: number, zone: string): string[] {
  return Array.from({ length: count }, (_, index) => propertyDay(now - (count - index) * DAY_MS, zone));
}

// Null without a report or series
export function byDay(days: string[], source: Row[], metric = 0, report = source, series = source): (number | null)[] {
  const reported = new Set(report.map((row) => row.d[0]));
  const first = series.reduce((oldest, row) => (row.d[0] < oldest ? row.d[0] : oldest), "99999999");
  const found = new Map(source.map((row) => [row.d[0], row.m[metric]]));
  return days.map((day) => (reported.has(day) && day >= first ? found.get(day) ?? 0 : null));
}

// Sums by name, largest first
export function ranked(entries: [string, number][], keep: number): [string, number][] {
  const sums = new Map<string, number>();
  for (const [name, value] of entries) {
    if (!blank(name)) sums.set(name, (sums.get(name) ?? 0) + value);
  }
  return [...sums].sort((a, b) => b[1] - a[1]).slice(0, keep);
}
