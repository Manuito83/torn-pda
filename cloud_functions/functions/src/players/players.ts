import { onDocumentCreated, onDocumentDeleted, onDocumentUpdated } from "firebase-functions/v2/firestore";
import { onCall, HttpsError } from "firebase-functions/v2/https";
import * as admin from "firebase-admin";
import { RECIPIENT_FACTION_FIELD, verifyAfterWrite } from "./verified_players";
import { pauseOversized } from "./player_docs";
import { TORN_EXTRA_SECRETS } from "../shared/keys";
import { HEADLINES_FACTIONS_PATH, HEADLINES_FIELD } from "../faction/headlines";

export const onPlayerAdded = onDocumentCreated(
  {
    document: "players/{uid}",
    region: "us-east4",
    memory: "512MiB",
    timeoutSeconds: 60,
    secrets: TORN_EXTRA_SECRETS,
  },
  async (event) => {
    const promises: Promise<any>[] = [];
    const beforeStat = event.data?.data();

    if (!beforeStat) {
      console.log("Document had no data. Exiting.");
      return;
    }

    promises.push(manageStats("totalUsers", 1));

    if (beforeStat?.platform === "ios") {
      promises.push(manageStats("ios", 1));
    }

    if (beforeStat?.platform === "android") {
      promises.push(manageStats("android", 1));
    }

    if (beforeStat.la_travel_push_token) {
      promises.push(manageStats("la_travel_enabled", 1));
    }

    if (beforeStat.la_racing_push_token) {
      promises.push(manageStats("la_racing_enabled", 1));
    }

    promises.push(deactivateOtherDocsWithToken(event.params.uid, beforeStat.token, beforeStat.playerId));

    promises.push(pauseOversized(event.params.uid, beforeStat));

    promises.push(
      verifyAfterWrite(event.params.uid, {}, beforeStat)
        .catch((e) => console.warn(`Failed to verify ${event.params.uid}: ${e}`))
    );

    await Promise.all(promises);
  }
);

export const onPlayerDeleted = onDocumentDeleted(
  {
    document: "players/{uid}",
    region: "us-east4",
    memory: "512MiB",
    timeoutSeconds: 60,
  },
  async (event) => {
    const promises: Promise<any>[] = [];
    const beforeStat = event.data?.data();

    if (!beforeStat) {
      console.log("Document had no data. Exiting.");
      return;
    }

    promises.push(manageStats("totalUsers", -1));

    if (beforeStat.active) {
      promises.push(manageStats("activeUsers", -1));
    }

    if (beforeStat.alertsEnabled) {
      promises.push(manageStats("alertsEnabled", -1));
    }

    if (beforeStat.energyNotification) {
      promises.push(manageStats("energyNotification", -1));
    }

    if (beforeStat.nerveNotification) {
      promises.push(manageStats("nerveNotification", -1));
    }

    if (beforeStat.lifeNotification) {
      promises.push(manageStats("lifeNotification", -1));
    }

    if (beforeStat.travelNotification) {
      promises.push(manageStats("travelNotification", -1));
    }

    if (beforeStat.foreignRestockNotification) {
      promises.push(manageStats("foreignRestockNotification", -1));
    }

    if (beforeStat.cityShopRestockNotification) {
      promises.push(manageStats("cityShopRestockNotification", -1));
    }

    if (beforeStat.hospitalNotification) {
      promises.push(manageStats("hospitalNotification", -1));
    }

    if (beforeStat.drugsNotification) {
      promises.push(manageStats("drugsNotification", -1));
    }

    if (beforeStat.medicalNotification) {
      promises.push(manageStats("medicalNotification", -1));
    }

    if (beforeStat.boosterNotification) {
      promises.push(manageStats("boosterNotification", -1));
    }

    if (beforeStat.racingNotification) {
      promises.push(manageStats("racingNotification", -1));
    }

    if (beforeStat.messagesNotification) {
      promises.push(manageStats("messagesNotification", -1));
    }

    if (beforeStat.eventsNotification) {
      promises.push(manageStats("eventsNotification", -1));
    }

    if (beforeStat.refillsNotification) {
      promises.push(manageStats("refillsNotification", -1));
    }

    if (beforeStat.stockMarketNotification) {
      promises.push(manageStats("stockMarketNotification", -1));
    }

    if (beforeStat.factionAssistMessage) {
      promises.push(manageStats("factionAssistMessage", -1));
    }

    if (beforeStat.retalsNotification) {
      promises.push(manageStats("retalsNotification", -1));
    }

    if (beforeStat[HEADLINES_FIELD]) {
      promises.push(manageStats(HEADLINES_FIELD, -1));
    }

    if (beforeStat.forumsSubscriptionsNotification) {
      promises.push(manageStats("forumsSubscriptionsNotification", -1));
    }

    if (beforeStat.workStatsNotification) {
      promises.push(manageStats("workStatsNotification", -1));
    }

    if (beforeStat.la_travel_push_token) {
      promises.push(manageStats("la_travel_enabled", -1));
    }

    if (beforeStat.la_racing_push_token) {
      promises.push(manageStats("la_racing_enabled", -1));
    }

    if (beforeStat.platform === "android") {
      promises.push(manageStats("android", -1));
    }

    if (beforeStat.platform === "ios") {
      promises.push(manageStats("ios", -1));
    }

    await Promise.all(promises);

  });

