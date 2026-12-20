// index.ts

import * as admin from "firebase-admin";

admin.initializeApp({ databaseURL: "https://torn-pda-manuito.firebaseio.com" });

import {
  checkIOS,
  checkAndroidLow,
  checkAndroidHigh,
  // runForUser,
  // sendTestNotification,
  // sendMassNotification
} from "./alerts/scheduled";
import { updateNpcs, lootAlerts } from "./loot/loot";
import { deactivateStale, deleteStale } from "./players/stale_users";
import { sendTravelNotifications } from "./alerts/landing";
import { sendRefillNotifications } from "./alerts/refills";
import { evaluateRetals } from "./faction/retals";
import { evaluateHeadlines } from "./faction/headlines_job";
import { checkStocks, fillRestocks, oneTimeClean, deleteOldStocks, cleanupObsoleteRestocks } from "./stocks/foreign_stocks";
import { restockNotify } from "./stocks/instant_restock_call";
import { sendLootRangersNotification } from "./loot/rangers";
import { sendAssistMessage } from "./faction/assist";
import {
  saveUserPrefs,
  getUserPrefs,
  deleteUserPrefs,
  setOwnSharePrefs,
  getImportShare,
} from "./players/prefs_backup";
import { sendTroubleshootingAutoNotification } from "./alerts/troubleshooting";
import { sendForumsSubscription } from "./forums/forums";
import { registerActivityToken, registerPushToStartToken /*, sendTestTravelPushToManuito */ } from "./live_activities/tokens";
import { recalculateStats } from "./players/stats_recalc";
import { updateCityShops /*, cityShopsTest */ } from "./city_shops/city_shops";
import { countActives } from "./shared/metrics";
import * as panelFunctions from "./panel/panel";
import * as feedbackFunctions from "./feedback/feedback";
import * as feedbackAttachments from "./feedback/attachments";
import * as feedbackComments from "./feedback/comments";
import * as feedbackModeration from "./feedback/moderation";
import * as feedbackReads from "./feedback/reads";
import * as feedbackSubscriptions from "./feedback/subscriptions";
import * as feedbackSweep from "./feedback/sweep";
import * as feedbackTriggers from "./feedback/triggers";
import { api as feedbackApi } from "./feedback/api";
import { modUnlock, removePinFromApp, setPinFromApp } from "./feedback/auth";
import { mine as feedbackMine } from "./feedback/mine";
// import { verifyPlayersBackfill } from "./players/verified_players";

export const alerts = {
  checkIOS: checkIOS,
  checkAndroidLow: checkAndroidLow,
  checkAndroidHigh: checkAndroidHigh
};

// export const alertsTest = {
//   runForUser: runForUser,
//   sendTestNotification: sendTestNotification,
//   sendMassNotification: sendMassNotification,
//   cityShops: cityShopsTest
// };

export const loot = {
  updateNpcs: updateNpcs,
  lootAlerts: lootAlerts
};

export const metrics = {
  countActives: countActives
};

export const panel = {
  hourly: panelFunctions.hourly,
  daily: panelFunctions.daily
};

export const stale = {
  deactivateStale: deactivateStale,
  deleteStale: deleteStale
};

export const travel = {
  sendTravelNotifications: sendTravelNotifications
};

export const refills = {
  sendRefillNotifications: sendRefillNotifications
};

export const retals = {
  evaluateRetals: evaluateRetals
};

export const factionHeadlines = {
  evaluateHeadlines: evaluateHeadlines
};

export * from "./players/players";
export { retryPlayerChecks } from "./players/verify_retries";

export const stocks = {
  checkStocks: checkStocks,
  fillRestocks: fillRestocks,
  oneTimeClean: oneTimeClean,
  deleteOldStocks: deleteOldStocks,
  cleanupObsoleteRestocks: cleanupObsoleteRestocks,
  restockNotify: restockNotify,
};

export const cityShops = {
  updateCityShops: updateCityShops
};

export const lootRangers = {
  sendLootRangersNotification: sendLootRangersNotification
};

export const factionAssist = {
  sendAssistMessage: sendAssistMessage
};

export const prefsBackup = {
  saveUserPrefs: saveUserPrefs,
  getUserPrefs: getUserPrefs,
  deleteUserPrefs: deleteUserPrefs,
  setOwnSharePrefs: setOwnSharePrefs,
  getImportShare: getImportShare,
};

export const troubleshooting = {
  sendTroubleshootingAutoNotification: sendTroubleshootingAutoNotification
};

export const forums = {
  sendForumsSubscription: sendForumsSubscription
};

export const liveActivities = {
  registerPushToStartToken: registerPushToStartToken,
  registerActivityToken: registerActivityToken,
  // sendTestTravelPushToManuito: sendTestTravelPushToManuito,
};

export const stats = {
  recalculateStats: recalculateStats
};

export const feedback = {
  create: feedbackFunctions.create,
  createReport: feedbackFunctions.createReport,
  get: feedbackReads.get,
  comments: feedbackReads.comments,
  attachmentRequest: feedbackAttachments.attachmentRequest,
  attachmentConfirm: feedbackAttachments.attachmentConfirm,
  attachmentDelete: feedbackAttachments.attachmentDelete,
  attachmentUrls: feedbackAttachments.attachmentUrls,
  vote: feedbackFunctions.vote,
  comment: feedbackComments.comment,
  deleteOwnComment: feedbackComments.deleteOwnComment,
  myState: feedbackFunctions.myState,
  mine: feedbackMine,
  subscribe: feedbackSubscriptions.subscribe,
  subscribeAll: feedbackSubscriptions.subscribeAll,
  listPrivate: feedbackModeration.listPrivate,
  moderate: feedbackModeration.moderate,
  setPin: setPinFromApp,
  removePin: removePinFromApp,
  modUnlock: modUnlock,
  onCreated: feedbackTriggers.onFeedbackCreated,
  onCommented: feedbackTriggers.onCommentCreated,
  onEvent: feedbackTriggers.onFeedbackEvent,
  onDeleted: feedbackTriggers.onFeedbackDeleted,
  onCommentDeleted: feedbackTriggers.onCommentDeleted,
  sweepAttachments: feedbackSweep.sweepFeedbackAttachments,
  api: feedbackApi
};

// export const verified = {
//   verifyPlayersBackfill: verifyPlayersBackfill
// };

export { lookupPlayerByApiKey } from "./players/players";
export { territoryMapTick } from "./territory_map/tick";
export { getFactionFlights, getShareFlights, setShareFlights } from "./territory_map/flights_call";
export { beginSession, endSession, refreshBadges } from "./sessions/call";
export { judgeSquawk, logSquawk } from "./sessions/free_call";
export { reviewRuns } from "./sessions/review_runs";
export { publishBoards } from "./boards/publish_job";
export { reportEntry, reviewEntry } from "./boards/report_calls";
