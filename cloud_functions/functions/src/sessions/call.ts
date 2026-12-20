import { randomBytes } from "crypto";
import { CallableOptions, HttpsError, onCall } from "firebase-functions/v2/https";
import { logger } from "firebase-functions/v2";
import * as admin from "firebase-admin";
import { Author, SESSION_RECHECK, findAuthor, requireAuthor } from "../feedback/author";
import { recentlyVerified } from "../players/verified_players";
import { aDayInMilliseconds } from "../shared/helpers";
import {
  MAP_SECRETS, SQUAWK_TICKET_SECRETS, TORN_EXTRA_SECRETS, squawkTicketKey, territoryMapKey,
} from "../shared/keys";
import { decodeGzip, r2Client } from "../shared/r2";
import { controlFrom, controlRef } from "../territory_map/store";
import { weatherKey } from "../territory_map/weather";
import { Claim, Take, mayCredit, readClaim, readTake, takeRejection } from "./take";
import { CHECKER_DIR, CheckerFiles, Checked, cachedChecker } from "./checker";
import {
  BASIC_LEVEL, MAX_LEVEL, StoredToken, effectiveLevel, levelFrom, levelOfTask, missingTasks, tokenFrom, tokenIsValid,
  withResult, writePaths,
} from "./badges";
import { callsOut, overLimit, withCall } from "./calls";
import { dueGrants, grantWrites, heldGrants, unmetRequires } from "./grants";
import { newTicket, signTicket, ticketExtras, ticketMetar } from "./ticket";
import { signedTask } from "./races";
import { entryFields, grantPoints, taskDelta, taskKind, withPoints } from "./points";
import { badgeDocs } from "./collections";
import { Ended, endSigned, judge, rejected, stored } from "./hand_in";

const LEVEL_KEY = "badge_level";
const TOKEN_TTL_MS = 7 * aDayInMilliseconds;
const REMOTE_CACHE_MS = 60 * 1000;
const REPORT_CACHE_MS = 5 * 60 * 1000;

const options = {
  region: "us-east4", memory: "256MiB", timeoutSeconds: 30, maxInstances: 5, secrets: TORN_EXTRA_SECRETS,
} as const;
const beginOptions = { ...options, secrets: [...TORN_EXTRA_SECRETS, ...SQUAWK_TICKET_SECRETS, ...MAP_SECRETS] };
export const endOptions: CallableOptions = {
  region: "us-east4", memory: "1GiB", cpu: 1, concurrency: 1, timeoutSeconds: 60, maxInstances: 5,
  secrets: [...TORN_EXTRA_SECRETS, ...SQUAWK_TICKET_SECRETS, ...MAP_SECRETS],
};

const loadedChecker = cachedChecker(CHECKER_DIR);

export function checkerOrLog(): CheckerFiles | undefined {
  const checker = loadedChecker();
  if (typeof checker !== "string") return checker;
  logger.error(`checker missing: ${checker}`);
  return undefined;
}

// Logged at cold start if missing
if (process.env.FUNCTION_TARGET === "endSession") checkerOrLog();

export const checkerMissing = () => new HttpsError("unavailable", "checker missing", { reason: "checker_missing" });
export const checkerDown = () => new HttpsError("unavailable", "checker did not start", { reason: "checker_down" });
export const malformed = () => new HttpsError("invalid-argument", "token, task or recording malformed");

const tickets = () => admin.firestore().collection("session_tickets");
const playerDocs = () => admin.firestore().collection("players");

async function readRemoteLevel(): Promise<number> {
  try {
    const value = (await admin.remoteConfig().getTemplate()).parameters?.[LEVEL_KEY]?.defaultValue;
    return value !== undefined && "value" in value ? levelFrom(Number(value.value)) : 0;
  } catch (e) {
    logger.warn(`badges: Remote Config unreadable: ${e}`);
    return 0;
  }
}

async function readReport(): Promise<unknown> {
  try {
    const control = controlFrom((await controlRef(admin.firestore()).get()).data());
    const r2 = r2Client(territoryMapKey(), "beginSession");
    if (control === null || r2 === null) return null;
    const raw = await r2.get(weatherKey(control.publish_prefix));
    return raw === null ? null : decodeGzip(raw);
  } catch (e) {
    logger.warn(`sessions: weather unreadable: ${e}`);
    return null;
  }
}

export function cachedFor<T>(ttlMs: number, read: () => Promise<T>): () => Promise<T> {
  let cache: { value: T; until: number } | undefined;
  return async () => {
    const now = Date.now();
    if (cache !== undefined && cache.until > now) return cache.value;
    const value = await read();
    cache = { value, until: now + ttlMs };
    return value;
  };
}

