import * as admin from "firebase-admin";
import { hostname } from "os";
import { join } from "path";
import { randomBytes } from "crypto";
import { logger } from "firebase-functions/v2";
import { SUBSCRIBER_QUERIES, TORN_WAIT_MS, checkInMain, readPassInputs, sweepGroups } from "../pass";
import { inTime } from "../../shared/helpers";
import { apnsProvider } from "../../live_activities/apns";
import { COLLECTION, ControlWatch, firestoreLease } from "./control";
import { Sweeper, systemClock } from "./loop";
import { SubscriberStore, firestoreListen } from "./store";
import { ThreadPool, startSweeperApp } from "./thread_pool";
import { withV2Shadow } from "./v2_shadow";

const STARTUP_WAIT_MS = 15000;
const READ_WAIT_MS = 20000;

async function main() {
  startSweeperApp();
  const db = admin.firestore();
  try {
    await inTime(db.collection(COLLECTION).doc("control").get(), STARTUP_WAIT_MS, "Firestore timeout");
  } catch (e) {
    logger.error(`Sweeper cannot read Firestore, exiting: ${e}`);
    process.exit(1);
  }

  const holder = `${hostname()}-${process.pid}-${randomBytes(3).toString("hex")}`;
  const control = new ControlWatch(db);
  const store = new SubscriberStore(SUBSCRIBER_QUERIES, firestoreListen(db), Date.now, () => !control.current().write);
  const pool = new ThreadPool(join(__dirname, "thread_entry.js"), checkInMain);
  const apns = apnsProvider();
  const sweeper = new Sweeper({
    holder,
    clock: systemClock,
    control,
    lease: firestoreLease(db),
    store,
    pass: async (groups, run, effects, passControl) => {
      const threads = passControl.threads > 1 ? passControl.threads : 0;
      await pool.startPass(threads);
      const inputs = await inTime(readPassInputs(), READ_WAIT_MS, "Pass inputs timeout");
      const { check, finish } = withV2Shadow(threads > 0 ? pool.check : checkInMain, groups, passControl);
      const result = await sweepGroups(groups, { ...inputs, apns, tornWaitMs: TORN_WAIT_MS }, run, effects, READ_WAIT_MS, check);
      // The pass does not wait for v2
      void finish();
      return result;
    },
  });
  for (const signal of ["SIGTERM", "SIGINT"] as const) {
    process.once(signal, () => {
      logger.info(`Sweeper got ${signal}, finishing the pass and releasing the lease`);
      sweeper.stop();
    });
  }

  logger.info(`Sweeper ${holder} started`);
  await sweeper.run();
  store.close();
  control.close();
  await pool.close();
  apns?.shutdown();
  logger.info(`Sweeper ${holder} stopped`);
  process.exit(0);
}

main().catch((e) => {
  logger.error(`Sweeper crashed: ${e}`);
  process.exit(1);
});
