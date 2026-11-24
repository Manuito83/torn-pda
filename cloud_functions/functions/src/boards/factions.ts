import { INVALID_KEY_ERRORS, TOO_MANY_REQUESTS, getFactionSelections } from "../shared/torn_api";
import { aDayInMilliseconds, anHourInMilliseconds } from "../shared/helpers";

export const NAME_TTL_MS = 7 * aDayInMilliseconds;
export const RETRY_MS = anHourInMilliseconds;
export const ASKS_PER_PASS = 10;
const TIMEOUT_MS = 5000;
const NO_SUCH_FACTION = [6, 7];

export interface FactionName {
  name: string;
  tag: string;
  until: number;
}

export type FactionAnswer = { name: string; tag: string } | "gone" | "error" | "stop";
export type FactionLookup = (id: number) => Promise<FactionAnswer>;

export function factionsToAsk(pilots: Map<number, number>, names: Record<string, FactionName>, now: number,
  max = ASKS_PER_PASS): number[] {
  const until = (id: number) => names[id]?.until ?? -Infinity;
  return [...pilots.keys()]
    .filter((id) => id > 0 && until(id) <= now)
    .sort((a, b) => until(a) - until(b) || (pilots.get(b) as number) - (pilots.get(a) as number) || a - b)
    .slice(0, max);
}

export async function refreshFactionNames(pilots: Map<number, number>, names: Record<string, FactionName>,
  lookup: FactionLookup, now: number, hasTime: () => boolean): Promise<boolean> {
  let changed = false;
  for (const id of factionsToAsk(pilots, names, now)) {
    if (!hasTime()) break;
    const answer = await lookup(id);
    if (answer === "stop") break;
    const old = names[id];
    if (answer === "error") names[id] = { name: old?.name ?? "", tag: old?.tag ?? "", until: now + RETRY_MS };
    else if (answer === "gone") names[id] = { name: "", tag: "", until: now + NAME_TTL_MS };
    else names[id] = { ...answer, until: now + NAME_TTL_MS };
    changed = true;
  }
  return changed;
}

export function factionAnswer(data: any): FactionAnswer {
  const code = Number(data?.error?.code);
  if (INVALID_KEY_ERRORS.includes(code) || code === TOO_MANY_REQUESTS) return "stop";
  if (NO_SUCH_FACTION.includes(code)) return "gone";
  if (data?.error !== undefined) return "error";
  if (typeof data?.name !== "string" || data.name === "") return "gone";
  return { name: data.name, tag: typeof data.tag === "string" ? data.tag : "" };
}

export function tornFactionLookup(apiKey: string): FactionLookup {
  return async (id) => {
    try {
      return factionAnswer(await getFactionSelections(id, "basic", apiKey, "PDA-Boards", TIMEOUT_MS));
    } catch {
      return "error";
    }
  };
}
