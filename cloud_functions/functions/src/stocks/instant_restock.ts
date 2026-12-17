import * as admin from "firebase-admin";
import { NotificationCheckResult, sendForeignRestockNotification } from "../alerts/notification";

const EVENT_TYPES = ["restock", "empty", "new_item", "new_price"];
const MAX_EVENTS = 500;
const MAX_AHEAD_SEC = 300;
const NEW_ITEM_TOPIC = "stocks.new_item";
const NEW_ITEMS_CHANNEL = "Alerts new items";
const NEW_ITEM_TTL_MS = 60 * 60 * 1000;

export interface StockEvent {
  type: string;
  country: string;
  id: number;
  ts: number;
  cost?: number;
  lastEmptyTs?: number;
}

// What the Worker saw, in ms
interface WorkerMark {
  empty: number;
  restock: number;
}

export interface InstantRestock {
  codeName: string;
  ts: number;
  lastEmptyTs: number;
  stock: any;
}

// Null without events, bad ones dropped
export function readStockEvents(body: any, nowSec: number): StockEvent[] | null {
  const events = body?.events;
  if (!Array.isArray(events) || events.length > MAX_EVENTS) return null;
  return events.filter((e) =>
    EVENT_TYPES.includes(e?.type) &&
    typeof e.country === "string" && /^[a-z]{3}$/.test(e.country) &&
    Number.isInteger(e.id) && e.id > 0 &&
    Number.isInteger(e.ts) && e.ts > 0 && e.ts <= nowSec + MAX_AHEAD_SEC &&
    (e.type !== "restock" || (Number.isInteger(e.lastEmptyTs) && e.lastEmptyTs > 0 && e.lastEmptyTs <= e.ts))
  );
}

// Restocks of items fillRestocks already knows
export function instantRestocks(events: StockEvent[], stocks: Record<string, any>): InstantRestock[] {
  const restocks: InstantRestock[] = [];
  for (const event of events) {
    if (event.type !== "restock") continue;
    const stock = Object.values(stocks).find((s) =>
      Number(s?.id) === event.id && String(s.codeName).startsWith(`${event.country}-`)
    );
    if (stock) restocks.push({ codeName: stock.codeName, ts: event.ts, lastEmptyTs: event.lastEmptyTs as number, stock });
  }
  return restocks;
}

// Already sent, or left to the loop
export function skipInstantRestock(restock: InstantRestock, loopMarkMs: number, workerEmptyMs: number): boolean {
  const emptyMs = restock.lastEmptyTs * 1000;
  return restock.ts * 1000 <= loopMarkMs ||
    emptyMs <= workerEmptyMs ||
    (restock.stock.restock || 0) * 1000 > emptyMs;
}

// Loop text, players without a country filter
export function instantRestockAlert(subscriber: any, restocks: InstantRestock[]): NotificationCheckResult {
  if (
    subscriber.active !== true ||
    subscriber.alertsEnabled !== true ||
    subscriber.foreignRestockNotification !== true ||
    subscriber.foreignRestockNotificationOnlyLanded === true ||
    subscriber.foreignRestockNotificationOnlyCurrentCountry === true
  ) {
    return {};
  }

  const loopMarks = subscriber.restockActiveAlerts || {};
  const workerMarks: Record<string, WorkerMark> = { ...subscriber.restockInstantAlerts };
  const items: Record<string, any> = {};
  const marks: Record<string, WorkerMark> = {};
  for (const restock of restocks) {
    const { codeName, ts, lastEmptyTs, stock } = restock;
    if (typeof loopMarks[codeName] !== "number") continue;
    if (skipInstantRestock(restock, loopMarks[codeName], Number(workerMarks[codeName]?.empty) || 0)) continue;
    items[codeName] = { name: stock.name, country: stock.country, restock: ts };
    workerMarks[codeName] = { empty: lastEmptyTs * 1000, restock: ts * 1000 };
    marks[`restockInstantAlerts.${codeName}`] = workerMarks[codeName];
  }

  const result = sendForeignRestockNotification({}, items, { ...subscriber, restockInstantAlerts: {} });
  return result.notification ? { notification: result.notification, firestoreUpdate: marks } : {};
}

export function newItemMessage(
  name: string,
  country: string,
  cost: number | undefined,
  nowMs: number
): admin.messaging.Message {
  const title = "New foreign item!";
  const body = Number.isFinite(cost)
    ? `${name} (${country}) at $${(cost as number).toLocaleString("en-US")}`
    : `${name} (${country})`;
  return {
    topic: NEW_ITEM_TOPIC,
    notification: { title, body },
    android: {
      priority: "high",
      ttl: NEW_ITEM_TTL_MS,
      notification: {
        channelId: NEW_ITEMS_CHANNEL,
        icon: "notification_travel",
        color: "#389500",
        clickAction: "FLUTTER_NOTIFICATION_CLICK",
        sound: "default",
      },
    },
    apns: {
      headers: { "apns-priority": "10", "apns-expiration": String(Math.floor((nowMs + NEW_ITEM_TTL_MS) / 1000)) },
      payload: { aps: { sound: "default" } },
    },
    data: { channelId: NEW_ITEMS_CHANNEL, title, body },
  };
}
