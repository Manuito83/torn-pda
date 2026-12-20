import { logger } from "firebase-functions/v2";
import { getFactionMembers } from "../shared/torn_api";
import { recentlyVerified } from "../players/verified_players";

const LIST_KEPT_MS = 5 * 60 * 1000;

// Undefined when Torn sent no list
export function readMemberIds(response: any): Set<number> | undefined {
    const members = response?.members;
    if (typeof members !== "object" || members === null) return undefined;
    // v2 list, v1 map by id
    const ids = Array.isArray(members) ? members.map((member) => member?.id) : Object.keys(members).map(Number);
    const valid = ids.filter((id) => Number.isSafeInteger(id));
    return valid.length > 0 ? new Set(valid) : undefined;
}

// Without a list, only recently verified players
export function currentMembers<Member extends { verifiedPlayerId: any; verifiedAt: any }>(
    players: Member[], memberIds: Set<number> | undefined, now: number): Member[] {
    return players.filter((player) =>
        memberIds ? memberIds.has(player.verifiedPlayerId) : recentlyVerified(player, now));
}

export async function fetchMemberIds(factionId: number, apiKey: string, timeoutMs: number) {
    try {
        const response = await getFactionMembers(factionId, apiKey, timeoutMs);
        const memberIds = readMemberIds(response);
        if (!memberIds) logger.warn(`Members of faction ${factionId}: ${response?.error?.error ?? "no list"}`);
        return memberIds;
    } catch (e) {
        logger.warn(`Members of faction ${factionId}: ${e}`);
        return undefined;
    }
}

export function keptMemberIds(fetchIds = fetchMemberIds) {
    const kept = new Map<number, { memberIds: Set<number>; at: number }>();
    return async (factionId: number, apiKey: string, timeoutMs: number, now = Date.now()) => {
        const last = kept.get(factionId);
        if (last && now - last.at < LIST_KEPT_MS) return last.memberIds;
        const memberIds = await fetchIds(factionId, apiKey, timeoutMs);
        if (memberIds) kept.set(factionId, { memberIds, at: now });
        return memberIds;
    };
}