const remoteLevel = cachedFor(REMOTE_CACHE_MS, readRemoteLevel);
const liveReport = cachedFor(REPORT_CACHE_MS, readReport);

async function listedLevel(playerId: unknown): Promise<number> {
  if (!Number.isSafeInteger(playerId) || (playerId as number) <= 0) return 0;
  return levelFrom((await admin.firestore().collection("badge_access").doc(`${playerId}`).get()).get("level"));
}

export async function asPlayer<T>(
  uid: string,
  needed: number,
  write: (player: Author, level: number) => Promise<T>,
  recheck?: typeof SESSION_RECHECK
): Promise<T> {
  const closed = new HttpsError("failed-precondition", "closed", { reason: "closed" });
  const remote = await remoteLevel();
  let lastRead: { playerId: unknown; level: number } | undefined;
  const levelOf = async (playerId: unknown) => {
    if (lastRead === undefined || lastRead.playerId !== playerId) lastRead = { playerId, level: await listedLevel(playerId) };
    return lastRead.level;
  };
  if (remote < needed) {
    const saved = (await playerDocs().doc(uid).get()).get("verifiedPlayerId");
    if (effectiveLevel(remote, await levelOf(saved)) < needed) throw closed;
  }
  const player = await requireAuthor(uid, recheck);
  const level = remote >= MAX_LEVEL ? remote : effectiveLevel(remote, await levelOf(player.playerId));
  if (level < needed) throw closed;
  return write(player, level);
}

export async function recheckSaved(uid: string) {
  try {
    const saved = (await playerDocs().doc(uid).get()).data();
    if (saved !== undefined && recentlyVerified(saved, Date.now())) await findAuthor(uid, true, SESSION_RECHECK);
  } catch (e) {
    logger.warn(`Session recheck of ${uid} failed: ${e}`);
  }
}

export const beginSession = onCall(beginOptions, async (request) => {
  if (!request.auth) throw new HttpsError("unauthenticated", "Sign in first");
  const checker = checkerOrLog();
  if (checker === undefined) throw checkerMissing();
  const task = request.data?.task;
  const signed = typeof task === "string" ? signedTask(checker, task) : undefined;
  const level = signed?.level ?? (typeof task === "string" ? levelOfTask(checker.levels, task) : undefined);
  if (level === undefined) throw new HttpsError("invalid-argument", "task is unknown");
  const extras = signed === undefined ? {} : ticketExtras(signed.kind, request.data);
  if (extras === undefined) throw new HttpsError("invalid-argument", "turn or board malformed");
  const uid = request.auth.uid;
  const seed = randomBytes(4).readUInt32LE(0);
  const now = Date.now();
  if (signed !== undefined) {
    const fixed = signed.kind === "race" || signed.kind === "mission";
    const metar = ticketMetar(signed.kind, fixed ? null : await liveReport(), now);
    const issue = (playerId: number) => {
      const issued = newTicket(uid, playerId, task, seed, metar, now, extras);
      return { ticket: signTicket(issued, squawkTicketKey()), seed, metar, at: now, expiresAt: issued.expiresAt, ...extras };
    };
    if (await remoteLevel() >= level) {
      await recheckSaved(uid);
      return issue(0);
    }
    return asPlayer(uid, level, async (player) => issue(player.playerId), SESSION_RECHECK);
  }
  return asPlayer(uid, level, async (player) => {
    const badgeRef = badgeDocs().doc(`${player.playerId}`);
    const token = randomBytes(24).toString("base64url");
    await admin.firestore().runTransaction(async (transaction) => {
      const badge = await transaction.get(badgeRef);
      const unmet = unmetRequires(checker.requires[task], badge.get("tasks"), heldGrants(badge.data()));
      if (unmet.length > 0) throw new HttpsError("failed-precondition", "not yet", { reason: "order", unmet });
      if (callsOut(badge.get("calls"), "begin", now)) throw overLimit();
      transaction.set(tickets().doc(token), {
        uid,
        playerId: player.playerId,
        task,
        seed,
        issuedAt: now,
        expireAt: admin.firestore.Timestamp.fromMillis(now + TOKEN_TTL_MS),
      });
      transaction.set(badgeRef, { calls: withCall(badge.get("calls"), "begin", now) }, { mergeFields: ["calls"] });
    });
    return { token, seed };
  }, SESSION_RECHECK);
});

