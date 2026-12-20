import * as admin from "firebase-admin";

const BUCKET = "torn-pda-manuito.appspot.com";

export const bucket = () => admin.storage().bucket(BUCKET);
