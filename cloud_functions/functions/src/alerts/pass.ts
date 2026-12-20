import { logger } from "firebase-functions/v2";
import * as admin from "firebase-admin";
import {
  sendEnergyNotification,
  sendNerveNotification,
  sendLifeNotification,
  logTravelArrival,
  sendHospitalNotification,
  sendDrugsNotification,
  sendMedicalNotification,
  sendBoosterNotification,
  sendRacingNotification,
  sendMessagesNotification,
  sendEventsNotification,
  sendForeignRestockNotification,
  sendAbroadStayNotification,
  sendStockMarketNotification,
  sendWorkStatsNotification,
  sendNotificationToUser,
  NotificationParams,
  NotificationCheckResult,
} from "./notification";
import { getUsersStat, getUsersStatV2, tornUrl } from "../shared/torn_api";
import { KeyTracking, readKeyTracking, settleKeyFailures, trackKeyResult } from "../players/key_failures";
import { verifiedUpdate } from "../players/verified_players";
import { sendCityShopRestockNotification } from "../city_shops/city_shops";
import { CityShopItem } from "../city_shops/types";
import { logSharedFlight } from "../territory_map/flights";
import { PassEffects, countTornErrors, countsLine, inPhase, mayAct, passEffects, playerHash } from "./effects";
import { inSample, traceBefore, traceLine } from "./trace";
import { hasFields, statsFromV2 } from "./torn_v2";
import { inTime } from "../shared/helpers";
import { tornKey } from "../shared/keys";
import * as apn from "@parse/node-apn";

import { handleTravelLiveActivity } from "../live_activities/travel";
import { handleRacingLiveActivity } from "../live_activities/racing";
import { isApnsToken } from "../live_activities/apns";
import { WIDGET_FIELDS, handleWidgetPush } from "../widgets/push";
import { Subscriber, readSubscriberDocs } from "./subscriber";

export const TORN_WAIT_MS = 15 * 1000;
const SLOW_PLAYER_MS = 20 * 1000;

export interface PassInputs {
  stockMarket: any;
  foreignStocks: Record<string, any>;
  // Unset skips Live Activity and widget pushes
  apns?: apn.Provider;
  // Unset means no Torn timeout
  tornWaitMs?: number;
}

export interface ProfileResult {
  tornError: any;
  ipBlock: boolean;
}

export interface SweepGroup {
  label: string;
  subscribers: Subscriber[];
}

export type RunCalls = (calls: (() => Promise<void>)[]) => Promise<void>;

export interface PassContext {
  foreignStocks: Record<string, any>;
  stockMarket: any;
  cityItems: Record<string, CityShopItem>;
  apns?: apn.Provider;
  tornWaitMs?: number;
}

export type ProfileCheck = (
  subscriber: Subscriber,
  context: PassContext,
  keyTracking?: KeyTracking,
  effects?: PassEffects
) => Promise<ProfileResult | undefined>;

// Names are the channels of the trace
export interface Channel {
  name: string;
  // Skipped when v2 lacks one of these
  needs: string[];
  on: (subscriber: Subscriber) => unknown;
}

