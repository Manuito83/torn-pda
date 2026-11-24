import { createHash } from "crypto";
import { logger } from "firebase-functions/v2";

export interface PassEffects {
  who: "functions" | "sweeper";
  send: boolean;
  write: boolean;
  sends: Record<string, number>;
  writes: Record<string, number>;
  onPlayerUpdate?: (uid: string, updates: Record<string, any>) => void;
  uid?: string;
  tracePercent: number;
  // Sends of the traced player
  sent?: string[];
}

export function passEffects(
  who: "functions" | "sweeper",
  send: boolean,
  write: boolean,
  onPlayerUpdate?: (uid: string, updates: Record<string, any>) => void,
  tracePercent = 0
): PassEffects {
  return { who, send, write, sends: {}, writes: {}, onPlayerUpdate, tracePercent };
}

export function playerHash(uid: string): string {
  return createHash("sha256").update(uid).digest("hex").slice(0, 10);
}

// No effects means the functions: always act
export function mayAct(effects: PassEffects | undefined, kind: "send" | "write", what: string): boolean {
  if (!effects) return true;
  const counts = kind === "send" ? effects.sends : effects.writes;
  counts[what] = (counts[what] ?? 0) + 1;
  if (kind === "send" && effects.uid !== undefined) {
    logger.info(`Alert sent: ${effects.who} ${playerHash(effects.uid)} ${new Date().toISOString()} ${what}`);
    effects.sent?.push(what);
  }
  return effects[kind];
}

export function countsLine(counts: Record<string, number>): string {
  const keys = Object.keys(counts).sort();
  const total = keys.reduce((sum, key) => sum + counts[key], 0);
  return keys.length === 0 ? "0" : `${total} (${keys.map((key) => `${key}: ${counts[key]}`).join(", ")})`;
}

// Torn code, else the error text
export function countTornErrors(errors: any[]): Record<string, number> {
  const counts: Record<string, number> = {};
  for (const error of errors) {
    const key = typeof error?.code === "number" ? String(error.code) : String(error?.error ?? "unknown");
    counts[key] = (counts[key] ?? 0) + 1;
  }
  return counts;
}

export function tornErrorsLine(label: string, counts: Record<string, number>): string {
  const keys = Object.keys(counts).sort((a, b) => {
    const [na, nb] = [Number(a), Number(b)];
    if (Number.isInteger(na) && Number.isInteger(nb)) return na - nb;
    if (Number.isInteger(na) !== Number.isInteger(nb)) return Number.isInteger(na) ? -1 : 1;
    return a.localeCompare(b);
  });
  const total = keys.reduce((sum, key) => sum + counts[key], 0);
  const detail = keys.map((key) => `${key}: ${counts[key]}`).join(", ");
  return `${label} Torn errors: ${total}${total > 0 ? ` (${detail})` : ""}`;
}
