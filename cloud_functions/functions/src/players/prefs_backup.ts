import { onCall, HttpsError } from "firebase-functions/v2/https";
import { logger } from "firebase-functions/v2";
import { getUserSelections, INVALID_KEY_ERRORS } from "../shared/torn_api";
import { TORN_EXTRA_SECRETS } from "../shared/keys";
import { takeRateLimitSlot, returnRateLimitSlot } from "../shared/rate_limit";
import { SCRIPTS, backupRef, deletePrefs, isScriptList, knownPrefs, loadPrefs, savePrefs, settingNames, tooBigMessage, withoutScriptKeys } from "./prefs_store";
import admin from "firebase-admin";

const FAILED_SHARE_ATTEMPTS_PER_CALLER = 5;
const FAILED_SHARE_ATTEMPTS_PER_ID = 20;
const SHARE_ATTEMPTS_WINDOW_MS = 60 * 60 * 1000;

const KEY_ATTEMPTS_PER_CALLER = 30;
const KEY_ATTEMPTS_WINDOW_MS = 60 * 60 * 1000;
const TORN_TIMEOUT_MS = 10 * 1000;
const TORN_KEY = /^[A-Za-z0-9]{16}$/;

const options = { region: 'us-east4', memory: "512MiB", timeoutSeconds: 120, maxInstances: 5 } as const;
// Big backups take several hundred MB each
const bigOptions = { ...options, memory: "1GiB", cpu: 1, concurrency: 1, maxInstances: 10 } as const;

const SHARED_PREFS = new Map([
    ['shortcuts', ['pda_activeShortcutsList', 'pda_shortcutMenu', 'pda_shortcutTile']],
    ['userscripts', [SCRIPTS]],
    ['targets', ['pda_targetsList']],
]);

class UserPrefsSaveInput {
    key: string;
    id: number;
    prefs: Map<string, string>;
    constructor(key: string, id: number, prefs: Map<string, string>) {
        this.key = key;
        this.id = id;
        this.prefs = prefs;
    }
}

class UserPrefsGetInput {
    key: string;
    id: number;
    constructor(key: string, id: number) {
        this.key = key;
        this.id = id;
    }
}

class UserPrefsOutput {
    success: boolean;
    message: string;
    prefs: { [k: string]: unknown; };
    configuration: { [k: string]: string; };
    constructor(success: boolean, message: string, prefs: { [k: string]: unknown; }, configuration: { [k: string]: string; }) {
        this.success = success;
        this.message = message;
        this.prefs = prefs;
        this.configuration = configuration;
    }
}

class OwnSharePrefsSaveInput {
    ownShareEnabled: boolean;
    ownSharePassword: string;
    ownSharePrefs: string[];
    key: string;
    id: number;

    constructor(
        ownShareEnabled: boolean,
        ownSharePassword: string,
        ownSharePrefs: string[],
        key: string,
        id: number
    ) {
        this.ownShareEnabled = ownShareEnabled;
        this.ownSharePassword = ownSharePassword;
        this.ownSharePrefs = ownSharePrefs;
        this.key = key;
        this.id = id;
    }
}

class ImportGetInput {
    importId: number;
    importPassword: string;
    constructor(importId: number, importPassword: string) {
        this.importId = importId;
        this.importPassword = importPassword;
    }
}

