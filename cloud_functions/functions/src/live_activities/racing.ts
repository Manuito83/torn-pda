import * as admin from "firebase-admin";
import { logger } from "firebase-functions/v2";
import { FieldValue } from "firebase-admin/firestore";
import * as apn from "@parse/node-apn";
import { sendRacingEnd, sendRacingPushToStart } from "./apns";
import { PassEffects, inPhase, mayAct, readOnce } from "../alerts/effects";
import type { Subscriber } from "../alerts/subscriber";

type RacingPhase = "waiting" | "waitingUnknown" | "racing" | "finished" | "none";

interface ParsedRacingState {
    phase: RacingPhase;
    stateIdentifier?: string;
    titleText?: string;
    bodyText?: string;
    targetTimestamp?: number;
}

export async function handleRacingLiveActivity(userStats: any, subscriber: Subscriber, apns: apn.Provider, effects?: PassEffects) {
    const uid = subscriber.uid;
    const icons = userStats.icons || {};
    const currentTimestamp = userStats.server_time || Math.floor(Date.now() / 1000);

    const laStatusRef = admin.database().ref(`live_activities/racing_status/${uid}`);
    const laStatusSnapshot = await readOnce(effects, laStatusRef);
    const activeLA = laStatusSnapshot.val();

    try {
        const parsed = parseRacingState({
            icon17: icons.icon17,
            icon18: icons.icon18,
            currentTimestamp,
        });

        if (parsed.phase === "none" || parsed.phase === "finished") {
            if (activeLA) {
                const activityPushToken = subscriber.la_racing_activity_push_token;
                if (activityPushToken) {
                    const finalState = buildFinalRacingState(parsed, currentTimestamp, activeLA);
                    const endSentSuccessfully = mayAct(effects, "send", "la racing end")
                        ? await inPhase(effects, "apns", sendRacingEnd(apns, activityPushToken, finalState))
                        : true;
                    if (endSentSuccessfully && mayAct(effects, "write", "players")) {
                        await admin.firestore().collection("players").doc(uid).update({
                            la_racing_activity_push_token: FieldValue.delete(),
                        });
                    }
                }
                if (mayAct(effects, "write", "rtdb racing_status")) {
                    await laStatusRef.remove();
                }
            }
            return;
        }

        // Skip if a racing Live Activity is already active locally or remotely
        if (activeLA) {
            return;
        }

        // Remote push-to-start only supports the active-race countdown reliably
        if (parsed.phase !== "racing" || !parsed.stateIdentifier || !parsed.titleText || !parsed.bodyText) {
            return;
        }

        const pushToStartToken = subscriber.la_racing_push_token;
        if (!pushToStartToken) {
            return;
        }

        const pushSentSuccessfully = mayAct(effects, "send", "la racing start")
            ? await inPhase(effects, "apns", sendRacingPushToStart(apns, pushToStartToken, {
                stateIdentifier: parsed.stateIdentifier,
                phase: parsed.phase,
                titleText: parsed.titleText,
                bodyText: parsed.bodyText,
                targetTimeTimestamp: parsed.targetTimestamp,
                startTimeTimestamp: currentTimestamp,
                currentServerTimestamp: currentTimestamp,
                showTimer: parsed.targetTimestamp != null,
            }))
            : true;

        if (pushSentSuccessfully) {
            if (mayAct(effects, "write", "rtdb racing_status")) {
                await laStatusRef.set({
                    stateIdentifier: parsed.stateIdentifier,
                    phase: parsed.phase,
                    targetTimestamp: parsed.targetTimestamp ?? null,
                    startTimestamp: currentTimestamp,
                });
            }

            if (subscriber.la_racing_push_start_first_failure_ts && mayAct(effects, "write", "players")) {
                await admin.firestore().collection("players").doc(uid).update({
                    la_racing_push_start_first_failure_ts: FieldValue.delete(),
                });
            }
        } else {
            const FAILURE_GRACE_PERIOD_SECONDS = 48 * 60 * 60;
            const firstFailureTimestamp = subscriber.la_racing_push_start_first_failure_ts;

            if (firstFailureTimestamp) {
                if (currentTimestamp - firstFailureTimestamp >= FAILURE_GRACE_PERIOD_SECONDS && mayAct(effects, "write", "players")) {
                    await admin.firestore().collection("players").doc(uid).update({
                        la_racing_push_token: FieldValue.delete(),
                        la_racing_push_start_first_failure_ts: FieldValue.delete(),
                    });
                }
            } else if (mayAct(effects, "write", "players")) {
                await admin.firestore().collection("players").doc(uid).update({
                    la_racing_push_start_first_failure_ts: currentTimestamp,
                });
            }
        }
    } catch (error) {
        logger.error(`ERROR in handleRacingLiveActivity for user ${uid}:`, error);
    }
}

