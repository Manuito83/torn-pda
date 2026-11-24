import { defineSecret } from "firebase-functions/params";
import { R2Config } from "./r2";

const tornKeySecret = defineSecret("TORN_KEY");
const tornExtraSecret = defineSecret("TORN_API_EXTRA");
const apnsKeySecret = defineSecret("APNS_KEY");
const mapKeySecret = defineSecret("TERRITORY_MAP_KEY");

export const TORN_SECRETS = [tornKeySecret];
export const TORN_EXTRA_SECRETS = [tornExtraSecret];
export const APNS_SECRETS = [apnsKeySecret];
export const MAP_SECRETS = [mapKeySecret];

export interface ApnsKey {
  privateKey: string;
  keyId: string;
  teamId: string;
  bundleId: string;
}

// value() returns "" when undeclared
function read(name: string): string {
  const value = process.env[name];
  if (!value) throw new Error(`${name} is not set, add it to the function's secrets`);
  return value;
}

function readJson(name: string): Record<string, unknown> {
  let parsed: unknown;
  try {
    parsed = JSON.parse(read(name));
  } catch (error) {
    if (error instanceof SyntaxError) throw new Error(`${name} is not valid JSON`);
    throw error;
  }
  if (typeof parsed !== "object" || parsed === null || Array.isArray(parsed)) {
    throw new Error(`${name} is not a JSON object`);
  }
  return parsed as Record<string, unknown>;
}

export const tornKey = (): string => read(tornKeySecret.name);
export const tornExtra = (): string => read(tornExtraSecret.name);
export const apnsKey = (): ApnsKey => readJson(apnsKeySecret.name) as unknown as ApnsKey;
export const territoryMapKey = (): Partial<R2Config> => readJson(mapKeySecret.name) as Partial<R2Config>;
