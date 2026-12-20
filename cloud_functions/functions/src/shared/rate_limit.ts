import * as admin from "firebase-admin";
import { logger } from "firebase-functions/v2";
import { aDayInMilliseconds, inTime } from "./helpers";

const EXPIRE_AFTER_WINDOW_MS = aDayInMilliseconds;
const LIMITS_FRESH_MS = 5 * 60 * 1000;
const LIMITS_WAIT_MS = 2000;
const MAX_LIMIT = 100_000;

let saved: { limits: Record<string, unknown>; readAt: number } = { limits: {}, readAt: 0 };

// Totals have no player
const withoutPlayer = (id: string) => id.endsWith("_total") ? id : id.slice(0, id.lastIndexOf("_") + 1);

export function limitFor(id: string, limits: Record<string, unknown>, fallback: number): number {
    const limit = limits[id] ?? limits[withoutPlayer(id)];
    return Number.isInteger(limit) && (limit as number) > 0 && (limit as number) <= MAX_LIMIT ? limit as number : fallback;
}

async function savedLimits(): Promise<Record<string, unknown>> {
    if (Date.now() - saved.readAt < LIMITS_FRESH_MS) return saved.limits;
    // Other calls use the last ones meanwhile
    saved = { ...saved, readAt: Date.now() };
    try {
        const doc = admin.firestore().collection("server_config").doc("limits").get();
        saved.limits = (await inTime(doc, LIMITS_WAIT_MS, "Firestore timeout")).data() ?? {};
    } catch (e) {
        logger.warn(`Limits not read, keeping the last ones: ${e}`);
    }
    return saved.limits;
}

function expireAt(windowStart: number, windowMs: number) {
    return admin.firestore.Timestamp.fromMillis(windowStart + windowMs + EXPIRE_AFTER_WINDOW_MS);
}

// Window start, undefined when full
export async function takeRateLimitSlot(id: string, defaultLimit: number, windowMs: number): Promise<number | undefined> {
    const limit = limitFor(id, await savedLimits(), defaultLimit);
    const db = admin.firestore();
    const ref = db.collection("rate_limits").doc(id);
    const windowStart = await db.runTransaction(async (transaction) => {
        const now = Date.now();
        const data = (await transaction.get(ref)).data();
        if (data === undefined || now - data.windowStart >= windowMs) {
            transaction.set(ref, { windowStart: now, count: 1, expireAt: expireAt(now, windowMs) });
            return now;
        }
        if (data.count >= limit) {
            return undefined;
        }
        transaction.update(ref, { count: data.count + 1, expireAt: expireAt(data.windowStart, windowMs) });
        return data.windowStart as number;
    });
    // Limits of one are warning marks
    if (windowStart === undefined && defaultLimit > 1) logger.info(`Limit reached: ${withoutPlayer(id)}`);
    return windowStart;
}

export async function returnRateLimitSlot(id: string, windowStart: number, windowMs: number): Promise<void> {
    const db = admin.firestore();
    const ref = db.collection("rate_limits").doc(id);
    await db.runTransaction(async (transaction) => {
        const data = (await transaction.get(ref)).data();
        if (data !== undefined && data.windowStart === windowStart && data.count > 0) {
            transaction.update(ref, { count: data.count - 1, expireAt: expireAt(data.windowStart, windowMs) });
        }
    });
}
