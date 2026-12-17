import { Api } from "./google";

const DAY_MS = 24 * 60 * 60 * 1000;
const DAYS = 28;
const FUNCTION_METRIC = "cloudfunctions.googleapis.com/function/execution_count";
const LATENCY_METRIC = "run.googleapis.com/request_latencies";

interface Series {
  labels: Record<string, string>;
  // Day and value
  points: [string, number][];
}

async function timeSeries(api: Api, project: string, end: number, metric: string, aligner: string,
  reducer: string, groupBy: string[] = []): Promise<Series[]> {
  const found: Series[] = [];
  let pageToken = "";
  do {
    const params = new URLSearchParams({
      "filter": `metric.type="${metric}"`,
      "interval.startTime": new Date(end - DAYS * DAY_MS).toISOString(),
      "interval.endTime": new Date(end).toISOString(),
      "aggregation.alignmentPeriod": `${DAY_MS / 1000}s`,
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
          new Date(Date.parse(point.interval.endTime) - DAY_MS).toISOString().slice(0, 10),
          Number(point.value.int64Value ?? point.value.doubleValue ?? 0),
        ]),
      });
    }
    pageToken = answer.nextPageToken ?? "";
  } while (pageToken);
  return found;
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
  const names = [...new Set(runs.map((series) => series.labels.function_name))];
  const functions = names.map((name) => {
    const own = runs.filter((series) => series.labels.function_name === name);
    return [name, daily(own), daily(own.filter((series) => series.labels.status !== "ok")),
      slow.get(name.toLowerCase()) ?? null];
  });
  return { days, reads: daily(reads), writes: daily(writes), functions };
}
