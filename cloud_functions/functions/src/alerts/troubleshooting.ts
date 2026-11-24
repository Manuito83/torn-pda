import { onCall } from "firebase-functions/v2/https";
import { logger } from "firebase-functions/v2";
import * as admin from "firebase-admin";
import { hasUsableToken, sendNotificationToUser } from "./notification";

export interface TestOutcome {
    result: "accepted" | "invalid_token" | "no_token" | "error";
    code?: string;
}

export async function sendTest(token: unknown, send = sendNotificationToUser): Promise<TestOutcome> {
    if (!hasUsableToken(token)) return { result: "no_token" };
    try {
        const sent = await send({
            token,
            title: "Test notification",
            body: "This is a test from the server to assess if Torn PDA alerts can reach you",
            icon: "notification_icon",
            color: "#FFFFFF",
            channelId: "Alerts test",
            vibration: "medium",
        });
        return { result: sent ? "accepted" : "invalid_token" };
    } catch (e: any) {
        if (typeof e?.code === "string") return { result: "error", code: e.code };
        return { result: "error", code: e?.message === "FCM timeout" ? "timeout" : "unknown" };
    }
}

export const sendTroubleshootingAutoNotification = onCall({
    region: 'us-east4',
    memory: "512MiB",
    timeoutSeconds: 540
}, async (request) => {

    let outcome: TestOutcome = { result: "error", code: "unknown" };
    let name = "";
    let id = 0;

    try {

        // Get user's faction from Firestore
        const callingUser = await admin
            .firestore()
            .collection("players")
            .doc(request.auth.uid)
            .get();

        const userData = callingUser.data();
        if (!userData) {
            outcome = { result: "no_token" };
            logger.info(`Test notification: no player document for ${request.auth.uid}`);
            return request.data?.detail === true ? outcome : false;
        }
        name = userData.name;
        id = userData.playerId;

        outcome = await sendTest(userData.token);
        logger.info(`Test notification to ${name} [${id}]: ${outcome.result}${outcome.code ? ` (${outcome.code})` : ""}`);
    } catch (e) {
        logger.info(`Test notification error to ${name} [${id}]: ${e}`);
    }

    return request.data?.detail === true ? outcome : outcome.result === "accepted";

});