export const onPlayerUpdated = onDocumentUpdated({
  document: "players/{uid}",
  region: 'us-east4',
  memory: "512MiB",
  timeoutSeconds: 540,
  secrets: TORN_EXTRA_SECRETS,
}, async (event) => {
  const promises: Promise<any>[] = [];
  const beforeStat = event.data?.before?.data();
  const afterStat = event.data?.after?.data();

  if (!beforeStat || !afterStat) {
    console.log("Document had no data. Exiting.");
    return;
  }

  if (beforeStat.active !== afterStat.active)
    promises.push(manageStats("activeUsers", afterStat.active ? 1 : -1));

  if (afterStat.active !== false && (beforeStat.token !== afterStat.token || beforeStat.active !== afterStat.active))
    promises.push(deactivateOtherDocsWithToken(event.params.uid, afterStat.token, afterStat.playerId));

  promises.push(pauseOversized(event.params.uid, afterStat));

  promises.push(
    verifyAfterWrite(event.params.uid, beforeStat, afterStat)
      .catch((e) => console.warn(`Failed to verify ${event.params.uid}: ${e}`))
  );

  if (beforeStat.alertsEnabled !== afterStat.alertsEnabled)
    promises.push(
      manageStats("alertsEnabled", afterStat.alertsEnabled ? 1 : -1)
    );

  if (beforeStat.energyNotification !== afterStat.energyNotification)
    promises.push(
      manageStats("energyNotification", afterStat.energyNotification ? 1 : -1
      )
    );

  if (beforeStat.nerveNotification !== afterStat.nerveNotification)
    promises.push(
      manageStats("nerveNotification", afterStat.nerveNotification ? 1 : -1
      )
    );

  if (beforeStat.lifeNotification !== afterStat.lifeNotification)
    promises.push(
      manageStats("lifeNotification", afterStat.lifeNotification ? 1 : -1
      )
    );

  if (beforeStat.travelNotification !== afterStat.travelNotification)
    promises.push(
      manageStats("travelNotification", afterStat.travelNotification ? 1 : -1
      )
    );

  if (beforeStat.foreignRestockNotification !== afterStat.foreignRestockNotification)
    promises.push(
      manageStats("foreignRestockNotification", afterStat.foreignRestockNotification ? 1 : -1
      )
    );

  if (beforeStat.cityShopRestockNotification !== afterStat.cityShopRestockNotification)
    promises.push(
      manageStats("cityShopRestockNotification", afterStat.cityShopRestockNotification ? 1 : -1
      )
    );

  if (beforeStat.hospitalNotification !== afterStat.hospitalNotification)
    promises.push(
      manageStats("hospitalNotification", afterStat.hospitalNotification ? 1 : -1
      )
    );

  if (beforeStat.drugsNotification !== afterStat.drugsNotification)
    promises.push(
      manageStats("drugsNotification", afterStat.drugsNotification ? 1 : -1
      )
    );

  if (beforeStat.medicalNotification !== afterStat.medicalNotification)
    promises.push(
      manageStats("medicalNotification", afterStat.medicalNotification ? 1 : -1
      )
    );

  if (beforeStat.boosterNotification !== afterStat.boosterNotification)
    promises.push(
      manageStats("boosterNotification", afterStat.boosterNotification ? 1 : -1
      )
    );

  if (beforeStat.racingNotification !== afterStat.racingNotification)
    promises.push(
      manageStats("racingNotification", afterStat.racingNotification ? 1 : -1
      )
    );

  if (beforeStat.messagesNotification !== afterStat.messagesNotification)
    promises.push(
      manageStats("messagesNotification", afterStat.messagesNotification ? 1 : -1
      )
    );

  if (beforeStat.eventsNotification !== afterStat.eventsNotification)
    promises.push(
      manageStats("eventsNotification", afterStat.eventsNotification ? 1 : -1
      )
    );

  if (beforeStat.refillsNotification !== afterStat.refillsNotification)
    promises.push(
      manageStats("refillsNotification", afterStat.refillsNotification ? 1 : -1
      )
    );

  if (beforeStat.stockMarketNotification !== afterStat.stockMarketNotification)
    promises.push(
      manageStats("stockMarketNotification", afterStat.stockMarketNotification ? 1 : -1
      )
    );

  if (beforeStat.factionAssistMessage !== afterStat.factionAssistMessage)
    promises.push(
      manageStats("factionAssistMessage", afterStat.factionAssistMessage ? 1 : -1
      )
    );

  if (beforeStat.retalsNotification !== afterStat.retalsNotification)
    promises.push(
      manageStats("retalsNotification", afterStat.retalsNotification ? 1 : -1
      )
    );

  if (!!beforeStat[HEADLINES_FIELD] !== !!afterStat[HEADLINES_FIELD])
    promises.push(manageStats(HEADLINES_FIELD, afterStat[HEADLINES_FIELD] ? 1 : -1));

  if (beforeStat.forumsSubscriptionsNotification !== afterStat.forumsSubscriptionsNotification)
    promises.push(
      manageStats("forumsSubscriptionsNotification", afterStat.forumsSubscriptionsNotification ? 1 : -1
      )
    );

  if (beforeStat.workStatsNotification !== afterStat.workStatsNotification)
    promises.push(
      manageStats("workStatsNotification", afterStat.workStatsNotification ? 1 : -1
      )
    );

  const wasLaEnabled = beforeStat.la_travel_push_token ? true : false;
  const isLaEnabled = afterStat.la_travel_push_token ? true : false;
  if (wasLaEnabled !== isLaEnabled) {
    promises.push(
      manageStats("la_travel_enabled", isLaEnabled ? 1 : -1)
    );
  }

  const wasRacingLaEnabled = beforeStat.la_racing_push_token ? true : false;
  const isRacingLaEnabled = afterStat.la_racing_push_token ? true : false;
  if (wasRacingLaEnabled !== isRacingLaEnabled) {
    promises.push(
      manageStats("la_racing_enabled", isRacingLaEnabled ? 1 : -1)
    );
  }

  if (
    !afterStat.energyNotification &&
    !afterStat.nerveNotification &&
    !afterStat.lifeNotification &&
    !afterStat.travelNotification &&
    !afterStat.foreignRestockNotification &&
    !afterStat.cityShopRestockNotification &&
    !afterStat.hospitalNotification &&
    !afterStat.drugsNotification &&
    !afterStat.medicalNotification &&
    !afterStat.boosterNotification &&
    !afterStat.racingNotification &&
    !afterStat.messagesNotification &&
    !afterStat.eventsNotification &&
    !afterStat.refillsNotification &&
    !afterStat.stockMarketNotification &&
    !afterStat.forumsSubscriptionsNotification &&
    !afterStat.workStatsNotification &&
    // NOTE: do NOT include here notifications that are outside of the main notification loop
    // (e.g. retals, assists, loot), as they don't take into account the "alertsEnabled", but just their own parameter
    // Adding them here would cause unnecessary reads for people with "alertsEnabled" if no other specific alerts are active
    afterStat.alertsEnabled
  )
    promises.push(
      admin
        .firestore()
        .collection("players")
        .doc(event.params.uid)
        .update({
          alertsEnabled: false,
        })
    );

  if (
    (afterStat.energyNotification
      || afterStat.nerveNotification
      || afterStat.lifeNotification
      || afterStat.travelNotification
      || afterStat.foreignRestockNotification
      || afterStat.cityShopRestockNotification
      || afterStat.hospitalNotification
      || afterStat.drugsNotification
      || afterStat.medicalNotification
      || afterStat.boosterNotification
      || afterStat.racingNotification
      || afterStat.messagesNotification
      || afterStat.eventsNotification
      || afterStat.refillsNotification
      || afterStat.stockMarketNotification
      || afterStat.forumsSubscriptionsNotification
      || afterStat.workStatsNotification
      // NOTE: do NOT include here notifications that are outside of the main notification loop
      // (e.g. retals, assists, loot), as they don't take into account the "alertsEnabled", but just their own parameter
      // Adding them here would cause unnecessary reads for people with "alertsEnabled" if no other specific alerts are active
    )
    && !afterStat.alertsEnabled
  ) {
    promises.push(
      admin
        .firestore()
        .collection("players")
        .doc(event.params.uid)
        .update({
          alertsEnabled: true,
        })
    );
  }

  const retalsFaction = afterStat[RECIPIENT_FACTION_FIELD];
  if (afterStat.retalsNotification && Number.isSafeInteger(retalsFaction) && retalsFaction > 0) {
    const firebaseAdmin = require("firebase-admin");
    const db = firebaseAdmin.database();
    db.ref(`retals/factions/${retalsFaction}`).once("value", (snapshot: admin.database.DataSnapshot) => {
      if (!snapshot.exists()) {
        db.ref(`retals/factions/${retalsFaction}`).set("");
      }
    });
  }

  const headlinesFaction = afterStat[RECIPIENT_FACTION_FIELD];
  if (afterStat[HEADLINES_FIELD] === true && afterStat.active !== false &&
    Number.isSafeInteger(headlinesFaction) && headlinesFaction > 0 &&
    (beforeStat[HEADLINES_FIELD] !== true || beforeStat.active === false ||
      beforeStat[RECIPIENT_FACTION_FIELD] !== headlinesFaction)) {
    // Also lets the job retry keys now
    promises.push(admin.database().ref(`${HEADLINES_FACTIONS_PATH}/${headlinesFaction}/retryAt`).set(0));
  }

  await Promise.all(promises);
});

