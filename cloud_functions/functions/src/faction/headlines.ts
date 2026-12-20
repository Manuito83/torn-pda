import { stripHtml } from "string-strip-html";
import { INVALID_KEY_ERRORS, isApiKey } from "../shared/torn_api";
import { keyHash } from "../shared/rejected_keys";

export const HEADLINES_FIELD = "factionHeadlinesNotification";
export const HEADLINES_FACTIONS_PATH = "headlines/factions";

export interface Headline {
    id: number;
    headline: string;
    importance: string;
    start_at: number;
    end_at: number;
}

export interface HeadlinesSubscriber {
    apiKey?: unknown;
    lastActive?: unknown;
}

// Undefined when Torn sent no list
export function parseHeadlines(response: any): Headline[] | undefined {
    const list = response?.headlines;
    if (!Array.isArray(list)) return undefined;
    return list
        .filter((h: any) =>
            Number.isSafeInteger(h?.id) && typeof h.headline === "string" &&
            Number.isFinite(h.start_at) && Number.isFinite(h.end_at))
        .map((h: any) => ({ ...h, headline: stripHtml(h.headline).result }))
        .filter((h: Headline) => h.headline !== "");
}

// Undefined means the faction was never checked
export function readSeen(saved: unknown): number[] | undefined {
    if (typeof saved !== "string") return undefined;
    return saved.split(",").map(Number).filter((id) => Number.isSafeInteger(id) && id > 0);
}

export function newUrgentHeadlines(headlines: Headline[], seen: number[] | undefined, nowSec: number) {
    const started = headlines.filter((h) => h.importance === "urgent" && h.start_at <= nowSec);
    const fresh = seen === undefined ? [] : started.filter((h) => nowSec < h.end_at && !seen.includes(h.id));
    return {
        fresh: fresh.sort((a, b) => b.start_at - a.start_at),
        seen: started.map((h) => h.id).sort((a, b) => a - b).join(","),
    };
}

export function isRejectedKey(code: unknown) {
    return code === 7 || INVALID_KEY_ERRORS.includes(code as number);
}

// Most recently active first
export function keyCandidates(subscribers: HeadlinesSubscriber[], rejected: Record<string, number>): string[] {
    const keys = subscribers
        .filter((s): s is { apiKey: string; lastActive?: unknown } => isApiKey(s.apiKey))
        .sort((a, b) => lastActive(b) - lastActive(a))
        .map((s) => s.apiKey)
        .filter((key) => rejected[keyHash(key)] === undefined);
    return [...new Set(keys)];
}

// Pause only when nobody is left untried
export function keyBatch(candidates: string[], maxPerPass: number) {
    return { batch: candidates.slice(0, maxPerPass), lastBatch: candidates.length <= maxPerPass };
}

function lastActive(subscriber: HeadlinesSubscriber) {
    return typeof subscriber.lastActive === "number" ? subscriber.lastActive : 0;
}

export function urgentNotice(fresh: Headline[]) {
    return {
        title: fresh.length === 1 ? "Urgent faction headline" : `${fresh.length} urgent faction headlines`,
        body: fresh.map((h) => h.headline).join("\n"),
    };
}
