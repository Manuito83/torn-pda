import { onSchedule } from "firebase-functions/v2/scheduler";
import { logger } from "firebase-functions/v2";
import * as admin from "firebase-admin";
import { sendNotificationToUser } from "../alerts/notification";
import { aDayInMilliseconds } from "../shared/helpers";

// Ceiling per run, so a big backlog drains over several nights instead of in one burst
const staleMaxPerRun = 10000;
// Parallel FCM sends to avoid ECONNRESET
const staleNotifyConcurrency = 50;

// One day window, so sent once
async function remindInactive(now: number) {
  const batchSize = 500;
  let lastDoc: FirebaseFirestore.QueryDocumentSnapshot | null = null;
  let totalProcessed = 0;
  let sent = 0;
  let skipped = 0;
  let failed = 0;

  try {
    while (totalProcessed < staleMaxPerRun) {
      let query = admin
        .firestore()
        .collection("players")
        .where("active", "==", true)
        .where("lastActive", ">", now - aDayInMilliseconds * 7)
        .where("lastActive", "<=", now - aDayInMilliseconds * 6)
        .orderBy("lastActive")
        .select("lastActive", "token")
        .limit(batchSize);

      if (lastDoc) {
        query = query.startAfter(lastDoc);
      }

      const snapshot = await query.get();
      if (snapshot.empty) {
        break;
      }

      totalProcessed += snapshot.size;
      lastDoc = snapshot.docs[snapshot.docs.length - 1];

      const toNotify = snapshot.docs
        .map((doc) => doc.data())
        .filter((user) => user.token);

      for (let i = 0; i < toNotify.length; i += staleNotifyConcurrency) {
        const results = await Promise.allSettled(
          toNotify.slice(i, i + staleNotifyConcurrency).map((user) =>
            sendNotificationToUser({
              token: user.token,
              title: "Your alerts will be turned off soon",
              body: "You haven't opened Torn PDA in 6 days. Open it in the next 4 days to keep your automatic alerts active.",
              icon: "notification_icon",
              color: "#FFFFFF",
              channelId: "Alerts stale user",
              vibration: "medium",
            })
          )
        );
        // A fulfilled null means the token was dead
        sent += results.filter((r) => r.status === "fulfilled" && r.value !== null).length;
        skipped += results.filter((r) => r.status === "fulfilled" && r.value === null).length;
        failed += results.filter((r) => r.status === "rejected").length;
      }
    }
  } catch (error) {
    logger.error("Stale reminder aborted", error);
  }

  const capped = totalProcessed >= staleMaxPerRun;
  logger.info(
    `Stale reminders completed: ${totalProcessed} ` +
    `(sent ${sent}, dead token ${skipped}, failed ${failed}` +
    `${capped ? `, hit the ${staleMaxPerRun} cap` : ""})`
  );
}

// Clock ahead: expire normally from today
async function resetFutureLastActive(now: number) {
  let totalReset = 0;
  try {
    while (totalReset < staleMaxPerRun) {
      const snapshot = await admin
        .firestore()
        .collection("players")
        .where("active", "==", true)
        .where("lastActive", ">", now + aDayInMilliseconds)
        .orderBy("lastActive")
        .select()
        .limit(500)
        .get();
      if (snapshot.empty) {
        break;
      }

      const batch = admin.firestore().batch();
      snapshot.docs.forEach((doc) => batch.update(doc.ref, { lastActive: now }));
      await batch.commit();
      totalReset += snapshot.size;
    }
  } catch (error) {
    logger.error("Future lastActive reset aborted", error);
  }
  logger.info(`Future lastActive reset: ${totalReset}`);
}