const ALERT_CHECKS: (Channel & {
  check: (userStats: any, subscriber: Subscriber, inputs: PassContext) => NotificationCheckResult;
})[] = [
  { name: "energy", needs: ["energy"], on: (s) => s.energyNotification, check: (u, s) => sendEnergyNotification(u, s) },
  { name: "nerve", needs: ["nerve"], on: (s) => s.nerveNotification, check: (u, s) => sendNerveNotification(u, s) },
  { name: "life", needs: ["life"], on: (s) => s.lifeNotification, check: (u, s) => sendLifeNotification(u, s) },
  { name: "travel", needs: ["travel"], on: (s) => s.travelNotification, check: (u, s) => logTravelArrival(u, s) },
  {
    name: "hospital",
    needs: ["states", "last_action"],
    on: (s) => s.hospitalNotification,
    check: (u, s) => sendHospitalNotification(u, s),
  },
  { name: "drugs", needs: ["cooldowns.drug"], on: (s) => s.drugsNotification, check: (u, s) => sendDrugsNotification(u, s) },
  { name: "medical", needs: ["cooldowns.medical"], on: (s) => s.medicalNotification, check: (u, s) => sendMedicalNotification(u, s) },
  { name: "booster", needs: ["cooldowns.booster"], on: (s) => s.boosterNotification, check: (u, s) => sendBoosterNotification(u, s) },
  { name: "racing", needs: ["icons", "name"], on: (s) => s.racingNotification, check: (u, s) => sendRacingNotification(u, s) },
  { name: "messages", needs: ["messages"], on: (s) => s.messagesNotification, check: (u, s) => sendMessagesNotification(u, s) },
  { name: "events", needs: ["events"], on: (s) => s.eventsNotification, check: (u, s) => sendEventsNotification(u, s) },
  {
    name: "restocks",
    // Without travel its country filter sends nothing
    needs: [],
    on: (s) => s.foreignRestockNotification,
    check: (u, s, i) => sendForeignRestockNotification(u, i.foreignStocks, s),
  },
  {
    name: "abroad stay",
    needs: ["travel", "status"],
    on: (s) => s.abroadStayNotification,
    check: (u, s) => sendAbroadStayNotification(u, s),
  },
  {
    name: "stocks",
    needs: [],
    on: (s) => s.stockMarketNotification,
    check: (_u, s, i) => sendStockMarketNotification(i.stockMarket, s),
  },
  {
    name: "work stats",
    // A missing stat counts as not reached
    needs: [],
    on: (s) => s.workStatsNotification,
    check: (u, s) => sendWorkStatsNotification(u, s),
  },
  {
    name: "city shops",
    needs: ["travel"],
    on: (s) => s.cityShopRestockNotification === true,
    check: (u, s, i) => sendCityShopRestockNotification(i.cityItems, s, Date.now(), u),
  },
];

function wantsWidgetPush(subscriber: Subscriber) {
  return isApnsToken(subscriber.widget_push_token) && subscriber.widget_push_token !== subscriber.widget_push_bad_token;
}

const LIVE_PUSHES: (Channel & {
  push: (userStats: any, subscriber: Subscriber, apns: apn.Provider, effects?: PassEffects) => Promise<unknown>;
})[] = [
  { name: "la travel", needs: ["travel", "status"], on: (s) => s.la_travel_push_token, push: handleTravelLiveActivity },
  { name: "la racing", needs: ["icons", "race_timed"], on: (s) => s.la_racing_push_token, push: handleRacingLiveActivity },
  { name: "widget", needs: WIDGET_FIELDS, on: wantsWidgetPush, push: handleWidgetPush },
];

// Odd keys would break the header
export const fitsHeader = (apiKey: string) => /^\w+$/.test(apiKey);

export function readsV2(subscriber: Subscriber, effects?: Pick<PassEffects, "uid" | "v2Percent">): boolean {
  return effects?.uid !== undefined && inSample(effects.uid, effects.v2Percent) && fitsHeader(subscriber.apiKey);
}

// V2 comes back in the v1 shape
export async function readStats(apiKey: string, fromV2: boolean, waitMs?: number): Promise<any> {
  const answer = await (fromV2 ? getUsersStatV2 : getUsersStat)(apiKey, waitMs).catch((e) => {
    if (e?.name === "TimeoutError") return { error: { error: "Torn timeout" } };
    if (e instanceof TypeError && ["fetch failed", "terminated"].includes(e.message)) {
      return { error: { error: "Torn network" } };
    }
    throw e;
  });
  return fromV2 && !answer.error ? statsFromV2(answer, Math.floor(Date.now() / 1000)) : answer;
}

export type AlertResult = NotificationCheckResult & { name: string };

export function evaluateAlerts(
  userStats: any,
  subscriber: Subscriber,
  inputs: PassContext,
  reliable: (channel: Channel) => boolean
): AlertResult[] {
  const results: AlertResult[] = ALERT_CHECKS.filter((alert) => alert.on(subscriber) && reliable(alert)).map(
    (alert) => ({ name: alert.name, ...alert.check(userStats, subscriber, inputs) })
  );
  results.push({ name: "shared flight", ...logSharedFlight(userStats, subscriber) });
  results.push({ name: "verified", firestoreUpdate: verifiedUpdate(subscriber.uid, subscriber, userStats, Date.now()) });
  return results;
}

const subscribedChannels = (subscriber: Subscriber) =>
  [...ALERT_CHECKS, ...LIVE_PUSHES].filter((channel) => channel.on(subscriber)).map((channel) => channel.name);

