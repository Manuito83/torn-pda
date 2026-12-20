import { logger } from "firebase-functions/v2";
import * as admin from "firebase-admin";
import { Author } from "../feedback/author";
import { squawkTicketKey, territoryMapKey } from "../shared/keys";
import { STATE_CACHE, r2Client } from "../shared/r2";
import { Claim, Take, answerRejection, claimedPass, mayCredit, takeRejection } from "./take";
import { CheckerFiles, Checked, runChecker } from "./checker";
import { writePaths } from "./badges";
import { callsOut, overLimit, withCall } from "./calls";
import { heldGrants, unmetRequires } from "./grants";
import { readTicket, ticketConditions, ticketRejection } from "./ticket";
import { SignedTask, TOP_SIZE, replayKey, signedEntry, topDocId } from "./races";
import { withPoints } from "./points";
import { badgeDocs, inTop, raceTops } from "./collections";
import { claimRefusal, isFalse, keptRunRef, uncheckedOf, withUnchecked, withoutTask } from "./kept_runs";

export type Ended =
  { status: "ok"; points: number } | { status: "rejected" } | { status: "flagged" } | { status: "unavailable" };
type Verdict = { checked: Checked } | { reason: string } | { unavailable: true };

export async function judge(checker: CheckerFiles, task: string, take: Take, seed: number, level: number,
  ticket?: string): Promise<Verdict> {
  const started = Date.now();
  const answer = await runChecker(checker, task, take.bytes, seed, ticket);
  logger.info(`session ${task} checked in ${Date.now() - started} ms`);
  if ("unavailable" in answer) {
    logger.error(`session ${task} worker did not start: ${answer.unavailable}`);
    return { unavailable: true };
  }
  const reason = answerRejection(answer, take, level, ticket !== undefined);
  if (reason === "checker" && "error" in answer) logger.warn(`session ${task} checker: ${answer.error}`);
  return reason === undefined && "checked" in answer ? { checked: answer.checked } : { reason: reason ?? "checker" };
}

export const stored = (checked: Checked, take: Take, at: number) => ({
  score: checked.score, end: take.steps, extra: checked.extra, mark: checked.mark, format: checked.format, at,
});

const claimOf = ({ score, net, extra, mark }: Checked) => ({ score, extra, mark, ...(net === undefined ? {} : { net }) });

export const rejected = (task: string, reason: string): Ended => {
  logger.info(`session ${task} rejected: ${reason}`);
  return { status: "rejected" };
};

async function uploadReplay(task: string, format: number, playerId: number, bytes: Uint8Array): Promise<void> {
  try {
    const r2 = r2Client(territoryMapKey(), "endSession");
    await r2?.put(replayKey(task, format, playerId), Buffer.from(bytes), "application/octet-stream", STATE_CACHE);
  } catch (e) {
    logger.error(`session ${task} replay not saved: ${e}`);
  }
}

export async function endSigned(checker: CheckerFiles, uid: string, player: Author, task: string, signed: SignedTask,
  take: Take, raw: unknown, claim: Claim | undefined): Promise<Ended> {
  const ticket = readTicket(raw, squawkTicketKey());
  if (ticket === undefined) return rejected(task, "ticket");
  const now = Date.now();
  const refused = ticketRejection(ticket, uid, player.playerId, task, now) ??
    takeRejection(take, ticket.seed, ticket.issuedAt, now);
  if (refused !== undefined) return rejected(task, refused);
  const race = signed.kind === "race", mission = signed.kind === "mission";
  const badgeRef = badgeDocs().doc(`${player.playerId}`);
  const topRef = race ? raceTops().doc(topDocId(task, take.format)) : undefined;
  const before = await badgeRef.get();
  if (unmetRequires(signed.requires, before.get("tasks"), heldGrants(before.data())).length > 0) {
    return rejected(task, "order");
  }
  if (!mayCredit(before.data(), task, race, take, claim)) return { status: "ok", points: 0 };
  if (callsOut(before.get("calls"), "score", now)) throw overLimit();

  const claimed = claimedPass(claim, take, race);
  const impossible = claimed && answerRejection({ checked: claimed }, take, signed.level, !mission);
  if (impossible) return rejected(task, impossible);
  const conditions = mission ? undefined : ticketConditions(ticket);
  let judged = claimed === undefined;
  if (claimed !== undefined) {
    const top = topRef ? (await topRef.get()).get("entries") : undefined;
    const run = { task, signed, result: stored(claimed, take, now), net: claimed.net };
    const entry = signedEntry(before.data(), run, checker, top, player, player.faction ?? 0);
    judged = entry.top !== undefined || (entry.points > 0 &&
      await inTop("points.total", withPoints(before.get("points"), entry.points, now).total, TOP_SIZE));
  }
  let checked = claimed, reason: string | undefined, flagged = false;
  if (judged) {
    const verdict = await judge(checker, task, take, ticket.seed, signed.level, conditions);
    if ("unavailable" in verdict) return { status: "unavailable" };
    checked = "checked" in verdict ? verdict.checked : undefined;
    reason = "reason" in verdict ? verdict.reason : claimRefusal(claimed, verdict.checked, race);
    flagged = claimed !== undefined && reason !== undefined && isFalse(reason);
  }

  const outcome = await admin.firestore().runTransaction(async (transaction) => {
    const reads = topRef && judged && reason === undefined ? [badgeRef, topRef] : [badgeRef];
    const [badge, top] = await transaction.getAll(...reads);
    const at = Date.now();
    const calls = withCall(badge.get("calls"), "score", at);
    if (reason !== undefined || checked === undefined) {
      const write = flagged ? { playerId: player.playerId, name: player.name, updatedAt: at, flagged: true, calls }
        : { calls };
      transaction.set(badgeRef, write, { mergeFields: writePaths(write) });
      return undefined;
    }
    const run = { task, signed, result: stored(checked, take, at), net: checked.net };
    const entry = signedEntry(badge.data(), run, checker, top?.get("entries"), player, player.faction ?? 0);
    const laps = judged ? entry.top : undefined;
    if (topRef && laps !== undefined) transaction.set(topRef, { entries: laps, updatedAt: at });
    const old = uncheckedOf(badge.data()), runRef = keptRunRef(player.playerId, task);
    let unchecked = old;
    if (judged && entry.points > 0 && old[task] !== undefined) {
      unchecked = withoutTask(old, task);
      transaction.delete(runRef);
    } else if (!judged && entry.points > 0) {
      unchecked = withUnchecked(old, task, entry.points, at);
      const best = badge.get(race ? "races" : "tasks")?.[task] ?? null;
      const kept = {
        playerId: player.playerId, task, recording: Buffer.from(take.bytes), seed: ticket.seed,
        conditions: conditions ?? null, claim: claimOf(checked), at, build: checker.build, tries: 0,
      };
      transaction.set(runRef, old[task] === undefined ? { ...kept, before: best } : kept, { merge: true });
    }
    const write = { ...entry.write, calls, ...(unchecked === old ? {} : { unchecked }) };
    transaction.set(badgeRef, write, { mergeFields: writePaths(write) });
    return { points: entry.points, top: laps };
  });
  if (outcome === undefined && flagged) {
    logger.warn(`session ${task} flagged for ${player.playerId}: ${reason}`);
    return { status: "flagged" };
  }
  if (outcome === undefined) return rejected(task, reason ?? "checker");
  if (outcome.top !== undefined) await uploadReplay(task, take.format, player.playerId, take.bytes);
  return { status: "ok", points: outcome.points };
}