export const deactivateStale = onSchedule(
  {
    schedule: "0 0 * * *",
    region: "us-east4",
    memory: "512MiB",
    timeoutSeconds: 540,
  },
  async () => {
    const currentDateInMillis = Date.now();
    const batchSize = 500;
    let totalProcessed = 0;
    let notifySent = 0;
    let notifySkipped = 0;
    let notifyFailed = 0;

    await remindInactive(currentDateInMillis);
    await resetFutureLastActive(currentDateInMillis);

    // This pull the users who haven't open the app for 10 days
    let lastDoc: FirebaseFirestore.QueryDocumentSnapshot | null = null;
    while (totalProcessed < staleMaxPerRun) {
      let query = admin
        .firestore()
        .collection("players")
        .where("active", "==", true)
        .where("lastActive", "<=", currentDateInMillis - aDayInMilliseconds * 10)
        .orderBy("lastActive")
        .select("lastActive", "token", "playerId")
        .limit(batchSize);

      if (lastDoc) {
        query = query.startAfter(lastDoc);
      }

      const snapshot = await query.get();
      if (snapshot.empty) {
        break;
      }

      const batch = admin.firestore().batch();
      snapshot.docs.forEach((doc) => {
        const user = doc.data();
        batch.update(doc.ref, { active: false });
        logger.warn(`Staled: ${user.playerId} with UID ${doc.id}`);
      });
      await batch.commit();

      totalProcessed += snapshot.size;
      lastDoc = snapshot.docs[snapshot.docs.length - 1];

      // Best effort notification, throttled and never fatal
      const toNotify = snapshot.docs
        .map((doc) => doc.data())
        .filter((user) => user.token);

      for (let i = 0; i < toNotify.length; i += staleNotifyConcurrency) {
        const results = await Promise.allSettled(
          toNotify.slice(i, i + staleNotifyConcurrency).map((user) =>
            sendNotificationToUser({
              token: user.token,
              title: "Automatic alerts have been deactivated!",
              body: "Your alerts have been turned off due to inactivity, please use Torn PDA again to reactivate! If you think this is an error, contact us!",
              icon: "notification_icon",
              color: "#FFFFFF",
              channelId: "Alerts stale user",
              vibration: "medium",
            })
          )
        );
        // A fulfilled null means the token was dead
        notifySent += results.filter((r) => r.status === "fulfilled" && r.value !== null).length;
        notifySkipped += results.filter((r) => r.status === "fulfilled" && r.value === null).length;
        notifyFailed += results.filter((r) => r.status === "rejected").length;
      }
    }

    const capped = totalProcessed >= staleMaxPerRun;
    logger.info(
      `Deactivate stale users completed: ${totalProcessed} ` +
      `(sent ${notifySent}, dead token ${notifySkipped}, failed ${notifyFailed}` +
      `${capped ? `, hit the ${staleMaxPerRun} cap, rest continues tomorrow` : ""})`
    );
  }
);

export const deleteStale = onSchedule(
  {
    schedule: "0 0 15 * *",
    region: "us-east4",
    memory: "512MiB",
    timeoutSeconds: 540,
  },
  async () => {
    const currentDateInMillis = Date.now();
    const batchSize = 500;
    let lastDoc: FirebaseFirestore.QueryDocumentSnapshot | null = null;
    let totalDeleted = 0;

    // This pull the total users
    const totalUsersSnapshot = await admin
      .firestore()
      .collection("players")
      .count()
      .get();
    const totalUsers = totalUsersSnapshot.data().count;

    logger.warn(`Total app users: ${totalUsers}`);

    // This pull the users who haven't open the app for 60 days
    const usersToDeleteSnapshot = await admin
      .firestore()
      .collection("players")
      .where("active", "==", false)
      .where("lastActive", "<=", currentDateInMillis - aDayInMilliseconds * 60)
      .count()
      .get();
    const usersToDelete = usersToDeleteSnapshot.data().count;

    logger.warn(`Active users: ${totalUsers - usersToDelete}`);
    logger.warn(`Users to delete: ${usersToDelete}`);

    // *******
    // CAUTION
    // *******
    while (true) {
      let query = admin
        .firestore()
        .collection("players")
        .where("active", "==", false)
        .where("lastActive", "<=", currentDateInMillis - aDayInMilliseconds * 60)
        .orderBy("lastActive")
        .select("lastActive")
        .limit(batchSize);

      if (lastDoc) {
        query = query.startAfter(lastDoc);
      }

      const snapshot = await query.get();
      if (snapshot.empty) {
        break;
      }

      const batch = admin.firestore().batch();
      snapshot.docs.forEach((doc) => {
        batch.delete(doc.ref);
      });

      await batch.commit();
      totalDeleted += snapshot.size;
      lastDoc = snapshot.docs[snapshot.docs.length - 1];
    }

    logger.info(`Delete stale users completed: ${totalDeleted}`);
  }
);
