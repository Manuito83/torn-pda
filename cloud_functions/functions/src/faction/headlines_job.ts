import { onSchedule } from "firebase-functions/v2/scheduler";
import { logger } from "firebase-functions/v2";
import * as admin from "firebase-admin";
import { sendNotificationToUser } from "../alerts/notification";
import { isDiscreetNow } from "../shared/helpers";
import { RECIPIENT_FACTION_FIELD } from "../players/verified_players";
import { getFactionHeadlines, isApiKey } from "../shared/torn_api";
import { TORN_EXTRA_SECRETS } from "../shared/keys";
import { keepRejectedOf, keyHash, recentRejections, sameRejected } from "../shared/rejected_keys";
import { currentMembers, fetchMemberIds } from "./members";
import {
    Headline,
    HEADLINES_FACTIONS_PATH,
    HEADLINES_FIELD,
    isRejectedKey,
    keyBatch,
    keyCandidates,
    newUrgentHeadlines,
    parseHeadlines,
    readSeen,
    urgentNotice,
} from "./headlines";

const maxKeysPerPass = 5;
const tornTimeoutMs = 20 * 1000;
const membersTimeoutMs = 10 * 1000;
const noKeyPauseMs = 60 * 60 * 1000;
const subscribersCheckMs = 24 * 60 * 60 * 1000;

export const evaluateHeadlines = onSchedule(
    {
        schedule: "*/10 * * * *",
        region: "us-east4",
        memory: "256MiB",
        timeoutSeconds: 120,
        secrets: TORN_EXTRA_SECRETS,
    },
    async () => {
        const db = admin.database();
        const factions = (await db.ref(HEADLINES_FACTIONS_PATH).once("value")).val();
        if (typeof factions !== "object" || factions === null) return;

        await Promise.all(Object.keys(factions).map((id) =>
            checkFaction(db, id, factions[id]).catch((e) => logger.warn(`Headlines faction ${id}: ${e}`))
        ));
    }
);

async function checkFaction(db: admin.database.Database, id: string, node: any) {
    const ref = db.ref(`${HEADLINES_FACTIONS_PATH}/${id}`);
    if (!/^[1-9]\d*$/.test(id) || !Number.isSafeInteger(+id)) {
        await ref.remove();
        return;
    }
    const factionId = +id;
    const saved = typeof node === "object" && node !== null ? node : {};
    const now = Date.now();
    if (typeof saved.retryAt === "number" && saved.retryAt > now) return;

    const updates: Record<string, unknown> = {};
    const rejected = recentRejections(saved.rejected, now);
    let subscribers: any[] | undefined;
    let apiKey = isApiKey(saved.api) ? saved.api : "";
    let pause = false;

    // A new subscriber sets retryAt to 0
    const resetSinceRead = (retryAt: unknown) => retryAt === 0 && saved.retryAt !== 0;
    const removeUnlessReset = () =>
        ref.transaction((current) => (resetSinceRead(current?.retryAt) ? undefined : null));

    const loadSubscribers = async () => {
        if (subscribers) return subscribers;
        subscribers = await factionSubscribers(factionId);
        updates.checkedAt = now;
        return subscribers;
    };

    const dueCheck = !(typeof saved.checkedAt === "number" && now - saved.checkedAt < subscribersCheckMs);
    if (dueCheck) {
        const list = await loadSubscribers();
        if (list.length === 0) {
            await removeUnlessReset();
            return;
        }
        if (!list.some((s) => s.apiKey === apiKey)) apiKey = "";
    }

    let response: any = apiKey !== "" ? await getFactionHeadlines(factionId, apiKey, tornTimeoutMs) : undefined;
    if (response && isRejectedKey(response.error?.code)) {
        rejected[keyHash(apiKey)] = now;
        response = undefined;
        apiKey = "";
    }

    if (!response) {
        const list = await loadSubscribers();
        if (list.length === 0) {
            await removeUnlessReset();
            return;
        }
        const { batch, lastBatch } = keyBatch(keyCandidates(list, rejected), maxKeysPerPass);
        for (const candidate of batch) {
            const tried = await getFactionHeadlines(factionId, candidate, tornTimeoutMs);
            if (isRejectedKey(tried.error?.code)) {
                rejected[keyHash(candidate)] = now;
                continue;
            }
            response = tried;
            apiKey = candidate;
            break;
        }
        pause = !response && lastBatch;
    }

    if (apiKey !== (isApiKey(saved.api) ? saved.api : "")) updates.api = apiKey;
    if (!pause && saved.retryAt !== undefined) updates.retryAt = null;

    // Forget rejections of players who left
    const keptRejected = subscribers
        ? keepRejectedOf(rejected, subscribers.filter((s) => isApiKey(s.apiKey)).map((s) => s.apiKey))
        : rejected;
    if (!sameRejected(keptRejected, saved.rejected)) updates.rejected = keptRejected;

    let fresh: Headline[] = [];
    const headlines = response ? parseHeadlines(response) : undefined;
    if (headlines) {
        const result = newUrgentHeadlines(headlines, readSeen(saved.seen), Math.floor(now / 1000));
        if (result.seen !== saved.seen) updates.seen = result.seen;
        fresh = result.fresh;
    }

    if (Object.keys(updates).length > 0) await ref.update(updates);
    if (pause) {
        await ref.child("retryAt").transaction((current) => (resetSinceRead(current) ? undefined : now + noKeyPauseMs));
    }
    if (fresh.length === 0) return;

    const list = await loadSubscribers();
    if (list.length === 0) return;
    const recipients = currentMembers(list, await fetchMemberIds(factionId, apiKey, membersTimeoutMs), now);
    await notify(recipients, fresh);
    logger.info(`Headlines faction ${factionId}: ${fresh.length} urgent to ${recipients.length} players`);
}

async function factionSubscribers(factionId: number) {
    const snapshot = await admin
        .firestore()
        .collection("players")
        .where("active", "==", true)
        .where(RECIPIENT_FACTION_FIELD, "==", factionId)
        .where(HEADLINES_FIELD, "==", true)
        .select("apiKey", "lastActive", "token", "vibration", "discrete", "discreetSchedule", "verifiedPlayerId", "verifiedAt")
        .get();
    return snapshot.docs.map((d) => ({ ...d.data(), uid: d.id }) as any);
}

function notify(subscribers: any[], fresh: Headline[]) {
    const { title, body } = urgentNotice(fresh);
    return Promise.all(subscribers.map((subscriber) => {
        const discreet = isDiscreetNow(subscriber);
        return sendNotificationToUser({
            token: subscriber.token,
            title: discreet ? "Headline" : title,
            body: discreet ? " " : body,
            icon: "notification_icon",
            color: "#E65100",
            channelId: "Alerts faction headlines",
            vibration: subscriber.vibration,
        }).catch((e) => logger.warn(`ERROR HEADLINES SEND ${subscriber.uid}\n${e}`));
    }));
}