export const checkInMain: ProfileCheck = async (subscriber, context, keyTracking, effects) => {
  const startedMs = Date.now();
  const slowest = { phase: "other", ms: 0 };
  effects?.running?.set(subscriber.uid, startedMs);
  try {
    return await sendNotificationForProfile(
      subscriber,
      context.foreignStocks,
      context.stockMarket,
      false,
      context.cityItems,
      keyTracking,
      effects && { ...effects, slowest },
      context.apns,
      context.tornWaitMs
    );
  } finally {
    if (effects?.running?.get(subscriber.uid) === startedMs) effects.running.delete(subscriber.uid);
    const tookMs = Date.now() - startedMs;
    if (tookMs > SLOW_PLAYER_MS) {
      logger.info(`Slow player ${playerHash(subscriber.uid)}: ${(tookMs / 1000).toFixed(1)}s, slowest step ${slowest.phase}`);
    }
  }
};

export interface SubscriberQuery {
  label: "iOS" | "Android Low" | "Android High";
  query: (players: admin.firestore.CollectionReference) => admin.firestore.Query;
  // A failed read only skips these players
  optional?: boolean;
  keep?: (subscriber: Subscriber) => boolean;
}

export const SUBSCRIBER_QUERIES: SubscriberQuery[] = [
  {
    label: "iOS",
    query: (players) => players.where("active", "==", true).where("platform", "==", "ios").where("alertsEnabled", "==", true),
  },
  {
    label: "iOS",
    query: (players) =>
      players
        .where("active", "==", true)
        .where("platform", "==", "ios")
        .where("alertsEnabled", "==", false)
        .where("la_travel_push_token", ">", ""),
  },
  {
    label: "iOS",
    query: (players) =>
      players
        .where("active", "==", true)
        .where("platform", "==", "ios")
        .where("alertsEnabled", "==", false)
        .where("la_racing_push_token", ">", ""),
  },
  {
    label: "iOS",
    query: (players) =>
      players
        .where("active", "==", true)
        .where("platform", "==", "ios")
        .where("alertsEnabled", "==", false)
        .where("widget_push_token", ">", ""),
    optional: true,
    keep: wantsWidgetPush,
  },
  {
    label: "Android Low",
    query: (players) =>
      players.where("active", "==", true).where("alertsEnabled", "==", true).where("platform", "==", "android").where("level", "<", 42),
  },
  {
    label: "Android High",
    query: (players) =>
      players.where("active", "==", true).where("alertsEnabled", "==", true).where("platform", "==", "android").where("level", ">=", 42),
  },
];

export async function getStockMarket(apiKey: string) {
  const response = await fetch(
    tornUrl(`https://api.torn.com/torn/?selections=stocks&key=${apiKey}`)
  );
  if (!response.ok) {
    logger.warn(`Stock market API returned HTTP ${response.status}`);
    return { error: { error: `HTTP ${response.status}` } };
  }
  const text = await response.text();
  try {
    return JSON.parse(text);
  } catch {
    logger.warn(`Stock market API returned non-JSON response (status ${response.status})`);
    return { error: { error: "Non-JSON response from API" } };
  }
}

export async function readPassInputs(): Promise<PassInputs> {
  // Get stock market
  const stockMarket = await getStockMarket(tornKey());

  // Get existing stocks from Realtime DB
  const stocksDB = admin.database().ref("stocks/restocks");
  const foreignStocks: Record<string, any> = {};
  await stocksDB.once("value", function (snapshot: admin.database.DataSnapshot) {
    snapshot.forEach(function (childSnapshot: admin.database.DataSnapshot) {
      foreignStocks[childSnapshot.val().codeName] = childSnapshot.val();
    });
  });
  return { stockMarket, foreignStocks };
}

export async function readSubscribers(query: SubscriberQuery): Promise<Subscriber[]> {
  try {
    const subscribers = await readSubscriberDocs(query.query(admin.firestore().collection("players")));
    return query.keep ? subscribers.filter(query.keep) : subscribers;
  } catch (e) {
    if (!query.optional) throw e;
    logger.warn(`Widget-only users query failed: ${e}`);
    return [];
  }
}

