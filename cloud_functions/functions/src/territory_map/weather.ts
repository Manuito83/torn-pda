import { GZIP, STATE_CACHE, encodeGzip } from "../shared/r2";
import { Upload } from "./publish";
import { MapState } from "./types";

const STATIONS = ["KBPT", "KLCH"];
export const WEATHER_URL = `https://aviationweather.gov/api/data/metar?ids=${STATIONS.join(",")}&format=json&taf=true`;
const WEATHER_EVERY = 10 * 60;
// the scheduler drifts a few seconds
const EARLY = 30;
const FRESH = 90 * 60;
const TIMEOUT_MS = 5000;

export interface WeatherDoc {
  station: string | null;
  metar: string | null;
  observed_at: number | null;
  taf: string | null;
  published_at: number;
}

interface Row {
  icaoId?: unknown;
  obsTime?: unknown;
  rawOb?: unknown;
  rawTaf?: unknown;
}

// Also marks the call
export function weatherDue(state: MapState, now: number): boolean {
  if (now - state.weather_at < WEATHER_EVERY - EARLY) return false;
  state.weather_at = now;
  return true;
}

export function pickWeather(rows: unknown, now: number): WeatherDoc {
  const list: Row[] = Array.isArray(rows) ? rows.filter((r) => r && typeof r === "object") : [];
  let best: { station: string; metar: string; at: number } | null = null;
  for (const r of list) {
    const station = String(r.icaoId);
    if (!STATIONS.includes(station) || typeof r.rawOb !== "string" || typeof r.obsTime !== "number") continue;
    if (now - r.obsTime > FRESH) continue;
    const newer = !best || r.obsTime > best.at ||
      (r.obsTime === best.at && STATIONS.indexOf(station) < STATIONS.indexOf(best.station));
    if (newer) best = { station, metar: r.rawOb, at: r.obsTime };
  }
  const taf = list.find((r) => r.icaoId === STATIONS[0] && typeof r.rawTaf === "string")?.rawTaf as string | undefined;
  return {
    station: best?.station ?? null,
    metar: best?.metar ?? null,
    observed_at: best?.at ?? null,
    taf: taf ?? null,
    published_at: now,
  };
}

export async function fetchWeather(fetcher: typeof fetch, now: number): Promise<WeatherDoc> {
  const response = await fetcher(WEATHER_URL, { signal: AbortSignal.timeout(TIMEOUT_MS) });
  // 204: no report for these stations
  if (response.status === 204) return pickWeather([], now);
  if (!response.ok) throw new Error(`weather HTTP ${response.status}`);
  return pickWeather(await response.json(), now);
}

export const weatherKey = (prefix: string) => `${prefix}weather.json.gz`;

export async function weatherUpload(prefix: string, now: number, fetcher: typeof fetch): Promise<Upload> {
  const doc = await fetchWeather(fetcher, now);
  return { key: weatherKey(prefix), body: encodeGzip(doc), contentType: GZIP, cacheControl: STATE_CACHE };
}
