import { onSchedule } from "firebase-functions/v2/scheduler";
import { logger } from "firebase-functions/v2";
import * as admin from "firebase-admin";
import { checkerOrLog } from "./call";
import { CheckerFiles } from "./checker";
import { badgeDocs } from "./collections";
import { judge } from "./hand_in";
import { KeptRun, claimRefusal, isFalse, keptRunRef, uncheckedOf, voided, withoutTask } from "./kept_runs";
import { signedTask } from "./races";
import { readTake } from "./take";

const REVIEWED_RACERS = 20;
const REVIEW_UNTIL_MS = 4 * 60 * 1000;
const MAX_TRIES = 3;

type Review = { reason?: string } | "later";

async function reviewRun(checker: CheckerFiles, run: KeptRun): Promise<Review> {
  const signed = signedTask(checker, run.task);
  const take = readTake(Buffer.from(run.recording).toString("base64"), checker.header);
  if (signed === undefined || take === undefined || run.build !== checker.build) return {};
  const verdict = await judge(checker, run.task, take, run.seed, signed.level, run.conditions ?? undefined);
  if ("unavailable" in verdict) return "later";
  const reason = "reason" in verdict ? verdict.reason : claimRefusal(run.claim, verdict.checked, signed.kind === "race");
  if (reason === undefined || isFalse(reason) || run.tries + 1 >= MAX_TRIES) return { reason };
  await keptRunRef(run.playerId, run.task).update({ tries: admin.firestore.FieldValue.increment(1) });
  return "later";
}

async function settle(checker: CheckerFiles, playerId: number, task: string, at: number, reason: string | undefined) {
  const badgeRef = badgeDocs().doc(`${playerId}`), runRef = keptRunRef(playerId, task);
  await admin.firestore().runTransaction(async (transaction) => {
    const [badge, saved] = await transaction.getAll(badgeRef, runRef);
    const run = saved.data() as KeptRun | undefined;
    const unchecked = uncheckedOf(badge.data());
    // Newer runs wait
    if (unchecked[task]?.at !== at) return;
    transaction.update(badgeRef, {
      unchecked: withoutTask(unchecked, task), updatedAt: Date.now(),
      ...(reason !== undefined && run ? voided(badge.data()!, run, checker.boards[task] !== undefined) : {}),
      ...(reason !== undefined && isFalse(reason) ? { flagged: true } : {}),
    });
    transaction.delete(runRef);
  });
  if (reason !== undefined) logger.warn(`session ${task} of ${playerId} taken back: ${reason}`);
}

export async function reviewTop(checker: CheckerFiles, inTime: () => boolean): Promise<number> {
  const top = await badgeDocs().orderBy("points.total", "desc").limit(REVIEWED_RACERS).get();
  let done = 0;
  for (const badge of top.docs) {
    const playerId = Number(badge.id);
    for (const [task, { at }] of Object.entries(uncheckedOf(badge.data()))) {
      if (!inTime()) return done;
      try {
        const run = (await keptRunRef(playerId, task).get()).data() as KeptRun | undefined;
        const review = run === undefined ? {} : run.at === at ? await reviewRun(checker, run) : "later";
        if (review === "later") continue;
        await settle(checker, playerId, task, at, review.reason);
        done++;
      } catch (e) {
        logger.error(`session ${task} of ${playerId} not reviewed: ${e}`);
      }
    }
  }
  return done;
}

export const reviewRuns = onSchedule(
  {
    schedule: "*/10 * * * *", region: "us-east4", memory: "1GiB", timeoutSeconds: 300,
    maxInstances: 1, concurrency: 1, retryCount: 0,
  },
  async () => {
    const started = Date.now();
    const checker = checkerOrLog();
    if (checker === undefined) return;
    const done = await reviewTop(checker, () => Date.now() - started < REVIEW_UNTIL_MS);
    if (done > 0) logger.info(`reviewRuns: ${done} runs in ${((Date.now() - started) / 1000).toFixed(1)} s`);
  }
);
