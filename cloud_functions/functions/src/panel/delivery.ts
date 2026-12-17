import { controlFrom, functionsSweep, leaseFrom } from "../alerts/sweeper/control";
import { Store } from "./firestore";
import { Api } from "./google";
import { FUNCTION_METRIC, logEntries, Series, timeSeries } from "./server";

const HOUR_S = 3600;
// Functions own these when no sweeper
const STATUS_CHECKS = ["alerts-checkIOS", "alerts-checkAndroidLow", "alerts-checkAndroidHigh"];
const ALERTS: Record<string, string[]> = {
  travel: ["travel-sendTravelNotifications"],
  refills: ["refills-sendRefillNotifications"],
  retals: ["retals-evaluateRetals"],
  loot: ["loot-lootAlerts", "lootRangers-sendLootRangersNotification"],
  forums: ["forums-sendForumsSubscription"],
  restocks: ["stocks-restockNotify"],
};

// Kind, runs, failed runs
export type Delivery = [string, number, number];

function tally(series: Series[], names: string[]): [number, number] {
  let total = 0;
  let failed = 0;
  for (const { labels, points } of series) {
    if (!names.includes(labels.function_name)) continue;
    const runs = points.reduce((sum, [, value]) => sum + value, 0);
    total += runs;
    if (labels.status !== "ok") failed += runs;
  }
  return [total, failed];
}

export async function alertDelivery(api: Api, project: string, pda: Store, now: number): Promise<Delivery[]> {
  const executions = (hours: number) => {
    const length = hours * HOUR_S * 1000;
    return timeSeries(api, project, now, FUNCTION_METRIC, "ALIGN_SUM", "REDUCE_SUM",
      ["resource.label.function_name", "metric.label.status"], { length, step: length });
  };
  const hour = await executions(1);
  const day = await executions(24);

  const docs = await pda.find("sweeper");
  const saved = (id: string) => docs.find((doc) => doc.id === id)?.data;
  const control = controlFrom(saved("control"));
  let status: Delivery = ["status", ...tally(hour, STATUS_CHECKS)];
  if (control?.owner === "sweeper" && !functionsSweep({ control, lease: leaseFrom(saved("lease")) }, now).sweep) {
    // The VM logs one line per pass
    const from = Math.max(now - HOUR_S * 1000, control.owner_since);
    const passes = await logEntries(api, project,
      `resource.type="gce_instance" AND jsonPayload.message:"Sweeper pass (live)" AND ` +
      `timestamp>="${new Date(from).toISOString()}"`);
    const expected = Math.floor((now - from) / 1000 / control.interval_s);
    status = ["status", expected, Math.max(0, expected - passes.length)];
  }
  // Refills only run in the evening
  const others = Object.entries(ALERTS)
    .map(([kind, names]): Delivery => [kind, ...tally(kind === "refills" ? day : hour, names)]);
  return [status, ...others];
}
