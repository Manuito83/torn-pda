import { logger } from "firebase-functions/v2";
import * as admin from "firebase-admin";
import { anHourInMilliseconds } from "../shared/helpers";
import { getUserSelections, isApiKey } from "../shared/torn_api";
import { isPhotoUrl, photoDue, photoFields, withPhotos } from "./photos";

const WRITE_EVERY_MS = anHourInMilliseconds;
const PHOTO_TIMEOUT_MS = 4000;

export type Via = "web" | "app" | "bot";

// Key itself, or uid with a saved key
export type KeySource = string | { uid: string };

export const usersRef = () => admin.firestore().collection("feedback_users");

// Public: only the photo url
export const photosRef = () => admin.firestore().collection("feedback_photos");

async function askProfile(key: KeySource): Promise<any> {
  const apiKey = typeof key === "string" ? key : (await admin.firestore().collection("players").doc(key.uid).get()).get("apiKey");
  if (!isApiKey(apiKey)) return undefined;
  return getUserSelections(apiKey, "profile", "PDA-Feedback", PHOTO_TIMEOUT_MS).catch((): undefined => undefined);
}

// One write per hour, photo daily
export async function touchUser(playerId: number, via: Via, key?: KeySource) {
  try {
    const ref = usersRef().doc(`${playerId}`);
    const saved = await ref.get();
    const now = Date.now();
    const due = key !== undefined && photoDue(saved.get("photoAt"), now);
    if (!due && saved.exists && saved.get(`via.${via}`) === true && now - (saved.get("lastSeen")?.toMillis() ?? 0) < WRITE_EVERY_MS) return;
    const at = admin.firestore.Timestamp.fromMillis(now);
    const { photo, ...asked } = due ? photoFields(await askProfile(key), now) : { photo: undefined };
    const batch = admin.firestore().batch();
    batch.set(ref, { ...(saved.exists ? {} : { firstSeen: at }), lastSeen: at, via: { [via]: true }, ...asked }, { merge: true });
    if (typeof photo === "string") batch.set(photosRef().doc(`${playerId}`), { photo });
    else if (photo === null) batch.delete(photosRef().doc(`${playerId}`));
    await batch.commit();
  } catch (e) {
    logger.warn(`Feedback: user ${playerId} not registered: ${e}`);
  }
}

// One read per distinct author, not per post
export async function withAuthorPhotos<T extends { authorPlayerId?: unknown }>(rows: T[]): Promise<T[]> {
  const ids = [...new Set(rows.map((row) => row.authorPlayerId).filter((id): id is number => Number.isSafeInteger(id)))];
  if (ids.length === 0) return rows;
  const docs = await admin.firestore().getAll(...ids.map((id) => photosRef().doc(`${id}`)), { fieldMask: ["photo"] });
  const photos = new Map<number, string>();
  docs.forEach((doc, i) => {
    const photo = doc.get("photo");
    if (isPhotoUrl(photo)) photos.set(ids[i], photo);
  });
  return withPhotos(rows, photos);
}
