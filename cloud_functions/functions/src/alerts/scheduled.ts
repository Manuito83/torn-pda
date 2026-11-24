import { onSchedule } from "firebase-functions/v2/scheduler";
import { onRequest, onCall, HttpsError } from "firebase-functions/v2/https";
import { logger } from "firebase-functions/v2";
import * as admin from "firebase-admin";
import { sendNotificationToUser, NotificationParams } from "./notification";
import {
  SUBSCRIBER_QUERIES,
  readCityShopItems,
  readPassInputs,
  readSubscribers,
  sendNotificationForProfile,
  sweepSubscribers,
} from "./pass";
import { functionsOwnPass } from "./sweeper/control";
import { sharedApnsProvider } from "../live_activities/apns";
import { APNS_SECRETS, TORN_EXTRA_SECRETS, TORN_SECRETS } from "../shared/keys";

//****************************//
//*********** iOS ************//
//****************************//
export const checkIOS = onSchedule(
  {
    schedule: "0,3,6,9,12,15,18,21,24,27,30,33,36,39,42,45,48,51,54,57 * * * *",
    region: "us-east4",
    memory: "2GiB",
    timeoutSeconds: 180,
    secrets: [...TORN_SECRETS, ...TORN_EXTRA_SECRETS, ...APNS_SECRETS],
  },
  async () => {
    const { sweep, tracePercent } = await functionsOwnPass("iOS");
    if (!sweep) return;
    const millisAtStart = Date.now();
    const inputs = await readPassInputs();

    // Get the list of subscribers
    const [alertsUsers, ...onlyLaOrWidget] = await Promise.all(
      SUBSCRIBER_QUERIES.filter((query) => query.label === "iOS").map(readSubscribers)
    );

    const subscribers = Array.from(
      new Map(
        [...alertsUsers, ...onlyLaOrWidget.flat()].map((subscriber) => [
          subscriber.uid,
          subscriber,
        ])
      ).values()
    );
    const { blocks } = await sweepSubscribers("iOS", subscribers, { ...inputs, apns: sharedApnsProvider() }, tracePercent);

    const difference = (Date.now() - millisAtStart) / 1000;
    logger.info(
      `Processing ${subscribers.length} iOS users (${alertsUsers.length} with alerts, ${subscribers.length - alertsUsers.length} with LA or widget only). Blocks: ${blocks}. Time: ${difference}s`
    );
  }
);

//****************************//
//******* ANDROID LOW ********//
//****************************//
export const checkAndroidLow = onSchedule(
  {
    schedule: "1,4,7,10,13,16,19,22,25,28,31,34,37,40,43,46,49,52,55,58 * * * *",
    region: "us-east4",
    memory: "1GiB",
    timeoutSeconds: 120,
    secrets: [...TORN_SECRETS, ...TORN_EXTRA_SECRETS],
  },
  async () => {
    const { sweep, tracePercent } = await functionsOwnPass("Android Low");
    if (!sweep) return;
    const millisAtStart = Date.now();
    const inputs = await readPassInputs();

    const subscribers = await readSubscribers(SUBSCRIBER_QUERIES.find((query) => query.label === "Android Low")!);
    const { blocks } = await sweepSubscribers("Android Low", subscribers, inputs, tracePercent);

    const difference = (Date.now() - millisAtStart) / 1000;
    logger.info(
      `Android Low: ${subscribers.length}. Blocks: ${blocks}. Time: ${difference}s`
    );
  }
);

//****************************//
//******* ANDROID HIGH *******//
//****************************//
export const checkAndroidHigh = onSchedule(
  {
    schedule: "2,5,8,11,14,17,20,23,26,29,32,35,38,41,44,47,50,53,56,59 * * * *",
    region: "us-east4",
    memory: "1GiB",
    timeoutSeconds: 120,
    secrets: [...TORN_SECRETS, ...TORN_EXTRA_SECRETS],
  },
  async () => {
    const { sweep, tracePercent } = await functionsOwnPass("Android High");
    if (!sweep) return;
    const millisAtStart = Date.now();
    const inputs = await readPassInputs();

    const subscribers = await readSubscribers(SUBSCRIBER_QUERIES.find((query) => query.label === "Android High")!);
    const { blocks } = await sweepSubscribers("Android High", subscribers, inputs, tracePercent);

    const difference = (Date.now() - millisAtStart) / 1000;
    logger.info(
      `Android High: ${subscribers.length}. Blocks: ${blocks}. Time: ${difference}s`
    );
  }
);