export async function sweepSubscribers(
  label: string,
  subscribers: Subscriber[],
  inputs: PassInputs,
  { tracePercent, v2Percent }: { tracePercent: number; v2Percent: number }
): Promise<{ blocks: number; tornErrors: Record<string, number> }> {
  const effects = passEffects("functions", true, true, undefined, tracePercent, v2Percent);
  const result = await sweepGroups([{ label, subscribers }], { ...inputs, tornWaitMs: TORN_WAIT_MS }, async (calls) => {
    const batchSize = 500;
    for (let i = 0; i < calls.length; i += batchSize) {
      await Promise.all(calls.slice(i, i + batchSize).map((call) => call()));
      logger.info(`${label} Batch ${i / batchSize + 1} of ${Math.ceil(calls.length / batchSize)} processed.`);

      if (i + batchSize < calls.length) {
        await new Promise(resolve => setTimeout(resolve, 1000));
      }
    }
  }, effects);
  const skipped = v2Percent > 0 ? `, v2 skipped ${countsLine(effects.skips)}` : "";
  logger.info(`${label} functions pass: sent ${countsLine(effects.sends)}, wrote ${countsLine(effects.writes)}${skipped}`);
  return result;
}

export async function sweepGroups(
  groups: SweepGroup[],
  inputs: PassInputs,
  run: RunCalls,
  effects?: PassEffects,
  readWaitMs?: number,
  check: ProfileCheck = checkInMain
): Promise<{ blocks: number; tornErrors: Record<string, number> }> {
  const everyone = groups.flatMap((group) => group.subscribers);
  // Hung reads count as failed ones
  const bounded = <T>(read: Promise<T>, fallback: T, what: string): Promise<T> =>
    readWaitMs === undefined
      ? read
      : inTime(read, readWaitMs, `${what} timeout`).catch((e) => {
        logger.warn(`${what} unreadable, skipped this pass: ${e}`);
        return fallback;
      });
  const [cityItems, keyTracking] = await Promise.all([
    bounded(readCityShopItems(everyone), {}, "City shop items"),
    bounded(readKeyTracking(), undefined, "Key failures"),
  ]);
  // Shadow passes leave key marks alone
  const settle = !effects || (effects.send && effects.write);
  let blocks = 0;
  const tornErrors: any[] = [];
  const context: PassContext = {
    foreignStocks: inputs.foreignStocks,
    stockMarket: inputs.stockMarket,
    cityItems,
    apns: inputs.apns,
    tornWaitMs: inputs.tornWaitMs,
  };

  const calls: (() => Promise<void>)[] = [];
  const trackings: [string, KeyTracking | undefined][] = [];
  for (const { label, subscribers } of groups) {
    const tracking: KeyTracking | undefined = keyTracking && {
      ...keyTracking,
      failingSince: settle ? keyTracking.failingSince : new Map<string, number>(),
      rejected: [],
    };
    trackings.push([label, tracking]);
    for (const subscriber of subscribers) {
      calls.push(() =>
        check(subscriber, context, tracking, effects && { ...effects, uid: subscriber.uid }).then(function (result) {
          if (!result) return;
          tornErrors.push(result.tornError);
          if (result.ipBlock) {
            blocks++;
          }
        })
      );
    }
  }
  await run(calls);

  for (const [label, tracking] of trackings) {
    if (!tracking) continue;
    if (settle) {
      await settleKeyFailures(tracking, label);
    } else {
      logger.info(`${label} key failures: shadow, ${tracking.responses} responses, ${tracking.rejected.length} incorrect key`);
    }
  }

  return { blocks, tornErrors: countTornErrors(tornErrors) };
}

export async function readCityShopItems(subscribers: Subscriber[]): Promise<Record<string, CityShopItem>> {
  if (!subscribers.some((s) => s.cityShopRestockNotification === true)) return {};
  try {
    const json = (await admin.firestore().collection("cityshops").doc("items").get()).get("json");
    return typeof json === "string" ? JSON.parse(json) : {};
  } catch (e: any) {
    logger.warn(`CityShops: failed to read items, skipping city shop alerts this pass: ${e.message || e}`);
    return {};
  }
}

