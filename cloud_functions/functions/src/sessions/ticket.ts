import { createHmac, timingSafeEqual } from "crypto";
import { isRecord, isWhole } from "./badges";
import type { SignedTask } from "./races";

export const TICKET_TTL_MS = 60 * 60 * 1000;
export const FREE_TICKET_TTL_MS = 6 * TICKET_TTL_MS;
export const FREE_TASK = "free";
const MAX_TICKET = 2048;
const MAX_METAR = 512;
const MAX_REPORT_AGE_S = 2 * 60 * 60;
const MAX_TURN = 2 ** 31 - 1;
const MAX_SPOT = 1e6;
const BOARD_PHASES = ["approaching", "climbing", "cruising"];

export function ticketMetar(kind: SignedTask["kind"], report: unknown, now: number): string | null {
  if (kind === "race" || kind === "mission" || !isRecord(report)) return null;
  const { metar, observed_at: observedAt } = report;
  if (typeof metar !== "string" || metar.length > MAX_METAR || !Number.isSafeInteger(observedAt)) return null;
  return now / 1000 - (observedAt as number) <= MAX_REPORT_AGE_S ? metar : null;
}

// Where the airliner is, map units
export interface BoardSpot {
  x: number;
  z: number;
  metres: number;
  heading: number;
  phase: string;
}

const turnFrom = (raw: unknown) => (isWhole(raw) && (raw as number) <= MAX_TURN ? (raw as number) : undefined);

export function boardSpotFrom(raw: unknown): BoardSpot | undefined {
  if (!isRecord(raw)) return undefined;
  const { x, z, metres, heading, phase } = raw;
  const numbers = [x, z, metres, heading];
  if (!numbers.every((n) => typeof n === "number" && Number.isFinite(n) && Math.abs(n) <= MAX_SPOT)) return undefined;
  if (typeof phase !== "string" || !BOARD_PHASES.includes(phase)) return undefined;
  return { x: x as number, z: z as number, metres: metres as number, heading: heading as number, phase };
}

export function ticketFlight(kind: SignedTask["kind"], data: unknown): { turn?: number; board?: BoardSpot } | undefined {
  const raw = isRecord(data) ? data : {};
  if (kind === "job") {
    const turn = turnFrom(raw.turn ?? 0);
    return turn === undefined ? undefined : { turn };
  }
  if (kind !== "board") return {};
  const board = boardSpotFrom(raw.board);
  return board === undefined ? undefined : { board };
}

export interface Ticket {
  uid: string;
  playerId: number;
  task: string;
  seed: number;
  issuedAt: number;
  metar: string | null;
  expiresAt: number;
  turn?: number;
  board?: BoardSpot;
}

const signature = (body: string, key: string) => createHmac("sha256", key).update(body).digest();

export function newTicket(uid: string, playerId: number, task: string, seed: number, metar: string | null,
  now: number, flight: { turn?: number; board?: BoardSpot } = {}): Ticket {
  const ttl = task === FREE_TASK ? FREE_TICKET_TTL_MS : TICKET_TTL_MS;
  return { uid, playerId, task, seed, issuedAt: now, metar, expiresAt: now + ttl, ...flight };
}

export function signTicket(ticket: Ticket, key: string): string {
  const body = Buffer.from(JSON.stringify(ticket)).toString("base64url");
  return `${body}.${signature(body, key).toString("base64url")}`;
}

export function readTicket(raw: unknown, key: string): Ticket | undefined {
  if (typeof raw !== "string" || raw.length > MAX_TICKET || !/^[\w-]+\.[\w-]+$/.test(raw)) return undefined;
  const [body, signed] = raw.split(".");
  const given = Buffer.from(signed, "base64url");
  const wanted = signature(body, key);
  if (given.length !== wanted.length || !timingSafeEqual(given, wanted)) return undefined;
  let parsed: unknown;
  try {
    parsed = JSON.parse(Buffer.from(body, "base64url").toString());
  } catch {
    return undefined;
  }
  if (!isRecord(parsed)) return undefined;
  const { uid, playerId, task, seed, issuedAt, metar, expiresAt } = parsed;
  if (typeof uid !== "string" || typeof task !== "string") return undefined;
  if (![playerId, seed, issuedAt, expiresAt].every(isWhole)) return undefined;
  if (metar !== null && (typeof metar !== "string" || metar.length > MAX_METAR)) return undefined;
  const turn = turnFrom(parsed.turn), board = boardSpotFrom(parsed.board);
  if ((parsed.turn !== undefined && turn === undefined) || (parsed.board !== undefined && board === undefined)) {
    return undefined;
  }
  return {
    uid, playerId: playerId as number, task, seed: seed as number, issuedAt: issuedAt as number,
    metar: metar as string | null, expiresAt: expiresAt as number,
    ...(turn === undefined ? {} : { turn }), ...(board === undefined ? {} : { board }),
  };
}

export function ticketRejection(ticket: Ticket, uid: string, playerId: number, task: string,
  now: number): string | undefined {
  // Player 0: issued before knowing the player
  if (ticket.uid !== uid || (ticket.playerId !== 0 && ticket.playerId !== playerId)) return "player";
  if (ticket.task !== task) return "task";
  if (now >= ticket.expiresAt) return "expired";
  return undefined;
}

export const ticketConditions = (ticket: Ticket) => JSON.stringify({
  metar: ticket.metar, issuedAt: ticket.issuedAt, turn: ticket.turn, board: ticket.board,
});
