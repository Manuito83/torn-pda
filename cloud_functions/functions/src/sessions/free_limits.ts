import { isRecord } from "./badges";

// Optional, never created in production
export const FREE_CONFIG_PATH = "squawk_config/free";

export interface FreeLimits {
  maxTerritories: number;
  maxPlaces: number;
  topRacers: number;
  topRate: number;
  judgedPerDay: number;
  windowSeconds: number;
  clockSlackSeconds: number;
  graceSeconds: number;
  windowsPerTicket: number;
}

export const FREE_LIMITS: Readonly<FreeLimits> = Object.freeze({
  maxTerritories: 430,
  maxPlaces: 4,
  topRacers: 10,
  topRate: 0.25,
  judgedPerDay: 5,
  windowSeconds: 20 * 60,
  clockSlackSeconds: 5,
  graceSeconds: 10 * 60,
  windowsPerTicket: 200,
});

export function freeLimitsFrom(raw: unknown): FreeLimits {
  const limits = { ...FREE_LIMITS };
  if (!isRecord(raw)) return limits;
  for (const key of Object.keys(FREE_LIMITS) as Array<keyof FreeLimits>) {
    const value = raw[key];
    if (typeof value !== "number" || !Number.isFinite(value) || value < 0) continue;
    if (key === "topRate" ? value <= 1 : Number.isSafeInteger(value)) limits[key] = value;
  }
  return limits;
}