async function endWithToken(checker: CheckerFiles, uid: string, player: Author, playerLevel: number, task: string,
  level: number, take: Take, token: string, claim: Claim | undefined): Promise<Ended> {
  const tokenRef = tickets().doc(token);
  const badgeRef = badgeDocs().doc(`${player.playerId}`);
  const [savedDoc, before] = await admin.firestore().getAll(tokenRef, badgeRef);
  const saved = savedDoc.data() as StoredToken | undefined;
  if (!tokenIsValid(saved, uid, player.playerId, task, Date.now())) return rejected(task, "token");
  let reason = takeRejection(take, saved.seed, saved.issuedAt, Date.now(), checker.hours[task]);
  const judged = reason === undefined && mayCredit(before.data(), task, false, take, claim);
  if (judged && callsOut(before.get("calls"), "end", Date.now())) throw overLimit();
  let checked: Checked | undefined;
  if (judged) {
    const verdict = await judge(checker, task, take, saved.seed, level);
    // Token kept, nothing counted
    if ("unavailable" in verdict) return { status: "unavailable" };
    if ("reason" in verdict) reason = verdict.reason;
    else checked = verdict.checked;
  }

  const outcome = await admin.firestore().runTransaction(async (transaction) => {
    const [again, badge] = await transaction.getAll(tokenRef, badgeRef);
    const now = Date.now();
    if (!tokenIsValid(again.data() as StoredToken | undefined, uid, player.playerId, task, now)) return "token";
    transaction.delete(tokenRef);
    if (!judged) return reason ?? 0;
    const calls = withCall(badge.get("calls"), "end", now);
    if (reason !== undefined || checked === undefined) {
      transaction.set(badgeRef, { calls }, { mergeFields: ["calls"] });
      return reason ?? "checker";
    }
    const old = badge.get("tasks");
    const tasks = withResult(old, task, stored(checked, take, now));
    const due = dueGrants(checker.grants, tasks, heldGrants(badge.data()), playerLevel);
    if (due.length > 0) logger.info(`session ${task} grants ${due.join(",")}`);
    const kind = taskKind(task, checker.levels, checker.scored);
    const points = taskDelta(kind, old?.[task], tasks[task], checker.passMarks[task]) + grantPoints(due);
    const fields = {
      playerId: player.playerId, name: player.name, tasks, updatedAt: now, ...grantWrites(due, now),
      ...entryFields(badge.data(), points, player.faction ?? 0, now), calls,
    };
    transaction.set(badgeRef, fields, { mergeFields: writePaths(fields) });
    return points;
  });
  return typeof outcome === "string" ? rejected(task, outcome) : { status: "ok", points: outcome };
}

export const endSession = onCall(endOptions, async (request) => {
  if (!request.auth) throw new HttpsError("unauthenticated", "Sign in first");
  const uid = request.auth.uid;
  const task = request.data?.task;
  const checker = checkerOrLog();
  if (checker === undefined) throw checkerMissing();
  const take = readTake(request.data?.recording, checker.header);
  if (typeof task !== "string" || take === undefined) throw malformed();
  const signed = signedTask(checker, task);
  if (signed?.kind === "free") throw malformed();
  const token = signed === undefined ? tokenFrom(request.data?.token) : undefined;
  if (signed === undefined && token === undefined) throw malformed();
  if (take.format > checker.format) throw checkerMissing();
  const level = signed?.level ?? levelOfTask(checker.levels, task);
  if (level === undefined) throw malformed();
  if (take.format < checker.format) throw new HttpsError("failed-precondition", "update the app", { reason: "update_app" });
  const claim = readClaim(request.data?.claim);
  const result = await asPlayer(uid, level, (player, playerLevel) => signed === undefined
    ? endWithToken(checker, uid, player, playerLevel, task, level, take, token as string, claim)
    : endSigned(checker, uid, player, task, signed, take, request.data?.ticket, claim));
  if (result.status === "unavailable") throw checkerDown();
  return result;
});

export const refreshBadges = onCall(options, async (request) => {
  if (!request.auth) throw new HttpsError("unauthenticated", "Sign in first");
  const checker = checkerOrLog();
  if (checker === undefined) throw checkerMissing();
  return asPlayer(request.auth.uid, BASIC_LEVEL, async (player, level) => {
    const ref = badgeDocs().doc(`${player.playerId}`);
    return admin.firestore().runTransaction(async (transaction) => {
      const data = (await transaction.get(ref)).data();
      const held = heldGrants(data);
      const due = dueGrants(checker.grants, data?.tasks, held, level);
      if (due.length > 0) {
        const now = Date.now();
        const fields = {
          ...grantWrites(due, now), points: withPoints(data?.points, grantPoints(due), now), updatedAt: now,
        };
        transaction.set(ref, fields, { mergeFields: writePaths(fields) });
      }
      const missing = missingTasks(checker.levels, data?.tasks);
      return { status: missing.length > 0 ? "missing" : "ok", missing, badges: [...held, ...due] };
    });
  });
});
