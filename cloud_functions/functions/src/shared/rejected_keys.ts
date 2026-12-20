import { createHash } from "crypto";

const rejectedRetryMs = 60 * 60 * 1000;

// Stored instead of the key
export function keyHash(apiKey: string) {
    return createHash("sha256").update(apiKey).digest("hex").slice(0, 16);
}

export function recentRejections(saved: any, now: number): Record<string, number> {
    if (typeof saved !== "object" || saved === null) return {};
    return Object.fromEntries(Object.entries(saved)
        .filter(([, at]) => typeof at === "number" && now - at < rejectedRetryMs)) as Record<string, number>;
}

// Only rejections of keys still around
export function keepRejectedOf(rejected: Record<string, number>, keys: string[]): Record<string, number> {
    const hashes = new Set(keys.map(keyHash));
    return Object.fromEntries(Object.entries(rejected).filter(([hash]) => hashes.has(hash)));
}

export function sameRejected(current: Record<string, number>, saved: any) {
    const sorted = (rejected: any) => JSON.stringify(Object.entries(rejected ?? {}).sort());
    return sorted(current) === sorted(typeof saved === "object" ? saved : {});
}