export async function sendNotificationForProfile(
  subscriber: Subscriber,
  foreignStocks: any,
  stockMarket: any,
  _forceTest: boolean = false,
  cityItems: Record<string, CityShopItem> = {},
  keyTracking?: KeyTracking,
  effects?: PassEffects,
  apns?: apn.Provider,
  tornWaitMs?: number
): Promise<ProfileResult | undefined> {
  const notificationsToSend: NotificationParams[] = [];
  const firestoreUpdates: { [key: string]: any } = {};
  const allPromises: Promise<any>[] = [];
  const tracing =
    effects?.uid !== undefined && inSample(effects.uid, effects.tracePercent)
      ? { who: effects.who, uid: effects.uid, before: traceBefore(subscriber, subscribedChannels(subscriber)), sent: [] as string[], done: false }
      : undefined;
  if (tracing && effects) effects = { ...effects, sent: tracing.sent };
  let userStats: any;
  let checkedAt = Date.now();
  const fromV2 = readsV2(subscriber, effects);
  const reliable = ({ name, needs }: Channel) => {
    if (!fromV2 || hasFields(userStats, needs)) return true;
    if (effects) effects.skips[name] = (effects.skips[name] ?? 0) + 1;
    return false;
  };
  const trace = (failed = false) => {
    if (!tracing || tracing.done) return;
    tracing.done = true;
    try {
      logger.info(traceLine(tracing.who, tracing.uid, checkedAt, tracing.before, { userStats, failed }, tracing.sent));
    } catch (e) {
      logger.warn(`Alert trace failed: ${e}`);
    }
  };

  try {
    userStats = await inPhase(effects, "torn", readStats(subscriber.apiKey, fromV2, tornWaitMs));
    checkedAt = Date.now();
    effects?.onStats?.(userStats);
    if (keyTracking) {
      allPromises.push(inPhase(effects, "firestore", trackKeyResult(subscriber, userStats, keyTracking)));
    }

    if (!userStats.error) {
      // 1. Live Activities: Call handleTravelLiveActivity (it handles its own RTDB writes)
      // This is a direct async call, independent of other alerts.
      for (const live of LIVE_PUSHES) {
        if (apns && live.on(subscriber) && reliable(live)) allPromises.push(live.push(userStats, subscriber, apns, effects));
      }

      // 2. Prepare an array to collect results conditionally
      const inputs: PassContext = { foreignStocks, stockMarket, cityItems };
      const checkResults = evaluateAlerts(userStats, subscriber, inputs, reliable);

      // 3. Process collected results, both notifications and Firestore updates
      for (const result of checkResults) {
        if (result.notification) {
          notificationsToSend.push(result.notification);
        }
        if (result.firestoreUpdate) {
          Object.assign(firestoreUpdates, result.firestoreUpdate);
        }
      }

      // 4. Perform a single Firestore update for this user
      if (Object.keys(firestoreUpdates).length > 0) {
        allPromises.push(inPhase(effects, "firestore", updatePlayer(subscriber.uid, firestoreUpdates, effects)));
      }

      // 5. Send all collected notifications in parallel
      if (notificationsToSend.length > 0) {
        allPromises.push(
          ...notificationsToSend
            .filter((params) => mayAct(effects, "send", params.channelId))
            .map((params) => inPhase(effects, "fcm", sendNotificationToUser(params)))
        );
      }

      // 6. Wait for all concurrent operations to complete
      await Promise.all(allPromises);
      trace();
    } else {
      await Promise.all(allPromises);
      trace();
      // Return API errors for certain statistics
      return { tornError: userStats.error, ipBlock: userStats.error.error.includes("IP block") };
    }
  } catch (e: any) {
    trace(true);
    logger.warn(`ERROR ALERTS \n${subscriber.uid} \n${e}`);

    // If users uninstall without removing API Key, this error will trigger
    // because the token is not known. In this case, stale the user
    // We allow up to 10 tries (will be reverted by the app later)
    if (e.toString().includes("Requested entity was not found") && mayAct(effects, "write", "players")) {
      if (subscriber.tokenErrors !== undefined) {
        const errors = subscriber.tokenErrors + 1;
        if (errors >= 10) {
          await admin
            .firestore()
            .collection("players")
            .doc(subscriber.uid)
            .update({
              active: false,
              tokenErrors: errors,
            });
          logger.warn(
            `Staled: ${subscriber.name}[${subscriber.playerId}] with UID ${subscriber.uid} after ${errors} token errors`
          );
        } else {
          await admin
            .firestore()
            .collection("players")
            .doc(subscriber.uid)
            .update({
              tokenErrors: errors,
            });
        }
      } else {
        await admin
          .firestore()
          .collection("players")
          .doc(subscriber.uid)
          .update({ tokenErrors: 1 });
      }
    }
  }
  return undefined;
}

async function updatePlayer(uid: string, updates: Record<string, any>, effects?: PassEffects) {
  if (mayAct(effects, "write", "players")) {
    await admin.firestore().collection("players").doc(uid).update(updates);
  }
  effects?.onPlayerUpdate?.(uid, updates);
}