async function deactivateOtherDocsWithToken(uid: string, token: any, playerId: any) {
  if (typeof token !== "string" || !token || token === "windows" || token === "error") return;
  if (!playerId) return;
  try {
    const snapshot = await admin.firestore().collection("players").where("token", "==", token)
      .select("active", "playerId").get();
    const stale = snapshot.docs.filter(
      (doc) => doc.id !== uid && doc.get("active") === true && doc.get("playerId") === playerId
    );
    if (stale.length === 0) return;
    const batch = admin.firestore().batch();
    stale.forEach((doc) => batch.update(doc.ref, { active: false }));
    await batch.commit();
    console.log(`Deactivated ${stale.length} duplicate doc(s) sharing the token of ${uid}`);
  } catch (e) {
    console.warn(`Failed to deactivate duplicate token docs for ${uid}: ${e}`);
  }
}

async function manageStats(statName: string, changeInValue: number) {
  const totalUserRef = admin.database().ref().child("stats").child(statName);

  await totalUserRef.transaction((current: number | null) => (current || 0) + changeInValue);
}

// Fields the app copies on session recovery
const RECOVERY_FIELDS: readonly string[] = [
  "platform",
  "restockActiveAlerts",
  "restockInstantAlerts",
  "cityShopActiveAlerts",
  "discrete",
  "vibration",
  "travelNotification",
  "travelStocksInNotification",
  "foreignRestockNotification",
  "foreignRestockNotificationOnlyCurrentCountry",
  "foreignRestockNotificationOnlyLanded",
  "foreignRestockNotificationSellout",
  "cityShopRestockNotification",
  "cityShopOnlyConfirmed",
  "cityShopOnlyInTorn",
  "cityShopHoursEnabled",
  "cityShopHoursFrom",
  "cityShopHoursTo",
  "abroadStayNotification",
  "abroadStayIntervals",
  "abroadStayIncludeHospital",
  "energyNotification",
  "nerveNotification",
  "lifeNotification",
  "hospitalNotification",
  "drugsNotification",
  "medicalNotification",
  "boosterNotification",
  "racingNotification",
  "messagesNotification",
  "eventsNotification",
  "eventsFilter",
  "refillsNotification",
  "refillsTime",
  "refillsRequested",
  "stockMarketNotification",
  "stockMarketShares",
  "factionAssistMessage",
  "retalsNotification",
  "retalsNotificationHost",
  "retalsNotificationDonor",
  HEADLINES_FIELD,
  "forumsSubscriptionsNotification",
  "lootAlerts",
  "lootRangersNotification",
  "lootAlertAheadSeconds",
  "lootRangersAheadSeconds",
  "workStatsNotification",
  "workStatsManualLaborTarget",
  "workStatsIntelligenceTarget",
  "workStatsEnduranceTarget",
];

