import { logger } from "firebase-functions/v2";
import { defineSecret } from "firebase-functions/params";
import { onSchedule } from "firebase-functions/v2/scheduler";
import { Block, collect, Config, dailySections, hourlySections, sources, Sources } from "./blocks";
import { googleApi, metadataToken } from "./google";

const INGEST_URL = "https://status.tornpda.com/ingest";
// Left to send what was collected
const SEND_MARGIN_S = 60;
const HOURLY_S = 300;
const DAILY_S = 540;

const ingestKey = defineSecret("PANEL_INGEST_KEY");
// JSON: analytics property and Lite project
const sourceIds = defineSecret("PANEL_SOURCES");
const secrets = [ingestKey, sourceIds];

function config(): Config {
  const { analytics, lite } = JSON.parse(sourceIds.value() || "{}");
  if (!analytics || !lite) throw new Error(`${sourceIds.name} lacks analytics or lite`);
  return { project: process.env.GCLOUD_PROJECT as string, analytics, lite };
}

async function send(block: Block): Promise<void> {
  const response = await fetch(INGEST_URL, {
    method: "POST",
    headers: { "Authorization": `Bearer ${ingestKey.value()}`, "Content-Type": "application/json" },
    body: JSON.stringify(block),
    signal: AbortSignal.timeout(30000),
  });
  if (!response.ok) throw new Error(`Status ingest: HTTP ${response.status}`);
}

async function run(block: Block["block"], timeoutS: number,
  sections: (from: Sources) => ReturnType<typeof dailySections>) {
  const now = Date.now();
  const from = sources(googleApi(metadataToken()), config(), now);
  const result = await collect(block, now, sections(from),
    (name, error) => logger.error(`panel ${block}: ${name} failed`, { error: String(error) }),
    (timeoutS - SEND_MARGIN_S) * 1000);
  await send(result);
  logger.info(`panel ${block} sent`, { ms: Date.now() - now, errors: result.errors });
}

const shared = { region: "us-east4", maxInstances: 1, retryCount: 0, secrets };

export const hourly = onSchedule({
  ...shared, schedule: "5 * * * *", memory: "512MiB", timeoutSeconds: HOURLY_S,
}, () => run("hourly", HOURLY_S, hourlySections));

export const daily = onSchedule({
  ...shared, schedule: "30 6 * * *", timeZone: "Europe/Madrid", memory: "512MiB", timeoutSeconds: DAILY_S,
}, () => run("daily", DAILY_S, dailySections));