//****************************//
//******* TEST GROUP *********//
//****************************//

/**
 * Runs a full alert check for a specific user
 * Default to Manuito
 */
export const runForUser = onCall(
  {
    region: "us-east4",
    memory: "512MiB",
    timeoutSeconds: 120,
    secrets: [...TORN_SECRETS, ...TORN_EXTRA_SECRETS, ...APNS_SECRETS],
  },
  async (request) => {
    const userName = request.data.userName || "Manuito";

    if (!userName) {
      throw new HttpsError(
        "invalid-argument",
        "No username provided."
      );
    }
    if (!request.auth) {
      throw new HttpsError(
        "unauthenticated",
        "Authentication required."
      );
    }

    logger.info(`Running full alert check for: ${userName}`);
    const millisAtStart = Date.now();

    const { stockMarket, foreignStocks } = await readPassInputs();

    const response = await admin
      .firestore()
      .collection("players")
      .where("active", "==", true)
      .where("name", "==", userName)
      .get();

    const subscribers = response.docs.map((d) => ({ ...d.data(), uid: d.id }));

    if (subscribers.length === 0) {
      const message = `No player found with name: ${userName}`;
      logger.warn(message);
      return { success: false, message: message };
    }

    const cityItems = await readCityShopItems(subscribers);
    let blocks = 0;
    const apns = sharedApnsProvider();
    for (const subscriber of subscribers) {
      const result = await sendNotificationForProfile(
        subscriber,
        foreignStocks,
        stockMarket,
        false,
        cityItems,
        undefined,
        undefined,
        apns
      );
      if (result?.ipBlock) {
        blocks++;
      }
    }

    const millisAfterFinish = Date.now();
    const difference = (millisAfterFinish - millisAtStart) / 1000;
    const successMessage = `Full alert check for '${userName}' completed. Users: ${subscribers.length}. Blocks: ${blocks}. Time: ${difference}s`;
    logger.info(successMessage);

    return { success: true, message: successMessage, blocks: blocks };
  }
);

/**
 * Sends a specific test notification to a user
 * Default to Manuito
 */
export const sendTestNotification = onCall(
  {
    region: "us-east4",
    memory: "512MiB",
    timeoutSeconds: 120,
  },
  async (request) => {
    const userName = request.data.userName || "Manuito";

    if (!userName) {
      throw new HttpsError(
        "invalid-argument",
        "No username provided."
      );
    }
    if (!request.auth) {
      throw new HttpsError(
        "unauthenticated",
        "Authentication required."
      );
    }

    logger.info(
      `Sending hardcoded test notification to ${userName}.`
    );

    const userDoc = await admin
      .firestore()
      .collection("players")
      .where("name", "==", userName)
      .get();
    if (userDoc.empty) {
      throw new HttpsError(
        "not-found",
        `User '${userName}' not found.`
      );
    }
    const subscriber = userDoc.docs[0].data();
    const token = subscriber.token;
    const vibration = subscriber.vibration || "";

    if (!token || token === "windows") {
      throw new HttpsError(
        "failed-precondition",
        `User '${userName}' has no valid FCM token.`
      );
    }

    const defaultTestParams: NotificationParams = {
      token: token,
      title: "Test title",
      body: "Test body",
      icon: "notification_energy",
      color: "#00FF00",
      channelId: "Alerts energy",
      vibration: vibration,
      sound: "aircraft_seatbelt.aiff",
    };

    try {
      await sendNotificationToUser(defaultTestParams);
      logger.info(
        `Successfully sent hardcoded test notification to ${userName}.`
      );
      return { success: true, message: `Test notification sent.` };
    } catch (error: any) {
      logger.error(
        `Failed to send test notification to ${userName}:`,
        error
      );
      throw new HttpsError(
        "internal",
        `Failed to send notification: ${error.message}`
      );
    }
  }
);