export const saveUserPrefs = onCall({ ...bigOptions, secrets: TORN_EXTRA_SECRETS }, async (request) => {
    try {

        if (!request.auth) {
            throw new HttpsError('unauthenticated', 'The user is not authenticated');
        }

        const inputJson = JSON.parse(request.data);
        const inputDetails = new UserPrefsSaveInput(inputJson.key, inputJson.id, inputJson.prefs);

        // Parameters check
        if (inputDetails.key === undefined || inputDetails.id === undefined || inputJson.prefs === undefined) {
            return JSON.stringify(new UserPrefsOutput(false, 'Invalid input', null, null));
        }

        // User authentication 
        const failReason = await validateUserAuthAndReturnError(request.auth.uid, inputJson.key, inputJson.id);
        if (failReason !== null) {
            return JSON.stringify(new UserPrefsOutput(false, failReason, null, null));
        }

        const prefs = knownPrefs(inputJson.prefs);
        if (SCRIPTS in prefs && !isScriptList(prefs[SCRIPTS])) {
            return JSON.stringify(new UserPrefsOutput(false, 'Invalid input', null, null));
        }
        const tooBig = tooBigMessage(prefs);
        if (tooBig !== undefined) {
            return JSON.stringify(new UserPrefsOutput(false, tooBig, null, null));
        }

        await savePrefs(backupRef(inputDetails.id), prefs);
        return JSON.stringify(new UserPrefsOutput(true, 'Successfully stored user preferences', null, null));
    } catch (e) {
        return JSON.stringify(new UserPrefsOutput(false, `Error: ${e.message}`, null, null));
    }
});

export const getUserPrefs = onCall({ ...bigOptions, secrets: TORN_EXTRA_SECRETS }, async (request) => {
    try {

        if (!request.auth) {
            throw new HttpsError('unauthenticated', 'The user is not authenticated');
        }

        // Parse the incoming data
        const inputJson = JSON.parse(request.data);
        const inputDetails = new UserPrefsGetInput(inputJson.key, inputJson.id);

        // Validate the inputs
        if (inputDetails.key === undefined || inputDetails.id === undefined) {
            return JSON.stringify(new UserPrefsOutput(false, 'Invalid input', null, null));
        }            // Authenticate the user
        const failReason = await validateUserAuthAndReturnError(request.auth.uid, inputJson.key, inputJson.id);
        if (failReason !== null) {
            return JSON.stringify(new UserPrefsOutput(false, failReason, null, null));
        }

        let dbConfiguration: { [k: string]: string; } = {};

        // Reference to the player backup document
        const playerBackupDoc = await backupRef(inputDetails.id).get();

        // If the document doesn't exist, return with success (it's not an error per se)
        if (!playerBackupDoc.exists) {
            return JSON.stringify(new UserPrefsOutput(true, 'No user preferences found', {}, dbConfiguration));
        }

        // Fetch the data from the parent document and store it in dbConfiguration
        dbConfiguration = playerBackupDoc.data();
        // Remove the prefs field from dbConfiguration as it will be handled separately
        delete dbConfiguration.prefs;

        const { prefs: dbPrefs, lost } = await loadPrefs(playerBackupDoc.ref);
        // The app offers Delete only with some setting
        lost.forEach((key) => dbPrefs[key] = null);
        const message = lost.length === 0 ? 'Successfully retrieved user preferences' : `Your ${settingNames(lost)} could not be read`;

        // Update the last_retrieved field in the parent document
        await playerBackupDoc.ref.update({ last_retrieved: Date.now() });

        // Return UserPrefsOutput object
        return JSON.stringify(new UserPrefsOutput(true, message, dbPrefs, dbConfiguration));

    } catch (e) {
        return JSON.stringify(new UserPrefsOutput(false, `Error: ${e.message}`, null, null));
    }
});

export const deleteUserPrefs = onCall({ ...options, secrets: TORN_EXTRA_SECRETS }, async (request) => {
    try {

        if (!request.auth) {
            throw new HttpsError('unauthenticated', 'The user is not authenticated');
        }

        const inputJson = JSON.parse(request.data);
        const inputDetails = new UserPrefsGetInput(inputJson.key, inputJson.id);

        // Parameters check
        if (inputDetails.key === undefined || inputDetails.id === undefined) {
            return JSON.stringify(new UserPrefsOutput(false, 'Invalid input', null, null));
        }

        // User authentication
        const failReason = await validateUserAuthAndReturnError(request.auth.uid, inputJson.key, inputJson.id);
        if (failReason !== null) {
            return JSON.stringify(new UserPrefsOutput(false, failReason, null, null));
        }

        // Check if player backup document exists
        const playerBackupRef = backupRef(inputDetails.id);
        const playerBackupDoc = await playerBackupRef.get();

        // If the document doesn't exist, return an error
        if (!playerBackupDoc.exists) {
            return JSON.stringify(new UserPrefsOutput(false, 'User preferences not found', null, null));
        }

        await deletePrefs(playerBackupRef);
        return JSON.stringify(new UserPrefsOutput(true, 'Successfully removed user preferences', null, null));

    } catch (e) {
        return JSON.stringify(new UserPrefsOutput(false, `Error: ${e.message}`, null, null));
    }
});

