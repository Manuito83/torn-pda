import { inTime } from "../shared/helpers";
import { Api } from "./google";

const DAY_MS = 24 * 60 * 60 * 1000;
const DAYS = 28;
export const FUNCTION_METRIC = "cloudfunctions.googleapis.com/function/execution_count";
const LATENCY_METRIC = "run.googleapis.com/request_latencies";
// The log scan takes about 30 s
const LOG_WAIT_MS = 45000;
const LOG_PAGES = 50;
export const CAUSE_CHARS = 200;

export interface Series {
  labels: Record<string, string>;
  // Day and value
  points: [string, number][];
}

export async function timeSeries(api: Api, project: string, end: number, metric: string, aligner: string,
  reducer: string, groupBy: string[] = [], span = { length: DAYS * DAY_MS, step: DAY_MS }): Promise<Series[]> {
  const found: Series[] = [];
  let pageToken = "";
  do {
    const params = new URLSearchParams({
      "filter": `metric.type="${metric}"`,
      "interval.startTime": new Date(end - span.length).toISOString(),
      "interval.endTime": new Date(end).toISOString(),
      "aggregation.alignmentPeriod": `${span.step / 1000}s`,
      "aggregation.perSeriesAligner": aligner,
      "aggregation.crossSeriesReducer": reducer,
      "pageSize": "5000",
      ...(pageToken ? { pageToken } : {}),
    });
    for (const label of groupBy) params.append("aggregation.groupByFields", label);
    const answer = await api(`https://monitoring.googleapis.com/v3/projects/${project}/timeSeries?${params}`);
    for (const series of answer.timeSeries ?? []) {
      found.push({
        labels: { ...series.resource?.labels, ...series.metric?.labels },
        // A point is dated by its end
        points: series.points.map((point: any): [string, number] => [
          new Date(Date.parse(point.interval.endTime) - span.step).toISOString().slice(0, 10),
          Number(point.value.int64Value ?? point.value.doubleValue ?? 0),
        ]),
      });
    }
    pageToken = answer.nextPageToken ?? "";
  } while (pageToken);
  return found;
}

export async function logEntries(api: Api, project: string, filter: string): Promise<any[]> {
  const found: any[] = [];
  let pageToken = "";
  let pages = 0;
  do {
    const answer = await api("https://logging.googleapis.com/v2/entries:list", {
      resourceNames: [`projects/${project}`], filter, pageSize: 1000, ...(pageToken ? { pageToken } : {}),
    });
    found.push(...(answer.entries ?? []));
    pageToken = answer.nextPageToken ?? "";
  } while (pageToken && ++pages < LOG_PAGES);
  // A partial count would mislead
  if (pageToken) throw new Error("Too many log pages");
  return found;
}

// Out of memory only shows in logs
async function memoryKills(api: Api, project: string, since: number, until: number) {
  const entries = await logEntries(api, project,
    `logName="projects/${project}/logs/run.googleapis.com%2Fvarlog%2Fsystem" AND ` +
    `resource.type="cloud_run_revision" AND textPayload:"Memory limit of" AND ` +
    `timestamp>="${new Date(since).toISOString()}" AND timestamp<"${new Date(until).toISOString()}"`);
  const kills = new Map<string, number>();
  for (const entry of entries) {
    const service = entry.resource?.labels?.service_name;
    kills.set(service, (kills.get(service) ?? 0) + 1);
  }
  return kills;
}

// Complete UTC days of functions and database
export async function serverLoad(api: Api, project: string, now: number) {
  const end = Math.floor(now / DAY_MS) * DAY_MS;
  const days = Array.from({ length: DAYS }, (_, index) =>
    new Date(end - (DAYS - index) * DAY_MS).toISOString().slice(0, 10));
  const daily = (series: Series[]) => {
    const totals = days.map(() => 0);
    for (const { points } of series) {
      for (const [day, value] of points) {
        const index = days.indexOf(day);
        if (index >= 0) totals[index] += value;
      }
    }
    return totals;
  };
  const reads = await timeSeries(api, project, end, "firestore.googleapis.com/document/read_count",
    "ALIGN_SUM", "REDUCE_SUM");
  const writes = await timeSeries(api, project, end, "firestore.googleapis.com/document/write_count",
    "ALIGN_SUM", "REDUCE_SUM");
  const runs = await timeSeries(api, project, end, FUNCTION_METRIC, "ALIGN_SUM", "REDUCE_SUM",
    ["resource.label.function_name", "metric.label.status"]);
  const latency = await timeSeries(api, project, end, LATENCY_METRIC, "ALIGN_DELTA", "REDUCE_PERCENTILE_95",
    ["resource.label.service_name"]);

  // Median day, service names are lowercase
  const slow = new Map(latency.filter((series) => series.points.length).map((series) => {
    const values = series.points.map(([, value]) => value).sort((a, b) => a - b);
    return [series.labels.service_name, Math.round(values[Math.floor(values.length / 2)])] as [string, number];
  }));
  let kills: Map<string, number> | null = null;
  let memoryError: string | undefined;
  try {
    kills = await inTime(memoryKills(api, project, end - DAYS * DAY_MS, end), LOG_WAIT_MS,
      `No answer in ${LOG_WAIT_MS} ms`);
  } catch (error) {
    memoryError = String(error).slice(0, CAUSE_CHARS);
  }
  const names = [...new Set(runs.map((series) => series.labels.function_name))];
  const functions = names.map((name) => {
    const own = runs.filter((series) => series.labels.function_name === name);
    const cut = daily(own.filter((series) => series.labels.status === "timeout"));
    // Name, runs, failures, time, timeouts, memory kills
    return [name, daily(own), daily(own.filter((series) => series.labels.status !== "ok")),
      slow.get(name.toLowerCase()) ?? null, cut.reduce((total, value) => total + value, 0),
      kills ? kills.get(name.toLowerCase()) ?? 0 : null];
  });
  return { days, reads: daily(reads), writes: daily(writes), functions, ...(memoryError ? { memoryError } : {}) };
}
