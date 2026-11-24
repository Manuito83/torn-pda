import { onSchedule } from "firebase-functions/v2/scheduler";
import { logger } from "firebase-functions/v2";
import * as admin from "firebase-admin";
import { MAP_SECRETS, TORN_EXTRA_SECRETS, TORN_SECRETS, territoryMapKey, tornKey } from "../shared/keys";
import { R2Client, r2Client } from "../shared/r2";
import { CHECKER_DIR, loadChecker } from "../sessions/checker";
import { badgeDocs, raceTops } from "../sessions/collections";
import { FactionLookup, tornFactionLookup } from "./factions";
import { Bucket, PublishDeps, runPublish } from "./publish";
import { reportDocs } from "./report_calls";

const PAGE = 1000;

function firestoreDeps(r2: Bucket, lookup: FactionLookup): PublishDeps {
  const db = admin.firestore();
  const stateDoc = db.collection("board_publish").doc("state");
  const namesDoc = db.collection("board_publish").doc("factions");
  return {
    r2,
    readState: async () => {
      const [state, names] = await db.getAll(stateDoc, namesDoc);
      return { state: state.data(), names: names.get("names") };
    },
    writeState: async (state) => void await stateDoc.set(state),
    writeNames: async (names) => void await namesDoc.set({ names }),
    badgesSince: async (since, inTime) => {
      const found: Record<string, any>[] = [];
      let query = badgeDocs().where("updatedAt", ">", since).orderBy("updatedAt").limit(PAGE);
      for (;;) {
        const page = await query.get();
        found.push(...page.docs.map((doc) => doc.data()));
        if (page.size < PAGE) return found;
        if (!inTime()) return undefined;
        query = query.startAfter(page.docs[page.size - 1]);
      }
    },
    badgesOf: async (ids) => (await db.getAll(...ids.map((id) => badgeDocs().doc(`${id}`))))
      .filter((doc) => doc.exists).map((doc) => doc.data() as Record<string, any>),
    tops: async (boards) => Object.fromEntries((await db.getAll(...boards.map((b) => raceTops().doc(b))))
      .map((doc) => [doc.id, doc.get("entries")])),
    reportsSince: async (since) => (await reportDocs().where("updatedAt", ">", since).get()).docs.map((doc) => doc.data()),
    lookup,
    checker: () => {
      const loaded = loadChecker(CHECKER_DIR);
      if (typeof loaded !== "string") return loaded;
      logger.warn(`publishBoards: checker missing, no medals or marks: ${loaded}`);
      return undefined;
    },
    clockMs: Date.now,
  };
}

export const publishBoards = onSchedule(
  {
    schedule: "*/5 * * * *",
    region: "us-east4",
    memory: "512MiB",
    timeoutSeconds: 120,
    maxInstances: 1,
    concurrency: 1,
    retryCount: 0,
    secrets: [...TORN_SECRETS, ...TORN_EXTRA_SECRETS, ...MAP_SECRETS],
  },
  async () => {
    let r2: R2Client | null;
    let key: string;
    try {
      r2 = r2Client(territoryMapKey(), "publishBoards");
      key = tornKey();
    } catch (e) {
      logger.error(`publishBoards: secrets missing, skipped: ${e}`);
      return;
    }
    if (r2 === null) return;
    try {
      await runPublish(firestoreDeps(r2, tornFactionLookup(key)));
    } catch (e) {
      logger.error("publishBoards: pass failed, state kept", e);
    }
  }
);
