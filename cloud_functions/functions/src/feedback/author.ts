import { HttpsError } from "firebase-functions/v2/https";
import { logger } from "firebase-functions/v2";
import * as admin from "firebase-admin";
import { isApiKey } from "../shared/torn_api";
import { returnRateLimitSlot, takeRateLimitSlot } from "../shared/rate_limit";
import { CHECKS_PER_HOUR, MAX_RECHECK_MS, recentlyVerified, verifyPlayer } from "../players/verified_players";
import { aDayInMilliseconds, anHourInMilliseconds } from "../shared/helpers";
import { modSessionUntil } from "./mod_session";
import { cleanText, deny, invalid } from "./input";

const VERIFY_CAP = { id: "feedback_verify_total", perHour: 600 };
const RECHECK_CAP = { id: "feedback_recheck_total", perHour: 1200 };
const TORN_TIMEOUT_MS = 4000;

interface Recheck {
  afterMs: number;
  // Oldest accepted while Torn is silent
  graceMs?: number;
  // Own hourly cap for known players
  cap?: { id: string; perHour: number };
}

export const PLAYER_RECHECK: Recheck = { afterMs: anHourInMilliseconds * 6, graceMs: aDayInMilliseconds };
export const SESSION_RECHECK: Recheck = {
  ...PLAYER_RECHECK, graceMs: MAX_RECHECK_MS, cap: { id: "session_recheck_total", perHour: 600 },
};
export const RECENT_KEY: Recheck = { afterMs: anHourInMilliseconds };

export interface Author {
  playerId: number;
  name: string;
  // Moderator without PIN or app session
  asPlayer?: boolean;
  modUntil?: number;
  // Last key check, or web pass issue
  keyAt?: number;
  unanswered?: Unanswered;
  // Named by the bot
  bot?: boolean;
  // Verified faction, 0 if none
  faction?: number;
}

type Unanswered = "torn_unavailable" | "rate_limited";
type Reason = "no_player" | "no_key" | "not_verified" | Unanswered;

const playerRef = (uid: string) => admin.firestore().collection("players").doc(uid);

export const modsRef = () => admin.firestore().collection("feedback_mods");

// Server written fields only, never players.name
function verifiedAuthor(player: any, now: number): Author | undefined {
  const { verifiedPlayerId, verifiedName, verifiedAt, verifiedFaction } = player;
  if (!recentlyVerified(player, now)) return undefined;
  if (!Number.isSafeInteger(verifiedPlayerId) || verifiedPlayerId <= 0) return undefined;
  if (typeof verifiedName !== "string" || verifiedName === "") return undefined;
  const faction = Number.isSafeInteger(verifiedFaction) && verifiedFaction > 0 ? verifiedFaction : 0;
  return { playerId: verifiedPlayerId, name: verifiedName, faction, keyAt: verifiedAt };
}

// Per uid first, then the global cap
async function takeVerifySlot(uid: string, known: boolean, cap = RECHECK_CAP): Promise<Unanswered | undefined> {
  const id = `verify_${uid}`;
  const windowStart = await takeRateLimitSlot(id, CHECKS_PER_HOUR, anHourInMilliseconds);
  if (windowStart === undefined) return "rate_limited";
  const { id: total, perHour } = known ? cap : VERIFY_CAP;
  if (await takeRateLimitSlot(total, perHour, anHourInMilliseconds) !== undefined) return undefined;
  logger.warn(`Feedback: verify cap reached, ${uid} not verified`);
  await returnRateLimitSlot(id, windowStart, anHourInMilliseconds).catch((e) => logger.warn(`Feedback: slot ${id} not returned: ${e}`));
  return "torn_unavailable";
}

async function verifyAuthorNow(uid: string, apiKey: string, known: boolean, cap?: Recheck["cap"]): Promise<Author | "not_verified" | Unanswered> {
  const refused = await takeVerifySlot(uid, known, cap);
  if (refused !== undefined) return refused;
  const outcome = await verifyPlayer(uid, apiKey, 1, false, TORN_TIMEOUT_MS);
  logger.info(`Feedback: verify ${uid} ${outcome}`);
  if (outcome === "unavailable") return "torn_unavailable";
  if (outcome !== "verified" && outcome !== "unchanged") return "not_verified";
  const fresh = await playerRef(uid).get();
  const now = Date.now();
  const author = fresh.get("apiKey") === apiKey ? verifiedAuthor(fresh.data(), now) : undefined;
  if (author === undefined) return "not_verified";
  if (outcome === "unchanged") {
    await fresh.ref.update({ verifiedAt: now }, { lastUpdateTime: fresh.updateTime })
      .catch((e) => logger.warn(`Feedback: check time of ${uid} not saved: ${e}`));
  }
  return { ...author, keyAt: now };
}

