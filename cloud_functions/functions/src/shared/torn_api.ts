import { ForumsApiResponse } from '../forums/types';
import { tornExtra } from './keys';

export const INVALID_KEY_ERRORS = [2, 10, 13, 16, 18];
export const TOO_MANY_REQUESTS = 5;

export function tornUrl(url: string, extra: string = tornExtra()): string {
  if (!extra) return url;
  return `${url}${url.includes("?") ? "&" : "?"}${extra}`;
}

export function isApiKey(apiKey: unknown): apiKey is string {
  return typeof apiKey === "string" && apiKey !== "";
}

export function tornV2Headers(apiKey: string, more: Record<string, string> = {}): Record<string, string> {
  return { Authorization: `ApiKey ${apiKey}`, "X-Http-Status-Codes": "true", ...more };
}

export function tornErrorIn(text: string): { code: number; error: string } | undefined {
  let error: any;
  try {
    error = JSON.parse(text)?.error;
  } catch {
    return undefined;
  }
  if (typeof error !== "object" || error === null || !Number.isFinite(Number(error.code))) return undefined;
  return { code: Number(error.code), error: String(error.error) };
}

const USER_STATS = "profile,bars,travel,icons,cooldowns,newmessages,newevents,workstats";

export async function getUsersStat(apiKey: string, timeoutMs?: number) {
  return getUserSelections(apiKey, USER_STATS, "PDA-Alerts", timeoutMs);
}

// Comment PDA-Alerts would bring v1's profile
export async function getUsersStatV2(apiKey: string, timeoutMs?: number) {
  return getTornJson(
    `https://api.torn.com/v2/user?selections=${USER_STATS}&striptags=false&comment=PDA-AlertsV2`,
    timeoutMs,
    tornV2Headers(apiKey)
  );
}

export async function getUserSelections(apiKey: string, selections: string, comment: string, timeoutMs?: number) {
  return getTornJson(
    `https://api.torn.com/user/?selections=${selections}&key=${encodeURIComponent(apiKey)}&comment=${comment}`,
    timeoutMs
  );
}

export async function getFactionSelections(factionId: number, selections: string, apiKey: string, comment: string, timeoutMs?: number) {
  return getTornJson(
    `https://api.torn.com/faction/${factionId}?selections=${selections}&key=${encodeURIComponent(apiKey)}&comment=${comment}`,
    timeoutMs
  );
}

export async function getUserBasic(apiKey: string, timeoutMs: number) {
  return getTornJson("https://api.torn.com/v2/user/basic", timeoutMs, tornV2Headers(apiKey));
}

// Other factions' keys get error 7
export async function getFactionHeadlines(factionId: number, apiKey: string, timeoutMs: number) {
  return getTornJson(
    `https://api.torn.com/v2/faction/${factionId}/headlines?striptags=true&comment=PDA-Alerts`,
    timeoutMs,
    tornV2Headers(apiKey)
  );
}

export async function getFactionMembers(factionId: number, apiKey: string, timeoutMs: number) {
  return getTornJson(
    `https://api.torn.com/v2/faction/${factionId}/members?striptags=true&comment=PDA-Alerts`,
    timeoutMs,
    tornV2Headers(apiKey)
  );
}

export async function getTornItem(id: number, apiKey: string, timeoutMs: number) {
  return getTornJson(`https://api.torn.com/v2/torn/${id}/items`, timeoutMs, tornV2Headers(apiKey));
}

async function getTornJson(url: string, timeoutMs?: number, headers?: Record<string, string>) {
  const response = await fetch(tornUrl(url), {
    headers,
    signal: timeoutMs === undefined ? undefined : AbortSignal.timeout(timeoutMs),
  });
  const text = await response.text();
  if (!response.ok) {
    return { error: tornErrorIn(text) ?? { error: `HTTP ${response.status}` } };
  }
  try {
    return JSON.parse(text) as any;
  } catch {
    return { error: { error: "Non-JSON response from API" } };
  }
}

export async function getUsersRefills(apiKey: string, timeoutMs?: number) {
  return getUserSelections(apiKey, "refills", "PDA-Alerts", timeoutMs);
}

export async function getUsersForums(apiKey: string): Promise<ForumsApiResponse> {
  const response = await fetch(tornUrl("https://api.torn.com/v2/user/forumsubscribedthreads"), {
    method: "GET",
    headers: tornV2Headers(apiKey),
  });

  if (!response.ok) {
    const error = tornErrorIn(await response.text());
    if (error) return { error };
    throw new Error(`API request failed with status ${response.status}: ${response.statusText}`);
  }

  return await response.json();
}


export async function checkUserIdKey(apiKey: string, userId: number) {
  const response = await fetch(tornUrl(`https://api.torn.com/user/?selections=profile&key=${apiKey}&comment=PDA-Alerts`));
  const data = await response.json() as any;

  if (data.error) {
    return false;
  }

  if (data.player_id !== userId) {
    return false;
  }

  return true;
}
