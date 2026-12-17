import * as admin from "firebase-admin";
import { logger } from "firebase-functions/v2";
import * as apn from "@parse/node-apn";
import { PassEffects, mayAct } from "../alerts/effects";
import { inTime } from "../shared/helpers";
import { sendAll } from "../territory_map/fcm";
import { WidgetPushResult, sendWidgetPush, sharedApnsProvider } from "../live_activities/apns";
import { InstantRestock } from "./instant_restock";

// Under the Worker's 5 s
const PUSH_WAIT_MS = 2500;
const IOS_MIN_GAP_MS = 10 * 60 * 1000;
const ITEM_GAP_MS = 5 * 60 * 1000;
const EVENT_MEMORY_MS = 10 * 60 * 1000;
const TOPIC_TTL_MS = 10 * 60 * 1000;
const GATE_PRUNE_SIZE = 2000;

// The app builds the same name
export function restockWidgetTopic(codeName: string): string {
  return `restock.widget.${codeName.replace(/[^A-Za-z0-9_.~%-]/g, "_")}`;
}

export function restockWidgetMessage(codeName: string, ts: number): admin.messaging.Message {
  return {
    topic: restockWidgetTopic(codeName),
    data: { type: "restock_widget", code_name: codeName, ts: String(ts) },
    android: { priority: "normal", ttl: TOPIC_TTL_MS, collapseKey: "restock_widget" },
  };
}

// iOS followers with the restock widget
export function wantsRestockWidgetPush(subscriber: any, restocks: InstantRestock[]): boolean {
  const token = subscriber.widget_push_token;
  if (subscriber.active === false) return false;
  if (subscriber.widget_restocks !== true || typeof token !== "string" || token === "") return false;
  if (token === subscriber.widget_push_bad_token) return false;
  return restocks.some((r) => Number(subscriber.restockActiveAlerts?.[r.codeName]) > 0);
}

// True once per id inside the window
export function recentGate(windowMs: number): (id: string, nowMs: number) => boolean {
  const last = new Map<string, number>();
  return (id, nowMs) => {
    if (nowMs - (last.get(id) ?? -Infinity) < windowMs) return false;
    last.set(id, nowMs);
    if (last.size > GATE_PRUNE_SIZE) {
      for (const [known, at] of last) if (nowMs - at >= windowMs) last.delete(known);
    }
    return true;
  };
}

export interface RestockWidgetSenders {
  topics: (messages: admin.messaging.Message[]) => Promise<{ sent: number; failed: number }>;
  ios: (apns: apn.Provider, token: string) => Promise<WidgetPushResult>;
  apns: () => apn.Provider | undefined;
  badToken: (uid: string, token: string) => Promise<void>;
}

const realSenders: RestockWidgetSenders = {
  topics: (messages) => sendAll(messages, (m) => admin.messaging().sendEach(m), "restockNotify widget"),
  ios: sendWidgetPush,
  apns: sharedApnsProvider,
  badToken: async (uid, token) => {
    await admin.firestore().collection("players").doc(uid).update({ widget_push_bad_token: token });
  },
};

// Never throws
export function createRestockWidgetPusher(senders: RestockWidgetSenders = realSenders, waitMs = PUSH_WAIT_MS) {
  const eventGate = recentGate(EVENT_MEMORY_MS);
  const itemGate = recentGate(ITEM_GAP_MS);
  const iosGate = recentGate(IOS_MIN_GAP_MS);

  async function run(restocks: InstantRestock[], followers: any[], effects: PassEffects, nowMs: number) {
    const done = { topics: 0, ios: 0 };
    const fresh = new Map<string, InstantRestock>();
    for (const r of restocks) if (eventGate(`${r.codeName}:${r.ts}`, nowMs)) fresh.set(r.codeName, r);
    if (fresh.size === 0) return done;
    const freshList = [...fresh.values()];

    const messages: admin.messaging.Message[] = [];
    for (const [codeName, restock] of fresh) {
      if (!itemGate(codeName, nowMs)) continue;
      if (mayAct(effects, "send", "widget restock topic")) messages.push(restockWidgetMessage(codeName, restock.ts));
    }
    const topicSend = messages.length > 0 ? senders.topics(messages) : Promise.resolve({ sent: 0, failed: 0 });
    const topicDone = topicSend.then(
      (result) => {
        done.topics = result.sent;
      },
      (e) => logger.warn(`restockNotify: widget topics failed: ${e}`),
    );

    const targets = followers.filter((s) => wantsRestockWidgetPush(s, freshList));
    const apns = targets.length > 0 ? senders.apns() : undefined;
    const iosSends = apns ? targets.map(async (subscriber) => {
      if (!iosGate(subscriber.uid, nowMs)) return;
      const mine = { ...effects, uid: subscriber.uid };
      if (!mayAct(mine, "send", "widget restock")) return;
      try {
        const result = await senders.ios(apns, subscriber.widget_push_token);
        if (result === "sent") done.ios++;
        else if (result === "invalid-token" && mayAct(mine, "write", "players")) {
          await senders.badToken(subscriber.uid, subscriber.widget_push_token);
        }
      } catch (e) {
        logger.warn(`restockNotify: widget iOS push failed: ${e}`);
      }
    }) : [];

    await Promise.all([topicDone, ...iosSends]);
    return done;
  }

  return async (restocks: InstantRestock[], followers: any[], effects: PassEffects, nowMs = Date.now()) => {
    try {
      return await inTime(run(restocks, followers, effects, nowMs), waitMs, "widget push timeout");
    } catch (e) {
      logger.warn(`restockNotify: widget push failed: ${e}`);
      return { topics: 0, ios: 0 };
    }
  };
}
