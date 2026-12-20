import { randomInt } from "crypto";
import { HttpsError, onCall } from "firebase-functions/v2/https";
import { logger } from "firebase-functions/v2";
import * as admin from "firebase-admin";
import { Author } from "../feedback/author";
import { aDayInMilliseconds } from "../shared/helpers";
import { squawkTicketKey } from "../shared/keys";
import { FREE_LEVEL, isRecord, writePaths } from "./badges";
import { CheckerFiles, runFreeCheck, runSummary } from "./checker";
import {
  asPlayer, cachedFor, checkerDown, checkerMissing, checkerOrLog, endOptions, malformed,
} from "./call";
import { callsOut, overLimit, withCall } from "./calls";
import { badgeDocs, freeDigests, freeTickets, inTop } from "./collections";
import { TOP_SIZE } from "./races";
import {
  FreeLog, FreeWindow, creditedSeconds, freeBadgeFrom, isPlayedDay, isOver, judgeRejection, judgedOut, logRejection,
  readFreeJudge, readFreeLog, repeatedLog, skippedRun, verdictOf, wantReason, withCreditedTime, withJudgeSpent,
  withJudgedWindow, withLoggedWindow,
} from "./free_run";
import { FREE_CONFIG_PATH, FreeLimits, freeLimitsFrom } from "./free_limits";
import { dayOf, withPlayedDay, withPoints } from "./points";
import { Take, readTake, takeRejection } from "./take";
import { FREE_TASK, Ticket, readTicket, ticketConditions, ticketRejection } from "./ticket";

const CONFIG_CACHE_MS = 5 * 60 * 1000;
const ROLL_STEPS = 1_000_000;
const DIGEST_DAYS = 60;

export interface FreeContext {
  uid: string;
  player: Author;
  key: string;
  now: number;
  limits: FreeLimits;
}

type Logged = { status: "ok" | "rejected"; wanted: boolean } | { status: "unavailable" };
type Judged = { status: "ok"; points: number } | { status: "flagged" | "rejected" };

const refused = (what: string, reason: string) => {
  logger.info(`free ${what} rejected: ${reason}`);
  return { status: "rejected" as const };
};
const logRefused = (reason: string) => ({ ...refused("log", reason), wanted: false });

async function readLimits(): Promise<FreeLimits> {
  try {
    return freeLimitsFrom((await admin.firestore().doc(FREE_CONFIG_PATH).get()).data());
  } catch (e) {
    logger.warn(`free: limits unreadable: ${e}`);
    return freeLimitsFrom(undefined);
  }
}

const freeLimits = cachedFor(CONFIG_CACHE_MS, readLimits);

function freeTicket(raw: unknown, context: FreeContext): Ticket | string {
  const ticket = readTicket(raw, context.key);
  if (ticket === undefined) return "ticket";
  const late = context.now - context.limits.graceSeconds * 1000;
  const reason = ticketRejection(ticket, context.uid, context.player.playerId, FREE_TASK, late);
  if (reason !== undefined) return reason;
  return ticket.metar === null ? "metar" : ticket;
}

const ticketId = (raw: unknown) => String(raw).split(".")[1];

const windowsOf = (data: Record<string, unknown> | undefined) =>
  (isRecord(data?.windows) ? data.windows : {}) as Record<string, FreeWindow>;

const playerFields = (player: Author, now: number) =>
  ({ playerId: player.playerId, name: player.name, faction: player.faction ?? 0, updatedAt: now });