export const setOwnSharePrefs = onCall({ ...options, secrets: TORN_EXTRA_SECRETS }, async (request) => {
    try {

        if (!request.auth) {
            throw new HttpsError('unauthenticated', 'The user is not authenticated');
        }

        // Parse the incoming data
        const inputJson = JSON.parse(request.data);
        const inputDetails = new OwnSharePrefsSaveInput(
            inputJson.ownShareEnabled,
            inputJson.ownSharePassword,
            inputJson.ownSharePrefs,
            inputJson.key,
            inputJson.id,
        );

        // Validate the inputs
        if (
            inputDetails.ownShareEnabled === undefined ||
            inputDetails.ownSharePassword === undefined ||
            inputDetails.ownSharePrefs === undefined ||
            inputDetails.key === undefined ||
            inputDetails.id === undefined
        ) {
            return JSON.stringify(
                new UserPrefsOutput(false, 'Invalid input', null, null)
            );
        }

        // Authenticate the user
        const failReason = await validateUserAuthAndReturnError(request.auth.uid, inputJson.key, inputJson.id);
        if (failReason !== null) {
            return JSON.stringify(
                new UserPrefsOutput(false, failReason, null, null)
            );
        }

        // Reference to the player document
        const playerRef = backupRef(inputDetails.id);

        // Fetch the existing player data
        const playerDoc = await playerRef.get();
        let existingData: any = {};
        if (playerDoc.exists) {
            existingData = playerDoc.data();
        }

        // Update the existing player data using the input data
        existingData.ownShareEnabled = inputDetails.ownShareEnabled;
        existingData.ownSharePassword = inputDetails.ownSharePassword;
        existingData.ownSharePrefs = inputDetails.ownSharePrefs;
        if (!existingData.ownSharePrefs) {
            existingData.ownSharePrefs = [];
        }

        // Directly update the player document with the updated data
        await playerRef.set(existingData, { merge: false });

        // Return success response
        return JSON.stringify(
            new UserPrefsOutput(true, 'Successfully updated user share configuration', null, null)
        );

    } catch (e) {
        logger.error(`Failed to parse input data: ${e}`);
        return JSON.stringify(
            new UserPrefsOutput(false, `Error: ${e.message}`, null, null)
        );
    }
});

