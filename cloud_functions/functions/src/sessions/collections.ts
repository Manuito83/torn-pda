import * as admin from "firebase-admin";

export const badgeDocs = () => admin.firestore().collection("badges");
export const raceTops = () => admin.firestore().collection("race_tops");
export const freeTickets = () => admin.firestore().collection("free_tickets");
export const freeDigests = () => admin.firestore().collection("free_digests");

export async function inTop(field: string, value: number, size: number): Promise<boolean> {
  if (value <= 0 || size === 0) return false;
  const above = await badgeDocs().where(field, ">", value).limit(size).count().get();
  return above.data().count < size;
}
