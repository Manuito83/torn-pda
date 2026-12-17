import { logger } from "firebase-functions/v2";
import { gunzipSync } from "zlib";
import { GZIP, R2Files, STATE_CACHE, digest, encodeGzip } from "../shared/r2";

export const CURRENT_FILE_KEY = "stocks/current.json.gz";
// unchanged files are uploaded again this late
const REFRESH_AFTER = 5 * 60;

export interface CurrentItem {
  id: number;
  country: string;
  name: string;
  cost: number;
  quantity: number;
  updated: number;
  restock: number;
  sellout: number;
  source: string;
}

type CurrentFile = {
  format: 1;
  generated_at: number;
  writer: "fill_restocks";
  items: Record<string, CurrentItem>;
};

// YATA or Prometheus stock, country code set
export function currentItem(stock: any, updated: number, source: string, restock: number,
  sellout: number): CurrentItem {
  return {
    id: stock.id, country: stock.country, name: stock.name, cost: stock.cost, quantity: stock.quantity,
    updated, restock, sellout, source: source.toLowerCase(),
  };
}

// Matched by id, names differ
export function missingFrom(newer: any[], older: any[]): any[] {
  const ids = new Set(newer.map((stock) => stock.id));
  return older.filter((stock) => !ids.has(stock.id));
}

// Sorted so equal stock gives equal files
export function buildCurrentFile(items: CurrentItem[], now: number): CurrentFile {
  const byCode = items.map((item): [string, CurrentItem] => [`${item.country}-${item.name}`, item]);
  byCode.sort(([a], [b]) => (a < b ? -1 : a > b ? 1 : 0));
  return { format: 1, generated_at: now, writer: "fill_restocks", items: Object.fromEntries(byCode) };
}

function stored(raw: Buffer): { hash: string; at: number } | null {
  try {
    const doc = JSON.parse(gunzipSync(raw).toString());
    return { hash: digest(doc, STATE_CACHE), at: doc.generated_at };
  } catch {
    return null;
  }
}

// Only when changed or old
export async function publishCurrentFile(r2: R2Files, items: CurrentItem[], now: number): Promise<void> {
  if (!items.length) return;
  const file = buildCurrentFile(items, now);
  try {
    const raw = await r2.get(CURRENT_FILE_KEY);
    const last = raw ? stored(raw) : null;
    if (last && last.hash === digest(file, STATE_CACHE) && now - last.at < REFRESH_AFTER) return;
    await r2.put(CURRENT_FILE_KEY, encodeGzip(file), GZIP, STATE_CACHE);
  } catch (error) {
    logger.error(`fillRestocks: ${CURRENT_FILE_KEY} not published`, error);
  }
}