export async function logWindow(context: FreeContext, checker: CheckerFiles, log: FreeLog,
  roll: number): Promise<Logged> {
  const { player, now, limits } = context;
  const ticket = freeTicket(log.ticket, context);
  if (typeof ticket === "string") return logRefused(ticket);
  const ticketRef = freeTickets().doc(ticketId(log.ticket));
  const badgeRef = badgeDocs().doc(`${player.playerId}`);
  const [first, badgeBefore] = await admin.firestore().getAll(ticketRef, badgeRef);
  const repeated = repeatedLog(windowsOf(first.data())[`${log.windowId}`], log.digest);
  if (repeated !== undefined) return { status: "ok", ...repeated };
  if (callsOut(badgeBefore.get("calls"), "log", now)) throw overLimit();
  const ran = await runSummary(checker, log.samples, log.start, ticketConditions(ticket));
  if ("unavailable" in ran) return { status: "unavailable" };
  const summary = "summary" in ran ? ran.summary : undefined;
  const reason = "error" in ran ? `summary: ${ran.error}`
    : ran.summary.digest !== log.digest || ran.summary.airSeconds !== log.airSeconds ? "digest" : undefined;

  const before = freeBadgeFrom(badgeBefore.get("free"), now);
  const top = { hours: false, points: false };
  if (summary !== undefined && !isOver(summary, limits)) {
    const points = withJudgedWindow(before, summary).points;
    const total = withPoints(badgeBefore.get("points"), points, now).total;
    top.points = points > 0 && await inTop("points.total", total, TOP_SIZE);
    const minutes = Math.floor((before.seconds + summary.airSeconds) / 60);
    top.hours = !top.points && !judgedOut(before, now, limits) && await inTop("free.minutes", minutes, limits.topRacers);
  }

  const digestRef = freeDigests().doc(log.digest);
  return admin.firestore().runTransaction(async (transaction) => {
    const [saved, digest, badge] = await transaction.getAll(ticketRef, digestRef, badgeRef);
    const windows = windowsOf(saved.data());
    const again = repeatedLog(windows[`${log.windowId}`], log.digest);
    if (again !== undefined) return { status: "ok" as const, ...again };
    const calls = withCall(badge.get("calls"), "log", now);
    const refusal = reason ?? logRejection(windows, log.windowId, digest.exists, limits);
    if (refusal !== undefined || summary === undefined) {
      transaction.set(badgeRef, { calls }, { mergeFields: ["calls"] });
      return logRefused(refusal ?? "summary");
    }
    const free = freeBadgeFrom(badge.get("free"), now);
    const seconds = creditedSeconds(summary.airSeconds, free, ticket, now, limits);
    const asked = wantReason(summary, free, roll, top, now, limits);
    const wanted = asked !== undefined;
    if (wanted) logger.info(`free window wanted: ${asked}`);
    const window: FreeWindow = { digest: log.digest, start: log.start, seconds, day: dayOf(now), wanted };
    const taken = withLoggedWindow(free, seconds, wanted, ticket, now);
    const pays = !wanted && !top.points && !isOver(summary, limits);
    const logged = pays ? withJudgedWindow(taken, summary) : { free: taken, points: 0 };
    transaction.set(ticketRef, {
      playerId: player.playerId,
      windows: { ...windows, [`${log.windowId}`]: window },
      expireAt: admin.firestore.Timestamp.fromMillis(ticket.expiresAt + limits.graceSeconds * 1000),
    });
    const expireAt = admin.firestore.Timestamp.fromMillis(now + DIGEST_DAYS * aDayInMilliseconds);
    transaction.set(digestRef, { playerId: player.playerId, at: now, expireAt });
    const fields = {
      ...playerFields(player, now), free: logged.free, calls,
      ...(isPlayedDay(logged.free, dayOf(now)) ? { flownDays: withPlayedDay(badge.get("flownDays"), now) } : {}),
      ...(logged.points > 0 ? { points: withPoints(badge.get("points"), logged.points, now) } : {}),
    };
    transaction.set(badgeRef, fields, { mergeFields: writePaths(fields) });
    return { status: "ok" as const, wanted };
  });
}