function parseRacingState({
    icon17,
    icon18,
    currentTimestamp,
}: {
    icon17?: string;
    icon18?: string;
    currentTimestamp: number;
}): ParsedRacingState {
    const normalizedIcon17 = icon17?.trim();
    const normalizedIcon18 = icon18?.trim();

    if (normalizedIcon17) {
        if (normalizedIcon17.includes("Currently racing")) {
            const detail = stripRacingPrefix(normalizedIcon17);
            const remainingSeconds = parseRelativeSeconds(detail);
            const targetTimestamp = remainingSeconds == null ? undefined : currentTimestamp + remainingSeconds;
            return {
                phase: "racing",
                stateIdentifier: targetTimestamp == null ? "racing-unknown" : `racing-${bucketize(targetTimestamp)}`,
                titleText: "Currently racing",
                bodyText: detail,
                targetTimestamp,
            };
        }

        if (normalizedIcon17.includes("Waiting for a race to start")) {
            const detail = stripRacingPrefix(normalizedIcon17);
            const remainingSeconds = parseRelativeSeconds(detail);
            if (remainingSeconds != null) {
                return {
                    phase: "waiting",
                    stateIdentifier: `waiting-${bucketize(currentTimestamp + remainingSeconds)}`,
                    titleText: "Waiting to race",
                    bodyText: detail,
                    targetTimestamp: currentTimestamp + remainingSeconds,
                };
            }

            return {
                phase: "waitingUnknown",
                stateIdentifier: "waiting-unknown",
                titleText: "Waiting to race",
                bodyText: "Start time pending",
            };
        }
    }

    if (normalizedIcon18) {
        return {
            phase: "finished",
            stateIdentifier: `finished-${sanitizeIdentifier(stripRacingPrefix(normalizedIcon18))}`,
            titleText: "Race finished",
            bodyText: stripRacingPrefix(normalizedIcon18),
        };
    }

    return { phase: "none" };
}

function parseRelativeSeconds(input: string): number | null {
    const matches = [...input.matchAll(/(\d+)\s+(day|days|hour|hours|minute|minutes|second|seconds)/gi)];
    if (matches.length === 0) {
        return null;
    }

    let total = 0;
    for (const match of matches) {
        const value = Number(match[1] || 0);
        const unit = (match[2] || "").toLowerCase();
        if (unit.startsWith("day")) {
            total += value * 24 * 60 * 60;
        } else if (unit.startsWith("hour")) {
            total += value * 60 * 60;
        } else if (unit.startsWith("minute")) {
            total += value * 60;
        } else if (unit.startsWith("second")) {
            total += value;
        }
    }

    return total;
}

function stripRacingPrefix(input: string): string {
    return input.replace(/^Racing\s*-\s*/i, "").trim();
}

/** Rounds to nearest 120s bucket so small API drift doesn't change the identifier. */
function bucketize(timestamp: number): number {
    return Math.floor(timestamp / 120) * 120;
}

function sanitizeIdentifier(input: string): string {
    return input.toLowerCase().replace(/[^a-z0-9]+/g, "-").replace(/-+/g, "-").replace(/(^-|-$)/g, "").slice(0, 80);
}

function buildFinalRacingState(
    parsed: ParsedRacingState,
    currentTimestamp: number,
    activeLA: any,
): RacingLAContentStateForEnd {
    if (parsed.phase === "finished") {
        return {
            stateIdentifier: parsed.stateIdentifier || activeLA?.stateIdentifier || `finished-${currentTimestamp}`,
            phase: "finished",
            titleText: parsed.titleText || "Race finished",
            bodyText: parsed.bodyText || "Race finished",
            targetTimeTimestamp: parsed.targetTimestamp,
            currentServerTimestamp: currentTimestamp,
            showTimer: false,
        };
    }

    return {
        stateIdentifier: activeLA?.stateIdentifier || `finished-${currentTimestamp}`,
        phase: "finished",
        titleText: "Race finished",
        bodyText: "Race completed",
        targetTimeTimestamp: activeLA?.targetTimestamp,
        currentServerTimestamp: currentTimestamp,
        showTimer: false,
    };
}

interface RacingLAContentStateForEnd {
    stateIdentifier: string;
    phase: string;
    titleText: string;
    bodyText: string;
    targetTimeTimestamp?: number;
    startTimeTimestamp?: number;
    currentServerTimestamp: number;
    showTimer: boolean;
}
