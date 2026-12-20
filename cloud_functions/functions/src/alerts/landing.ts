import { onSchedule } from "firebase-functions/v2/scheduler";
import { logger } from "firebase-functions/v2";
import * as admin from "firebase-admin";
import { sendNotificationToUser } from "./notification";
import { PUSH_FIELDS, readPlayers } from "../players/player_docs";
import { isDiscreetNow } from "../shared/helpers";

// Max number of items named in the landing notification before summarizing the rest
const MAX_DESTINATION_STOCKS = 8;

// Stock code names are prefixed with the country code used by the providers
const COUNTRY_CODES: { [destination: string]: string } = {
  "Argentina": "arg",
  "Canada": "can",
  "Cayman Islands": "cay",
  "China": "chi",
  "Hawaii": "haw",
  "Japan": "jap",
  "Mexico": "mex",
  "South Africa": "sou",
  "Switzerland": "swi",
  "UAE": "uae",
  "United Arab Emirates": "uae",
  "UK": "uni",
  "United Kingdom": "uni",
};

/**
 * Lists the items the user has restock alerts for that are in stock at the destination
 * Only the subscribed code names are read, so there is no full snapshot download
 */
async function destinationStocksText(destination: string, userAlerts: any): Promise<string> {
  const countryCode = COUNTRY_CODES[destination];
  if (!countryCode || !userAlerts || typeof userAlerts !== "object") return "";

  const subscribed = Object.keys(userAlerts).filter((codeName) => codeName.startsWith(`${countryCode}-`));
  if (subscribed.length === 0) return "";

  try {
    const firebaseAdmin = require("firebase-admin");
    const db = firebaseAdmin.database();

    const stocks = await Promise.all(
      subscribed.map(async (codeName) => (await db.ref(`stocks/restocks/${codeName}`).get()).val())
    );

    const names = stocks
      .filter((stock) => stock && stock.quantity > 0)
      .sort((a, b) => (b.cost || 0) - (a.cost || 0))
      .map((stock) => stock.name);

    if (names.length === 0) return "";
    if (names.length <= MAX_DESTINATION_STOCKS) return ` In stock: ${names.join(", ")}`;

    const listed = names.slice(0, MAX_DESTINATION_STOCKS).join(", ");
    return ` In stock: ${listed} and ${names.length - MAX_DESTINATION_STOCKS} more`;
  } catch (e) {
    logger.warn(`ERROR TRAVEL STOCKS\n${e}`);
    return "";
  }
}

export const sendTravelNotifications = onSchedule(
  {
    schedule: "*/2 * * * *",
    region: "us-east4",
    memory: "512MiB",
    timeoutSeconds: 120,
  },
  async () => {
    const promises: Promise<any>[] = [];

    try {
      const currentDateInSeconds = Date.now() / 1000;
      // 2 minutes and 20 seconds (120 + 20 = 140)
      // 20 second margin in the worst-case scenario
      const nextTwoMinutes = currentDateInSeconds + 140;

      // Get the list of subscribers
      const query = admin
        .firestore()
        .collection("players")
        .where("active", "==", true)
        .where("travelNotification", "==", true)
        .where("travelTimeNotification", ">", 0)
        .where("travelTimeNotification", "<", nextTwoMinutes);

      const subscribers = await readPlayers(query, [
        ...PUSH_FIELDS, "travelTimeArrival", "travelDestination", "travelStocksInNotification", "restockActiveAlerts",
      ]);
      console.log("Sending travel to: " + subscribers.length + " users");

      for (const thisUser of subscribers) {
        const docId = thisUser.uid;

        try {
          // Skip users without a valid FCM token
          if (!thisUser.token) {
            logger.warn(`Skipping travel notification: missing token for doc ${docId}`);
            // Still reset travelTimeNotification so this user doesn't block future runs
            promises.push(
              admin.firestore().collection("players").doc(docId).update({ travelTimeNotification: 0 })
            );
            continue;
          }

          const minutesRemaining = Math.round((thisUser.travelTimeArrival - currentDateInSeconds) / 60);
          const secondsRemaining = Math.round(thisUser.travelTimeArrival - currentDateInSeconds);

          let landingBody = "";
          if (secondsRemaining <= 0) {
            landingBody = `You have landed in ${thisUser.travelDestination}!`;
          } else if (secondsRemaining > 0 && secondsRemaining <= 60) {
            landingBody = `You are on final approach to ${thisUser.travelDestination}, landing in less than a minute!`;
          } else if (secondsRemaining > 60 && minutesRemaining <= 1) {
            landingBody = `You are descending towards ${thisUser.travelDestination}, landing in one minute!`
          } else {
            landingBody = `You are descending towards ${thisUser.travelDestination}, landing in about ${minutesRemaining} minutes!`
          }

          if (thisUser.travelStocksInNotification === true && !isDiscreetNow(thisUser)) {
            landingBody += await destinationStocksText(thisUser.travelDestination, thisUser.restockActiveAlerts);
          }

          let title = `Approaching ${thisUser.travelDestination}!`;
          let body = landingBody;
          if (isDiscreetNow(thisUser)) {
            title = `T`;
            body = ` `;
          }

          promises.push(
            sendNotificationToUser({
              token: thisUser.token,
              title: title,
              body: body,
              icon: "notification_travel",
              color: "#2196F3",
              channelId: "Alerts travel",
              vibration: thisUser.vibration,
              sound: "aircraft_seatbelt.aiff"
            }).catch((e) => logger.warn(`Travel send failed for ${docId}: ${e}`))
          );

          promises.push(
            admin
              .firestore()
              .collection("players")
              .doc(docId)
              .update({
                travelTimeNotification: 0
              })
          );
        } catch (userError) {
          logger.warn(`Error processing travel for ${docId}: ${userError}`);
        }
      }

      await Promise.all(promises);

    } catch (e) {
      logger.warn(`ERROR TRAVEL SEND\n${e}`);
    }

  }
);  