export const sendMassNotification = onRequest(
  {
    region: "us-east4",
    memory: "1GiB",
    timeoutSeconds: 540,
  },
  async (_request, response) => {

    // --- WARNING CONFIG ---
    const IS_ACTIVE = false;   // FALSE is SECURED
    const IS_TEST_MODE = true; // TRUE is TEST MODE (only sends to TEST_USER_NAME - active neeeds to be true anyway)
    const TEST_USER_NAME = "Manuito";
    // ---------------------------------

    if (!IS_ACTIVE) {
      response
        .status(403)
        .json({ success: false, message: "Inactive function!" });
      return;
    }

    const notificationContent = {
      title: "TORN PDA INFO - Profile Bug 🐞",
      body:
        "As some of you have let us know, there's a bug in several sections of the Profile page in the app. " +
        "We are fully aware and working on it. There's more information in the Torn PDA official forum thread if you are interested.",
      icon: "notification_icon",
      color: "#00FF00",
      channelId: "Alerts information",
      sound: "aircraft_seatbelt.aiff",
    };

    logger.info(
      `Starting mass notification. Test Mode: ${IS_TEST_MODE}`
    );

    try {
      let playersSnapshot;
      if (IS_TEST_MODE) {
        playersSnapshot = await admin
          .firestore()
          .collection("players")
          .where("name", "==", TEST_USER_NAME)
          .where("active", "==", true)
          .get();
      } else {
        playersSnapshot = await admin
          .firestore()
          .collection("players")
          .where("active", "==", true)
          .get();
      }

      const allTokens: string[] = [];
      for (const doc of playersSnapshot.docs) {
        const token = doc.data().token;
        if (
          token &&
          typeof token === "string" &&
          token.length > 10 &&
          token !== "windows"
        ) {
          allTokens.push(token);
        }
      }

      if (allTokens.length === 0) {
        response
          .status(200)
          .json({ success: true, message: "No valid tokens found." });
        return;
      }

      const chunkSize = 1000;
      const totalChunks = Math.ceil(allTokens.length / chunkSize);

      logger.info(
        `Found ${allTokens.length} tokens. Will be processed in ${totalChunks} chunks of ${chunkSize}.`
      );

      let failedCount = 0;
      let tokenNotFoundCount = 0;

      for (let i = 0; i < allTokens.length; i += chunkSize) {
        const currentChunkNumber = i / chunkSize + 1;
        const chunk = allTokens.slice(i, i + chunkSize);

        const promises = chunk.map((token) => {
          const payload: admin.messaging.Message = {
            token: token,
            notification: {
              title: notificationContent.title,
              body: notificationContent.body,
            },
            android: {
              priority: "high",
              notification: {
                channelId: notificationContent.channelId,
                color: notificationContent.color,
                icon: notificationContent.icon,
                sound: "default",
              },
            },
            apns: {
              headers: { "apns-priority": "10" },
              payload: {
                aps: { sound: notificationContent.sound, badge: 1 },
              },
            },
          };

          return admin
            .messaging()
            .send(payload)
            .then(() => ({ success: true }))
            .catch((error) => ({ success: false, error: error }));
        });

        const results = await Promise.all(promises);

        for (const result of results) {
          if (!result.success) {
            failedCount++;
            if (
              "error" in result &&
              result.error &&
              result.error
                .toString()
                .includes("Requested entity was not found")
            ) {
              tokenNotFoundCount++;
            }
          }
        }

        logger.info(
          `Processed chunk ${currentChunkNumber}/${totalChunks}. Total failures so far: ${failedCount}`
        );

        if (i + chunkSize < allTokens.length) {
          await new Promise((resolve) => setTimeout(resolve, 1000));
        }
      }

      const sentCount = allTokens.length - failedCount;
      const finalMessage = `Mass notification completed. Total Sent: ${sentCount}, Total Failed: ${failedCount} (of which ${tokenNotFoundCount} were invalid tokens).`;
      logger.info(finalMessage);
      response.status(200).json({ success: true, message: finalMessage });

    } catch (error) {
      logger.error("A critical error occurred:", error);
      response
        .status(500)
        .json({
          success: false,
          message: "An internal server error occurred.",
        });
    }

  }
);