async function checkedAuthor(uid: string, verifyNow: boolean, recheck?: Recheck): Promise<Author | Reason> {
  const player = (await playerRef(uid).get()).data();
  if (player === undefined) return "no_player";
  const isFresh = (author: Author) => recheck === undefined || Date.now() - author.keyAt < recheck.afterMs;
  const known = verifiedAuthor(player, Date.now());
  if (known !== undefined && isFresh(known)) return known;
  if (!isApiKey(player.apiKey)) return "no_key";
  if (!verifyNow) return "not_verified";
  const checked = await verifyAuthorNow(uid, player.apiKey, known !== undefined, recheck?.cap);
  if (typeof checked === "object" || checked === "not_verified") return checked;
  // A parallel call may have settled it
  const latest = verifiedAuthor((await playerRef(uid).get()).data() ?? {}, Date.now());
  if (latest === undefined) return known === undefined ? checked : "not_verified";
  if (isFresh(latest)) return latest;
  if (Date.now() - latest.keyAt >= (recheck?.graceMs ?? 0)) return checked;
  return { ...latest, unanswered: checked };
}

// Moderators act as players without a session
export async function findAuthor(uid: string, verifyNow = true, recheck?: Recheck): Promise<Author | Reason> {
  const author = await checkedAuthor(uid, verifyNow, recheck);
  if (typeof author === "string") return author;
  const modUntil = await modSessionUntil(uid, author.playerId);
  return modUntil === undefined ? { ...author, asPlayer: true } : { ...author, modUntil };
}

export const authorError = (reason: Reason) => new HttpsError("failed-precondition", reason, { reason });

// Older verifications are asked again
export async function requireAuthor(uid: string, recheck?: Recheck): Promise<Author> {
  const author = await findAuthor(uid, true, recheck);
  if (typeof author === "string") throw authorError(author);
  return author;
}

export async function isModerator(playerId: number): Promise<boolean> {
  return (await modsRef().doc(`${playerId}`).get()).exists;
}

// Saved by alta-moderador, never by clients
export async function moderatorName(playerId: number): Promise<string | undefined> {
  const name = (await modsRef().doc(`${playerId}`).get()).get("name");
  return typeof name === "string" && name !== "" ? name : undefined;
}

export async function moderatorIds(): Promise<Set<number>> {
  return new Set((await modsRef().get()).docs.map((doc) => Number(doc.id)));
}

export async function actsAsModerator(author?: Author): Promise<boolean> {
  return author !== undefined && !author.asPlayer && await isModerator(author.playerId);
}

// Set by alta-moderador only, never by clients
export async function isOwnerId(playerId: number): Promise<boolean> {
  return (await modsRef().doc(`${playerId}`).get()).get("owner") === true;
}

export async function isOwner(author?: Author): Promise<boolean> {
  return author !== undefined && !author.asPlayer && !author.bot && await isOwnerId(author.playerId);
}

export async function requireOwner(author: Author) {
  if (!await isOwner(author)) deny("owner_only", author);
}

export async function asModerator(author: Author): Promise<Author> {
  if (await actsAsModerator(author)) return author;
  if (author.asPlayer && await isModerator(author.playerId)) deny("mod_locked");
  throw new HttpsError("permission-denied", "Not a moderator");
}

export async function requireModerator(uid: string): Promise<Author> {
  return asModerator(await requireAuthor(uid));
}

// Named by an API client or moderator
export function givenPlayer(value: any, what: string): Author {
  const playerId = value?.playerId;
  const name = cleanText(value?.name, 1, 32, false);
  if (!Number.isSafeInteger(playerId) || playerId <= 0 || name === undefined) invalid(what);
  return { playerId, name };
}
