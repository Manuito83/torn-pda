import { createHash, timingSafeEqual } from "crypto";

export const aDayInMilliseconds = 24 * 60 * 60 * 1000;
export const anHourInMilliseconds = 60 * 60 * 1000;

export function inTime<T>(call: Promise<T>, waitMs: number, timeoutMessage: string): Promise<T> {
  let timer: NodeJS.Timeout;
  const cut = new Promise<never>((_, reject) => {
    timer = setTimeout(() => reject(new Error(timeoutMessage)), waitMs);
  });
  return Promise.race([call, cut]).finally(() => clearTimeout(timer));
}

const digest = (text: string) => createHash("sha256").update(text).digest();

// Constant time, an empty secret never matches
export function secretMatches(given: string | undefined, secret: string): boolean {
  return given !== undefined && secret !== "" && timingSafeEqual(digest(given), digest(secret));
}

// Mirrors DiscreetSchedule.contains
function isInsideSchedule(schedule: any, now: Date): boolean {
  if (!schedule || schedule.enabled !== true) return false;
  const { from, to, offset } = schedule;
  if (![from, to, offset].every((v) => Number.isFinite(v))) return false;

  const utcMinute = now.getUTCHours() * 60 + now.getUTCMinutes();
  const minute = (((utcMinute + offset) % 1440) + 1440) % 1440;
  return from <= to ? minute >= from && minute < to : minute >= from || minute < to;
}

export function isDiscreetNow(user: { discrete: any; discreetSchedule: any }, now: Date = new Date()): boolean {
  return !!user.discrete || isInsideSchedule(user.discreetSchedule, now);
}

export function median(sorted: number[]): number {
  const mid = Math.floor(sorted.length / 2);
  return sorted.length % 2 === 1 ? sorted[mid] : (sorted[mid - 1] + sorted[mid]) / 2;
}
