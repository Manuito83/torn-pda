// One-off, without --apply it only counts
import * as admin from "firebase-admin";
import { commentNeedsOwner, ownerSetOf, responseNeedsOwner } from "./owner_history";

async function main() {
  const args = process.argv.slice(2);
  const project = args[args.indexOf("--project") + 1];
  if (!args.includes("--project") || !project) throw new Error("Usage: owner_history_run.js --project <id> [--apply]");
  const apply = args.includes("--apply");

  admin.initializeApp({ projectId: project });
  const db = admin.firestore();
  const writer = db.bulkWriter();

  const mods = await db.collection("feedback_mods").get();
  const owners = ownerSetOf(mods.docs.map((doc) => ({ id: doc.id, ...doc.data() })));
  console.log(`${project}: ${owners.ids.size} owners (${[...owners.names].join(", ")}), ${apply ? "APPLYING" : "dry run"}`);

  let responses = 0;
  let comments = 0;
  const feedback = await db.collection("feedback").get();
  for (const doc of feedback.docs) {
    if (responseNeedsOwner(doc.get("response"), owners)) {
      responses++;
      if (apply) void writer.update(doc.ref, { "response.isOwner": true });
    }
    const subcollection = await doc.ref.collection("comments").get();
    for (const comment of subcollection.docs) {
      if (!commentNeedsOwner(comment.data(), owners)) continue;
      comments++;
      if (apply) void writer.update(comment.ref, { isOwner: true });
    }
  }
  await writer.close();
  console.log(`${feedback.size} feedback docs read; ${responses} responses and ${comments} comments ${apply ? "marked" : "would be marked"}`);
}

main().catch((e) => {
  console.error(e);
  process.exit(1);
});
