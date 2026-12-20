import * as admin from "firebase-admin";
import { onSchedule } from "firebase-functions/v2/scheduler";
import { logger } from "firebase-functions/v2";
import { aDayInMilliseconds } from "../shared/helpers";
import { TORN_EXTRA_SECRETS } from "../shared/keys";
import { isTornKey } from "../shared/torn_api";
import { UNAVAILABLE_STREAK, VerifyPool, pendingChecks, takeVerifySlot, verifyPlayer } from "./verified_players";

const CHECKS_PER_RUN = 50;

async function retryPool(pool: VerifyPool) {
  const outcomes: Record<string, number> = {};
  let unanswered = 0;
  const waiting = await pendingChecks().orderBy(pool).limit(CHECKS_PER_RUN).get();
  for (const mark of waiting.docs) {
    if (unanswered >= UNAVAILABLE_STREAK) break;
    const player = (await admin.firestore().collection("players").doc(mark.id).get()).data();
    let outcome = "settled";
    if (player && player.active !== false && isTornKey(player.apiKey) && !(player.verifiedAt > mark.get(pool))) {
      const full = await takeVerifySlot(mark.id, pool);
      if (full === "total") break;
      outcome = full ? "limited" : await verifyPlayer(mark.id, player.apiKey, 1);
      if (!full) unanswered = outcome === "unavailable" ? unanswered + 1 : 0;
    }
    outcomes[outcome] = (outcomes[outcome] ?? 0) + 1;
    const retry = ["limited", "unavailable", "stale"].includes(outcome) && Date.now() - mark.get("since") < aDayInMilliseconds;
    const unchanged = { lastUpdateTime: mark.updateTime };
    // To the back of the line
    await (retry ? mark.ref.update({ [pool]: Date.now() }, unchanged) : mark.ref.delete(unchanged))
      .catch((e) => logger.info(`Verify retry of ${mark.id} marked again: ${e}`));
  }
  return outcomes;
}

export async function retryVerifications() {
  await Promise.all((["known", "new"] as const).map(async (pool) => {
    const outcomes = await retryPool(pool);
    if (Object.keys(outcomes).length > 0) logger.info(`Verify retries, ${pool} players: ${JSON.stringify(outcomes)}`);
  }));
}

export const retryPlayerChecks = onSchedule(
  {
    schedule: "*/10 * * * *",
    region: "us-east4",
    memory: "256MiB",
    timeoutSeconds: 540,
    secrets: TORN_EXTRA_SECRETS,
  },
  retryVerifications
);
