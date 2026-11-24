import { onRequest } from "firebase-functions/v2/https";
import { defineSecret } from "firebase-functions/params";
import { logger } from "firebase-functions/v2";
import * as admin from "firebase-admin";
import { sendNotificationToUser } from "../alerts/notification";
import { secretMatches } from "../shared/helpers";
import { countsLine, mayAct, passEffects } from "../alerts/effects";
import { sendAll } from "../territory_map/fcm";
import { getTornItem } from "../shared/torn_api";
import { APNS_SECRETS, TORN_EXTRA_SECRETS, TORN_SECRETS, tornKey } from "../shared/keys";
import { stockCountryName } from "./foreign_stocks";
import {
  InstantRestock, StockEvent, instantRestockAlert, instantRestocks, newItemMessage, readStockEvents,
} from "./instant_restock";
import { createRestockWidgetPusher } from "./restock_widget_push";

const notifySecret = defineSecret("STOCKS_NOTIFY_SECRET");
const pushRestockWidgets = createRestockWidgetPusher();
// Under the Worker's 5 s
const ITEM_TIMEOUT_MS = 3000;
const CLAIM_MS = 2 * 60 * 1000;

const PLAYER_FIELDS = [
  "active",
  "alertsEnabled",
  "foreignRestockNotification",
  "foreignRestockNotificationOnlyLanded",
  "foreignRestockNotificationOnlyCurrentCountry",
  "token",
  "vibration",
  "discrete",
  "discreetSchedule",
  "widget_push_token",
  "widget_push_bad_token",
  "widget_restocks",
];

// One read per player following each item
async function readFollowers(restocks: InstantRestock[]): Promise<any[]> {
  const players = admin.firestore().collection("players");
  const followers = new Map<string, any>();
  const codeNames = [...new Set(restocks.map((r) => r.codeName))];
  const snapshots = await Promise.all(codeNames.map((codeName) => {
    const loopMark = new admin.firestore.FieldPath("restockActiveAlerts", codeName);
    const workerMark = new admin.firestore.FieldPath("restockInstantAlerts", codeName);
    return players.where(loopMark, ">", 0).select(...PLAYER_FIELDS, loopMark, workerMark).get();
  }));
  for (const doc of snapshots.flatMap((s) => s.docs)) {
    const data = doc.data();
    const known = followers.get(doc.id);
    followers.set(doc.id, {
      ...data,
      uid: doc.id,
      restockActiveAlerts: { ...known?.restockActiveAlerts, ...data.restockActiveAlerts },
      restockInstantAlerts: { ...known?.restockInstantAlerts, ...data.restockInstantAlerts },
    });
  }
  return [...followers.values()];
}

// Each mark back as it was
function undoMarks(subscriber: any, marks: Record<string, any>): Record<string, any> {
  const undo: Record<string, any> = {};
  for (const key of Object.keys(marks)) {
    const before = subscriber.restockInstantAlerts?.[key.slice("restockInstantAlerts.".length)];
    undo[key] = before ?? admin.firestore.FieldValue.delete();
  }
  return undo;
}

// False when sent or still being sent
function claimNewItem(key: string, nowMs: number): Promise<boolean> {
  const doc = admin.firestore().collection("stocks-new-items").doc(key);
  return admin.firestore().runTransaction(async (transaction) => {
    const claim = (await transaction.get(doc)).data();
    if (claim && (claim.done === true || claim.claimedAt > nowMs - CLAIM_MS)) return false;
    transaction.set(doc, { claimedAt: nowMs, done: false });
    return true;
  });
}

async function itemName(id: number): Promise<string | null> {
  try {
    const json: any = await getTornItem(id, tornKey(), ITEM_TIMEOUT_MS);
    const name = json?.items?.find((item: any) => item?.id === id)?.name;
    return typeof name === "string" && name !== "" ? name : null;
  } catch {
    return null;
  }
}

async function sendNewItems(events: StockEvent[]): Promise<number> {
  let sent = 0;
  for (const event of events.filter((e) => e.type === "new_item")) {
    const key = `${event.country}-${event.id}-${event.ts}`;
    if (!(await claimNewItem(key, Date.now()))) continue;
    const claim = admin.firestore().collection("stocks-new-items").doc(key);
    const country = stockCountryName(event.country);
    const name = await itemName(event.id);
    if (!name || !country) {
      logger.warn(`restockNotify: new item ${key} not sent, ${name ? "unknown country" : "no name from Torn"}`);
      await claim.update({ done: true });
      continue;
    }
    const message = newItemMessage(name, country, event.cost, Date.now());
    if ((await sendAll([message], (m) => admin.messaging().sendEach(m), "restockNotify")).sent > 0) {
      await claim.update({ done: true });
      sent++;
    } else {
      await claim.delete();
    }
  }
  return sent;
}

export const restockNotify = onRequest(
  {
    region: "us-east4",
    memory: "512MiB",
    timeoutSeconds: 60,
    secrets: [notifySecret, ...TORN_SECRETS, ...TORN_EXTRA_SECRETS, ...APNS_SECRETS],
  },
  async (request, response) => {
    if (request.method !== "POST") {
      response.status(405).end();
      return;
    }
    const header = request.get("authorization");
    const given = header?.startsWith("Bearer ") ? header.slice("Bearer ".length) : undefined;
    if (!secretMatches(given, notifySecret.value())) {
      response.status(401).end();
      return;
    }
    const events = readStockEvents(request.body, Math.floor(Date.now() / 1000));
    if (!events) {
      response.status(400).end();
      return;
    }

    try {
      const stocks = (await admin.database().ref("stocks/restocks").get()).val() || {};
      const restocks = instantRestocks(events, stocks);
      const followers = restocks.length > 0 ? await readFollowers(restocks) : [];
      const effects = passEffects("functions", true, true);
      let failed = 0;
      const widgetPushes = pushRestockWidgets(restocks, followers, effects);

      await Promise.all(followers.map(async (subscriber) => {
        const result = instantRestockAlert(subscriber, restocks);
        if (!result.notification) return;
        const player = admin.firestore().collection("players").doc(subscriber.uid);
        const mine = { ...effects, uid: subscriber.uid };
        try {
          // Mark before sending
          if (mayAct(mine, "write", "players")) await player.update(result.firestoreUpdate);
        } catch (e) {
          failed++;
          logger.warn(`restockNotify: mark for ${subscriber.uid} failed: ${e}`);
          return;
        }
        if (!mayAct(mine, "send", result.notification.channelId)) return;
        try {
          await sendNotificationToUser(result.notification);
        } catch (e) {
          failed++;
          logger.warn(`restockNotify: send to ${subscriber.uid} failed: ${e}`);
          // The retry sends it again
          await player.update(undoMarks(subscriber, result.firestoreUpdate)).catch((undoError) => {
            logger.warn(`restockNotify: undo for ${subscriber.uid} failed: ${undoError}`);
          });
        }
      }));
      const newItems = await sendNewItems(events);
      const widgets = await widgetPushes;

      const dropped = request.body.events.length - events.length;
      logger.info(`restockNotify: ${events.length} events (${dropped} dropped), ${restocks.length} restocks, ` +
        `${followers.length} read, sent ${countsLine(effects.sends)}, wrote ${countsLine(effects.writes)}, ` +
        `${failed} failed, ${newItems} new item pushes, widgets ${widgets.topics} topics ${widgets.ios} iOS`);
      response.status(failed > 0 ? 500 : 200).json({ restocks: restocks.length, failed });
    } catch (e) {
      logger.error(`restockNotify: ${e}`);
      response.status(500).end();
    }
  }
);
