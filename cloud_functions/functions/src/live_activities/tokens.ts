// tokens.ts

import { onCall, HttpsError } from "firebase-functions/v2/https";
import { logger } from "firebase-functions/v2";
import * as admin from "firebase-admin";
import { sendTravelPushToStart, sharedApnsProvider } from "./apns";
import { APNS_SECRETS } from "../shared/keys";

/*
 * Registers a Push-to-Start token for a specific Live Activity type
 */
export const registerPushToStartToken = onCall({
    region: "us-east4",
    memory: "512MiB",
    timeoutSeconds: 540
}, async (request) => {
    // Check for authentication
    if (!request.auth) {
        throw new HttpsError(
            "unauthenticated",
            "The function must be called while authenticated."
        );
    }

    // Validate input data
    const { token, activityType } = request.data;
    if (!token || !activityType || typeof token !== "string" || typeof activityType !== "string") {
        throw new HttpsError(
            "invalid-argument",
            'The function must be called with a "token" and "activityType".'
        );
    }
    if (!["travel", "racing"].includes(activityType)) {
        throw new HttpsError(
            "invalid-argument",
            `Activity type "${activityType}" is not supported.`
        );
    }

    // Update the token in Firestore
    const uid = request.auth.uid;
    const userDocRef = admin.firestore().collection("players").doc(uid);

    try {
        const tokenFieldName = `la_${activityType}_push_token`;
        await userDocRef.update({
            [tokenFieldName]: token,
        });

        logger.info(`Successfully registered token for user ${uid}, field: ${tokenFieldName}`);
        return {
            success: true,
            message: `Token for ${activityType} registered.`,
        };
    } catch (error) {
        logger.error(`Error registering push-to-start token for user ${uid}:`, error);
        throw new HttpsError(
            "internal",
            "Failed to save push-to-start token."
        );
    }
});

export const registerActivityToken = onCall({
    region: "us-east4",
    memory: "512MiB",
    timeoutSeconds: 540
}, async (request) => {
    if (!request.auth) {
        throw new HttpsError(
            "unauthenticated",
            "The function must be called while authenticated."
        );
    }

    const { token, activityType } = request.data;
    if (!activityType || typeof activityType !== "string") {
        throw new HttpsError(
            "invalid-argument",
            'The function must be called with an "activityType".'
        );
    }
    if (token != null && typeof token !== "string") {
        throw new HttpsError(
            "invalid-argument",
            'The optional "token" must be a string or null.'
        );
    }
    if (!["travel", "racing"].includes(activityType)) {
        throw new HttpsError(
            "invalid-argument",
            `Activity type "${activityType}" is not supported.`
        );
    }

    const uid = request.auth.uid;
    const userDocRef = admin.firestore().collection("players").doc(uid);
    const tokenFieldName = `la_${activityType}_activity_push_token`;

    try {
        await userDocRef.update({
            [tokenFieldName]: token ?? admin.firestore.FieldValue.delete(),
        });

        logger.info(`Successfully registered activity token for user ${uid}, field: ${tokenFieldName}`);
        return {
            success: true,
            message: token
                ? `Activity token for ${activityType} registered.`
                : `Activity token for ${activityType} cleared.`,
        };
    } catch (error) {
        logger.error(`Error registering activity token for user ${uid}:`, error);
        throw new HttpsError(
            "internal",
            "Failed to save activity token."
        );
    }
});

/*
 * Sends a test travel push notification for diagnostics.
 */
export const sendTestTravelPushToManuito = onCall({
    region: "us-east4",
    memory: "512MiB",
    timeoutSeconds: 540,
    secrets: APNS_SECRETS,
}, async () => {
    logger.info("--- DEBUG LA TEST ---");

    const apns = sharedApnsProvider();
    if (!apns) return { error: "APNs key unavailable" };
    try {
        const playersRef = admin.firestore().collection("players");
        const snapshot = await playersRef
            .where("name", "==", "Manuito")
            .where("la_travel_push_token", ">", "")
            .get();

        if (snapshot.empty) {
            const message = "No Manuito found with a travel LA token";
            logger.info(message);
            return { error: message };
        }

        const manuitoDocs = snapshot.docs;
        logger.info(`--- DEBUG LA: Found ${manuitoDocs.length} Manuitos with LA enabled ---`);

        const now = Math.floor(Date.now() / 1000);
        const testContentState = {
            currentDestinationDisplayName: "Mexico",
            currentDestinationFlagAsset: "ball_mexico",
            originDisplayName: "Torn",
            originFlagAsset: "ball_torn",
            vehicleAssetName: "plane_right",
            activityStateTitle: "Manuito",
            departureTimeTimestamp: now,
            arrivalTimeTimestamp: now + 600,
            currentServerTimestamp: now,
            earliestReturnTimestamp: now + 60000,
            showProgressBar: true,
            hasArrived: false,
        };

        const promises = manuitoDocs.map(doc => {
            const pushToStartToken = doc.data().la_travel_push_token;
            return sendTravelPushToStart(apns, pushToStartToken, testContentState);
        });

        const results = await Promise.all(promises);
        const successes = results.filter(r => r).length;
        const failures = results.length - successes;

        const responseMessage = `Sent to ${results.length} users. Successes: ${successes}, Failures: ${failures}.`;
        logger.info(responseMessage);
        return { message: responseMessage, successes, failures };

    } catch (error: any) {
        const errorMessage = "An internal error occurred during the test.";
        logger.error("--- DEBUG LA: An unexpected error occurred ---", error);
        return { error: errorMessage };
    }
});