export const getImportShare = onCall(bigOptions, async (request) => {
    try {

        if (!request.auth) {
            throw new HttpsError('unauthenticated', 'The user is not authenticated');
        }

        // Parse the incoming data
        const inputJson = JSON.parse(request.data);
        const inputDetails = new ImportGetInput(inputJson.shareId, inputJson.sharePassword);

        // Validate the inputs
        if (!/^\d{1,12}$/.test(String(inputDetails.importId)) || inputDetails.importPassword === undefined) {
            return JSON.stringify(new UserPrefsOutput(false, 'Invalid input', null, null));
        }

        // Successful attempts give their slots back
        const tooMany = JSON.stringify(new UserPrefsOutput(false, 'Too many attempts, please try again later', null, null));
        const callerAttemptsId = `import_${request.auth.uid}`;
        const shareAttemptsId = `share_${String(inputJson.shareId)}`;
        const callerWindow = await takeRateLimitSlot(callerAttemptsId, FAILED_SHARE_ATTEMPTS_PER_CALLER, SHARE_ATTEMPTS_WINDOW_MS);
        if (callerWindow === undefined) {
            return tooMany;
        }
        let shareWindow: number | undefined;
        const giveSlotsBack = () => Promise.all([
            returnRateLimitSlot(callerAttemptsId, callerWindow, SHARE_ATTEMPTS_WINDOW_MS),
            shareWindow === undefined ? undefined : returnRateLimitSlot(shareAttemptsId, shareWindow, SHARE_ATTEMPTS_WINDOW_MS),
        ]);

        // Reference to the player backup document
        let mainImportBackupDoc: admin.firestore.DocumentSnapshot | undefined;
        try {
            shareWindow = await takeRateLimitSlot(shareAttemptsId, FAILED_SHARE_ATTEMPTS_PER_ID, SHARE_ATTEMPTS_WINDOW_MS);
            if (shareWindow !== undefined) {
                mainImportBackupDoc = await backupRef(inputJson.shareId).get();
            }
        } catch (e) {
            await giveSlotsBack();
            throw e;
        }
        if (mainImportBackupDoc === undefined) {
            await giveSlotsBack();
            return tooMany;
        }

        // If the document doesn't exist, return a failure response
        let importConfiguration: any = {};
        if (!mainImportBackupDoc.exists) {
            return JSON.stringify(new UserPrefsOutput(false, 'No backup found with the provided details!', null, null));
        } else {
            importConfiguration = mainImportBackupDoc.data();
            if (!importConfiguration.ownShareEnabled
                || importConfiguration.ownSharePassword !== inputDetails.importPassword
                || importConfiguration.ownSharePrefs.length === 0) {
                return JSON.stringify(new UserPrefsOutput(false, 'No backup found with the provided details!', null, null));
            }
        }
        await giveSlotsBack();

        const ownSharePrefs: string[] = Array.isArray(importConfiguration.ownSharePrefs)
            ? importConfiguration.ownSharePrefs
            : [];
        const { prefs: dbPrefs, lost } = await loadPrefs(mainImportBackupDoc.ref, ownSharePrefs.flatMap((category) => SHARED_PREFS.get(category) ?? []));
        if (SCRIPTS in dbPrefs) {
            dbPrefs[SCRIPTS] = withoutScriptKeys(dbPrefs[SCRIPTS]);
        }
        const message = lost.length === 0 ? 'Successfully retrieved user preferences' : `The shared ${settingNames(lost)} could not be read`;
        if (lost.length > 0 && Object.keys(dbPrefs).length === 0) {
            return JSON.stringify(new UserPrefsOutput(false, message, null, null));
        }

        // Return UserPrefsOutput object
        return JSON.stringify(new UserPrefsOutput(true, message, dbPrefs, null));

    } catch (e) {
        return JSON.stringify(new UserPrefsOutput(false, `Error: ${e.message}`, null, null));
    }
});

async function validateUserAuthAndReturnError(uid: string, key: unknown, id: unknown): Promise<string> {
    if (typeof key !== 'string' || !TORN_KEY.test(key) || !Number.isSafeInteger(id) || (id as number) <= 0) {
        return `User id & key mismatch`;
    }

    // Only wrong keys keep their slot
    const attemptsId = `backup_${uid}`;
    const window = await takeRateLimitSlot(attemptsId, KEY_ATTEMPTS_PER_CALLER, KEY_ATTEMPTS_WINDOW_MS);
    if (window === undefined) {
        return 'Too many attempts, please try again later';
    }
    let profile: any;
    try {
        profile = await getUserSelections(key, 'profile', 'PDA-Alerts', TORN_TIMEOUT_MS);
    } catch (e) {
        profile = { error: { error: `${e}` } };
    }
    const mismatch = profile.error ? INVALID_KEY_ERRORS.includes(profile.error.code) : profile.player_id !== id;
    if (mismatch) {
        return `User id & key mismatch`;
    }
    await returnRateLimitSlot(attemptsId, window, KEY_ATTEMPTS_WINDOW_MS);
    if (profile.error) {
        logger.warn(`Backup key not checked: ${JSON.stringify(profile.error)}`);
        return 'Torn could not check your key, please try again later';
    }

    return null;
}