export const lookupPlayerByApiKey = onCall({
  region: "us-east4",
  memory: "256MiB",
  timeoutSeconds: 30,
}, async (request) => {
  const { apiKey, currentUid, platform: requestedPlatform } = request.data || {};

  if (!request.auth) {
    throw new HttpsError("unauthenticated", "Auth required");
  }

  if (!apiKey || typeof apiKey !== "string" || apiKey.length === 0) {
    throw new HttpsError("invalid-argument", "apiKey is required");
  }

  if (!currentUid || typeof currentUid !== "string" || currentUid.length === 0) {
    throw new HttpsError("invalid-argument", "currentUid is required");
  }

  if (request.auth.uid !== currentUid) {
    throw new HttpsError("permission-denied", "UID mismatch");
  }

  const db = admin.firestore();
  const currentSnap = await db.collection("players").doc(currentUid).get();

  if (!currentSnap.exists) {
    throw new HttpsError("not-found", "Current user doc not found");
  }

  const storedApiKey = currentSnap.get("apiKey");
  if (storedApiKey !== apiKey) {
    throw new HttpsError("permission-denied", "API key does not match current user doc");
  }

  const query = await db
    .collection("players")
    .where("apiKey", "==", apiKey)
    .orderBy("lastActive", "desc")
    .limit(5)
    .get();

  if (query.empty) {
    return { uid: null, data: null };
  }

  // Pick the most recent doc that is NOT the current UID
  // Prefer same-platform matches only when the caller specifies the platform explicitly
  const requestedPlatformValue = (requestedPlatform || "").toString();

  const samePlatform = requestedPlatformValue.length === 0
    ? undefined
    : query.docs.find(
      (d) => d.id !== currentUid && (d.get("platform") || "").toString() === requestedPlatformValue,
    );

  const anyOther = samePlatform ?? query.docs.find((d) => d.id !== currentUid);

  if (!anyOther) {
    return { uid: null, data: null };
  }

  const source = anyOther.data();
  const data: Record<string, unknown> = {};
  for (const field of RECOVERY_FIELDS) {
    if (field in source) data[field] = source[field];
  }

  return { uid: anyOther.id, data };
});