export async function judgeWindow(context: FreeContext, raw: { ticket: unknown; windowId: number; start: string },
  judge: { checker: CheckerFiles; take: Take } | undefined): Promise<Judged> {
  const { player, now } = context;
  const ticket = freeTicket(raw.ticket, context);
  if (typeof ticket === "string") return refused("judge", ticket);
  const ticketRef = freeTickets().doc(ticketId(raw.ticket));
  const badgeRef = badgeDocs().doc(`${player.playerId}`);
  const id = `${raw.windowId}`;
  const [first, badgeBefore] = await admin.firestore().getAll(ticketRef, badgeRef);
  const before = windowsOf(first.data())[id];
  const reason = judgeRejection(before, raw.start) ??
    (judge && takeRejection(judge.take, ticket.seed, ticket.issuedAt, now));
  if (reason !== undefined) return refused("judge", reason);
  if (callsOut(badgeBefore.get("calls"), "judge", now)) throw overLimit();
  const started = Date.now();
  const ran = skippedRun(judge) ??
    await runFreeCheck(judge!.checker, judge!.take.bytes, ticket.seed, ticketConditions(ticket), raw.start);
  logger.info(`free window checked in ${Date.now() - started} ms`);
  if (!("summary" in ran)) logger.warn(`free window checker: ${"error" in ran ? ran.error : ran.unavailable}`);
  const verdict = verdictOf(ran, before?.digest, judge?.take.format ?? 0);

  return admin.firestore().runTransaction(async (transaction) => {
    const [saved, badge] = await transaction.getAll(ticketRef, badgeRef);
    const window = windowsOf(saved.data())[id];
    const again = judgeRejection(window, raw.start);
    if (again !== undefined) return refused("judge", again);
    transaction.update(ticketRef, { [`windows.${id}.judged`]: verdict });
    const calls = withCall(badge.get("calls"), "judge", now);
    if (verdict === "rejected") {
      transaction.set(badgeRef, { calls }, { mergeFields: ["calls"] });
      return refused("judge", "checker");
    }
    const free = withJudgeSpent(freeBadgeFrom(badge.get("free"), now), now);
    if (verdict === "flagged") {
      logger.warn(`free window flagged for ${player.playerId}`);
      const fields = { ...playerFields(player, now), free: { ...free, flagged: true }, calls };
      transaction.set(badgeRef, fields, { mergeFields: writePaths(fields) });
      return { status: "flagged" as const };
    }
    const credited = withCreditedTime(free, window.seconds, window.day);
    const judged = "summary" in ran && verdict === "ok"
      ? withJudgedWindow(credited, ran.summary) : { free: credited, points: 0 };
    const fields = {
      ...playerFields(player, now), free: judged.free, calls,
      ...(isPlayedDay(judged.free, window.day) ? { flownDays: withPlayedDay(badge.get("flownDays"), now, window.day) } : {}),
      ...(judged.points > 0 ? { points: withPoints(badge.get("points"), judged.points, now) } : {}),
    };
    transaction.set(badgeRef, fields, { mergeFields: writePaths(fields) });
    return { status: "ok" as const, points: judged.points };
  });
}

async function freeContext(uid: string, player: Author): Promise<FreeContext> {
  return { uid, player, key: squawkTicketKey(), now: Date.now(), limits: await freeLimits() };
}

export const logSquawk = onCall(endOptions, async (request) => {
  if (!request.auth) throw new HttpsError("unauthenticated", "Sign in first");
  const checker = checkerOrLog();
  if (checker === undefined) throw checkerMissing();
  const log = readFreeLog(request.data);
  if (log === undefined) throw malformed();
  const uid = request.auth.uid;
  const result = await asPlayer(uid, FREE_LEVEL, async (player) =>
    logWindow(await freeContext(uid, player), checker, log, randomInt(ROLL_STEPS) / ROLL_STEPS));
  if (result.status === "unavailable") throw checkerDown();
  return result;
});

export const judgeSquawk = onCall(endOptions, async (request) => {
  if (!request.auth) throw new HttpsError("unauthenticated", "Sign in first");
  const checker = checkerOrLog();
  const window = readFreeJudge(request.data);
  const take = checker && readTake(request.data?.recording, checker.header);
  if (window === undefined || (checker !== undefined && take === undefined)) throw malformed();
  if (checker && take && take.format < checker.format) {
    throw new HttpsError("failed-precondition", "update the app", { reason: "update_app" });
  }
  const judge = checker && take && { checker, take };
  const uid = request.auth.uid;
  return asPlayer(uid, FREE_LEVEL, async (player) =>
    judgeWindow(await freeContext(uid, player), window, judge));
});
