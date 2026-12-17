import { test } from "node:test";
import * as assert from "node:assert/strict";
import { Analytics, Row } from "../../src/panel/analytics";
import { collect } from "../../src/panel/blocks";
import { accumulate } from "../../src/panel/crashes";
import { alertDelivery } from "../../src/panel/delivery";
import { Store } from "../../src/panel/firestore";
import { firstHour, hourKeys, hourStart, pickReleases } from "../../src/panel/releases";
import { appStore } from "../../src/panel/stores";
import { cohortWeeks, versions } from "../../src/panel/usage";

const analytics = (rows: Row[]) =>
  ({ report: async () => rows, timeZone: async () => "UTC" }) as unknown as Analytics;

test("the newest public releases with enough users are picked", () => {
  const rows = [
    { day: "20260901", version: "3.9.0", users: 9000 },
    { day: "20261002", version: "4.0.0", users: 20 },
    { day: "20261005", version: "4.0.0", users: 500 },
    { day: "20261004", version: "4.0.0", users: 200 },
    { day: "20261101", version: "4.0.1", users: 300 },
    { day: "20261201", version: "4.1.0", users: 149 },
    { day: "20261202", version: "4.2.0-beta", users: 900 },
    { day: "20261010", version: "3.17.0", users: 400 },
  ];
  assert.deepEqual(pickReleases(rows, "20260901", 2), [
    { version: "4.0.1", day: "20261101" },
    { version: "3.17.0", day: "20261010" },
  ]);
  // Already there when the window starts
  assert.ok(!pickReleases(rows, "20260901", 9).some(({ version }) => version === "3.9.0"));
});

test("release hours follow the property time zone", () => {
  const hour = firstHour(new Map([["2026121701", 800], ["2026121623", 150], ["2026121622", 149]]));
  assert.equal(hour, "2026121623");
  assert.equal(hourStart("2026121623", "Etc/GMT-2"), Date.UTC(2026, 11, 16, 21));
  assert.equal(hourStart("2026072012", "Europe/Madrid"), Date.UTC(2026, 6, 20, 10));
  assert.deepEqual(hourKeys(hourStart("2026121623", "Etc/GMT-2"), 3, "Etc/GMT-2"),
    ["2026121623", "2026121700", "2026121701"]);
});

test("crash rows become accumulated curves", () => {
  const curves = accumulate([
    ["ios", "4.0.1", "FATAL", "0", "2"],
    ["ios", "4.0.1", "FATAL", "46", "3"],
    ["android", "4.0.1", "ANR", "47", "1"],
  ]);
  const fatal = curves["4.0.1"].ios?.FATAL ?? [];
  assert.equal(fatal.length, 48);
  assert.deepEqual([fatal[0], fatal[45], fatal[46], fatal[47]], [2, 2, 5, 5]);
  assert.equal(curves["4.0.1"].android?.ANR?.[47], 1);
  assert.equal(curves["4.0.1"].android?.FATAL, undefined);
});

test("a failing or hanging source leaves the rest of the block", async () => {
  const failed: string[] = [];
  const block = await collect("hourly", Date.UTC(2026, 11, 17), {
    travel: async () => {
      throw new Error("no permission");
    },
    server: () => new Promise(() => undefined),
    day: async () => "20261217",
  }, (name) => failed.push(name), 20);
  assert.deepEqual(block.data, { travel: null, server: null, day: "20261217" });
  assert.deepEqual(block.errors, ["travel", "server"]);
  assert.equal(block.causes.travel, "Error: no permission");
  assert.match(block.causes.server, /^Error: No answer in \d+ ms$/);
  assert.deepEqual(failed, ["travel", "server"]);
});

test("sweeper passes that did not run count as failed", async () => {
  const now = Date.UTC(2026, 11, 18, 12);
  const api = async (url: string) => url.includes("logging.googleapis.com")
    ? { entries: new Array(12).fill({}) }
    : { timeSeries: [{
      resource: { labels: { function_name: "travel-sendTravelNotifications" } },
      metric: { labels: { status: "timeout" } },
      points: [{ interval: { endTime: new Date(now).toISOString() }, value: { int64Value: "3" } }],
    }] };
  const store = (expires: number) => ({
    find: async () => [
      { id: "control", data: { owner: "sweeper", interval_s: 120 } },
      { id: "lease", data: { holder: "vm", expires_at: expires } },
    ],
  }) as unknown as Store;
  const delivery = await alertDelivery(api, "p", store(now + 60000), now);
  assert.deepEqual(delivery.slice(0, 2), [["status", 30, 18], ["travel", 3, 3]]);
  const takenOver = await alertDelivery(api, "p", store(now - 60000), now);
  assert.deepEqual(takenOver[0], ["status", 0, 0]);
});

test("a day Analytics has not processed is not zero", async () => {
  const found = await versions(analytics([
    { d: ["20261214", "4.0.1"], m: [100] },
    { d: ["20261215", "4.0.1"], m: [80] },
    { d: ["20261215", "4.1.0"], m: [20] },
  ]), Date.UTC(2026, 11, 17, 12));
  assert.deepEqual(found.total.slice(-3), [100, 100, null]);
  assert.deepEqual(found.series.map(([name, users]) => [name, (users as (number | null)[]).slice(-3)]), [
    ["4.0.1", [100, 80, null]],
    ["4.1.0", [null, 20, null]],
  ]);
});

test("a failing App Store country only drops itself", async () => {
  const fetcher = async (url: string) => ({
    ok: !url.endsWith("=gb"),
    status: 503,
    json: async () => ({ results: [{ averageUserRating: 4.5, userRatingCount: 10 }] }),
  });
  const ga = analytics([{ d: ["US"], m: [9] }, { d: ["GB"], m: [5] }]);
  assert.deepEqual(await appStore(ga, fetcher as unknown as typeof fetch), [["us", 4.5, 10]]);
});

test("retention weeks are full and old enough", () => {
  const weeks = cohortWeeks(Date.UTC(2026, 11, 17, 12), 3, "UTC");
  assert.deepEqual(weeks.map(({ startDate, endDate }) => [startDate, endDate]), [
    ["2026-11-16", "2026-11-22"],
    ["2026-11-23", "2026-11-29"],
    ["2026-11-30", "2026-12-06"],
  ]);
});
