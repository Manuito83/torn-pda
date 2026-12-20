import { HttpsError, onCall } from "firebase-functions/v2/https";
import { logger } from "firebase-functions/v2";
import * as admin from "firebase-admin";
import { PLAYER_RECHECK, requireAuthor, requireModerator } from "../feedback/author";
import { takeRateLimitSlot } from "../shared/rate_limit";
import { aDayInMilliseconds } from "../shared/helpers";
import { TORN_EXTRA_SECRETS } from "../shared/keys";
import { isTask } from "../sessions/badges";
import { topDocId } from "../sessions/races";
import { badgeDocs, raceTops } from "../sessions/collections";
import { REASONS, STATUS_OF, reportId, reportRejection, reportedLapOf, reviewEffect, withReport } from "./reports";

const REPORTS_PER_DAY = 5;

export const reportDocs = () => admin.firestore().collection("board_reports");

function lapArgs(data: any): { race: string; format: number; playerId: number } {
  const { race, format, playerId } = data ?? {};
  if (!isTask(race) || !Number.isSafeInteger(format) || format <= 0 || !Number.isSafeInteger(playerId) || playerId <= 0) {
    throw new HttpsError("invalid-argument", "race, format or player malformed");
  }
  return { race, format, playerId };
}

const refused = (reason: string) => new HttpsError("failed-precondition", reason, { reason });

const withoutLap = (entries: unknown, playerId: number, net?: number) => (Array.isArray(entries) ? entries : [])
  .filter((e) => e?.playerId !== playerId || (net !== undefined && e?.net !== net));

const options = { region: "us-east4", memory: "256MiB", timeoutSeconds: 30, maxInstances: 5, secrets: TORN_EXTRA_SECRETS } as const;

export const reportEntry = onCall(options, async (request) => {
  if (!request.auth) throw new HttpsError("unauthenticated", "Sign in first");
  const { race, format, playerId } = lapArgs(request.data);
  const reason = request.data?.reason;
  if (!REASONS.includes(reason)) throw new HttpsError("invalid-argument", "reason unknown");
  const reporter = await requireAuthor(request.auth.uid, PLAYER_RECHECK);
  if ((await takeRateLimitSlot(`board_report_${reporter.playerId}`, REPORTS_PER_DAY, aDayInMilliseconds)) === undefined) {
    throw new HttpsError("resource-exhausted", "Too many requests");
  }
  const [mine, theirs, top] = await admin.firestore().getAll(badgeDocs().doc(`${reporter.playerId}`),
    badgeDocs().doc(`${playerId}`), raceTops().doc(topDocId(race, format)));
  const refusal = reportRejection(race, format, playerId, reporter.playerId, mine.data(), theirs.data(), top.data());
  if (refusal !== undefined) throw refused(refusal);
  const record = theirs.get("races")[race];
  const lap = { race, format, playerId, at: record.at, net: record.net };
  const ref = reportDocs().doc(reportId(race, format, playerId));
  await admin.firestore().runTransaction(async (transaction) => {
    const report = withReport((await transaction.get(ref)).data(), lap, reporter.playerId, reason, Date.now());
    if (report !== undefined) transaction.set(ref, report);
  });
  logger.info(`boards: ${reporter.playerId} reported ${ref.id} (${reason})`);
  return { status: "ok" };
});

export const reviewEntry = onCall(options, async (request) => {
  if (!request.auth) throw new HttpsError("unauthenticated", "Sign in first");
  const { race, format, playerId } = lapArgs(request.data);
  const status = STATUS_OF.get(request.data?.action);
  if (status === undefined) throw new HttpsError("invalid-argument", "action unknown");
  const moderator = await requireModerator(request.auth.uid);
  const ref = reportDocs().doc(reportId(race, format, playerId));
  const badgeRef = badgeDocs().doc(`${playerId}`);
  const topRef = raceTops().doc(topDocId(race, format));
  const now = Date.now();
  const outcome = await admin.firestore().runTransaction(async (transaction) => {
    const [reportSnap, badge, top] = await transaction.getAll(ref, badgeRef, topRef);
    const report = reportedLapOf(reportSnap.data());
    if (report === undefined) throw new HttpsError("not-found", "no report");
    const tops = status === "banned" ? (await transaction.get(raceTops())).docs : [];
    const { effect, dropLap } = reviewEffect(report, badge.get("races")?.[race], status);
    transaction.update(ref, { status, reviewedBy: moderator.playerId, reviewedAt: now, updatedAt: now });
    if (dropLap) transaction.update(badgeRef, { [`races.${race}`]: admin.firestore.FieldValue.delete(), updatedAt: now });
    if (status === "removed" && top.exists) {
      const entries = withoutLap(top.get("entries"), playerId, report.net);
      if (entries.length !== top.get("entries")?.length) transaction.update(topRef, { entries });
    }
    for (const doc of tops) {
      const entries = withoutLap(doc.get("entries"), playerId);
      if (entries.length !== doc.get("entries")?.length) transaction.update(doc.ref, { entries });
    }
    return { effect, at: report.at };
  });
  logger.info(`boards: ${moderator.playerId} set ${ref.id} to ${status}${outcome.effect ? "" : ", no effect"}`);
  return { status: "ok", ...outcome };
});
