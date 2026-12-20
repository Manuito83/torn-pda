import * as admin from "firebase-admin";
import type { Query } from "firebase-admin/firestore";
import { logger } from "firebase-functions/v2";

export type Player<Field extends string> = { [field in Field]: any } & { uid: string };

export const PUSH_FIELDS = ["token", "vibration", "discrete", "discreetSchedule"] as const;

export async function readPlayers<Field extends string>(query: Query, fields: readonly Field[]): Promise<Player<Field>[]> {
  const snapshot = await query.select(...fields).get();
  return snapshot.docs.map((doc) => ({ ...doc.data(), uid: doc.id }) as Player<Field>);
}

// Real players stay under 9,000 characters
const MAX_PLAYER_SIZE = 30 * 1000;

export async function pauseOversized(uid: string, player: any) {
  if (player.active === false) return;
  try {
    const size = JSON.stringify(player).length;
    if (size <= MAX_PLAYER_SIZE) return;
    logger.warn(`Player ${uid} paused: ${size} characters`);
    await admin.firestore().collection("players").doc(uid).update({ active: false });
  } catch (e) {
    logger.warn(`Failed to check the size of ${uid}: ${e}`);
  }
}
