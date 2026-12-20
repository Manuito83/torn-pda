import { logger } from "firebase-functions/v2";
import { PassContext, ProfileCheck, SweepGroup, TORN_WAIT_MS, evaluateAlerts, fitsHeader, readStats, readsV2 } from "../pass";
import { countTornErrors, countsLine } from "../effects";
import { TIME_UNITS, fieldAt, hasFields } from "../torn_v2";
import { TOO_MANY_REQUESTS } from "../../shared/torn_api";
import type { SweeperControl } from "./control";
import { decode, encode } from "./thread_pool";

const IP_BLOCKED = 8;
// Torn caches each answer about 30s
const SLACK_S = 35;
const COUNTDOWN = /fulltime$|time_left$|cooldown/;
const TIME_IN_TEXT = /(\d+) (day|hour|minute|second)s?(, | and )?/g;
const FIELDS = [
  "player_id", "name", "faction.faction_id", "last_action.status",
  "status.state", "status.color", "status.until", "states.hospital_timestamp",
  ...["energy", "nerve", "happy", "life"].flatMap((bar) => [`${bar}.current`, `${bar}.maximum`, `${bar}.fulltime`]),
  "chain.cooldown", "cooldowns.drug", "cooldowns.medical", "cooldowns.booster",
  "travel.destination", "travel.timestamp", "travel.departed", "travel.time_left",
  "manual_labor", "intelligence", "endurance",
];
const LISTS = { messages: ["name", "title", "seen", "read"], events: ["event"] };
// Written from our clock, not Torn's
const OWN_CLOCK = ["verifiedAt", "abroadLandingTs"];

const near = (a: unknown, b: unknown) => typeof a === "number" && typeof b === "number" && Math.abs(a - b) <= SLACK_S;

const withoutTags = (html: unknown) => String(html).replace(/<[^>]*>/g, "").replace(/\s+/g, " ").trim();

function secondsIn(text: string): number {
  const sizes = new Map(TIME_UNITS);
  return [...text.matchAll(TIME_IN_TEXT)].reduce((sum, [, amount, unit]) => sum + Number(amount) * (sizes.get(unit) ?? 0), 0);
}

function sameRaceIcon(a = "", b = ""): boolean {
  return a.replace(TIME_IN_TEXT, "") === b.replace(TIME_IN_TEXT, "") && near(secondsIn(a), secondsIn(b));
}

// Names of fields, never ids or values
export function fieldDifferences(v1: any, v2: any): { changed: Set<string>; absent: Set<string> } {
  const changed = new Set<string>();
  const absent = new Set<string>();
  const compare = (field: string, a: any, b: any) => {
    if (b === undefined) {
      absent.add(field);
    } else if (field === "events.event" ? withoutTags(a) !== withoutTags(b) : COUNTDOWN.test(field) ? !near(a, b) : a !== b) {
      changed.add(field);
    }
  };
  for (const field of FIELDS) compare(field, fieldAt(v1, field), fieldAt(v2, field));
  if (v2.race_timed === undefined) absent.add("race time");
  if (v2.icons === undefined) absent.add("icons");
  else for (const icon of ["icon17", "icon18"]) if (!sameRaceIcon(v1.icons?.[icon], v2.icons[icon])) changed.add(icon);
  for (const [list, keys] of Object.entries(LISTS)) {
    const theirs = v2[list];
    if (theirs === undefined) {
      absent.add(list);
      continue;
    }
    const ours = v1[list] ?? {};
    const shared = Object.keys(theirs).filter((id) => id in ours);
    if (shared.length !== Object.keys(theirs).length || shared.length !== Object.keys(ours).length) changed.add(`${list}.ids`);
    for (const id of shared) for (const key of keys) compare(`${list}.${key}`, ours[id][key], theirs[id][key]);
  }
  return { changed, absent };
}

function stateText(update: Record<string, any> = {}): string {
  const value = (key: string) => {
    if (OWN_CLOCK.includes(key)) return Boolean(update[key]);
    return Array.isArray(update[key]) ? [...update[key]].sort() : update[key];
  };
  return JSON.stringify(Object.keys(update).sort().map((key) => [key, value(key)]));
}

// Both start from the same saved state
export function alertDifferences(player: any, v1: any, v2: any, context: PassContext) {
  const saved = encode({ ...player, uid: "v2 shadow" });
  const skipped: string[] = [];
  const fromV1 = evaluateAlerts(v1, decode(saved), context, () => true);
  const fromV2 = evaluateAlerts(v2, decode(saved), context, ({ name, needs }) => {
    const reliable = hasFields(v2, needs);
    if (!reliable) skipped.push(name);
    return reliable;
  });
  const pairs = fromV1.map((one) => ({ name: one.name, one, other: fromV2.find(({ name }) => name === one.name) }));
  return {
    alerts: pairs
      .filter(({ one, other }) => JSON.stringify(one.notification) !== JSON.stringify(other?.notification))
      .map(({ name }) => name),
    state: pairs
      .filter(({ one, other }) => stateText(one.firestoreUpdate) !== stateText(other?.firestoreUpdate))
      .map(({ name }) => name),
    skipped,
  };
}

function situations(v1: any, nowS: number): Record<string, boolean> {
  return {
    "flying": v1.travel?.time_left > 0,
    "abroad": v1.status?.state === "Abroad",
    "hospital": v1.states?.hospital_timestamp > nowS,
    "racing": Boolean(v1.icons?.icon17),
    "bars filling": ["energy", "nerve", "happy", "life"].some((bar) => v1[bar]?.current < v1[bar]?.maximum),
    "cooldowns": Object.values<any>(v1.cooldowns ?? {}).some((left) => left > 0),
    "chain cooldown": v1.chain?.cooldown > 0,
    "new messages": Object.keys(v1.messages ?? {}).length > 0,
    "new events": Object.keys(v1.events ?? {}).length > 0,
  };
}

function pickPlayers(groups: SweepGroup[], count: number, v2Percent: number): Set<string> {
  const left = groups.flatMap((group) => group.subscribers);
  const picked = new Set<string>();
  while (picked.size < count && left.length > 0) {
    const at = Math.floor(Math.random() * left.length);
    const player = left[at];
    left[at] = left[left.length - 1];
    left.pop();
    if (fitsHeader(player.apiKey) && !readsV2(player, { uid: player.uid, v2Percent })) picked.add(player.uid);
  }
  return picked;
}

function countAll(counts: Record<string, number>, names: Iterable<string>) {
  for (const name of names) counts[name] = (counts[name] ?? 0) + 1;
}

// Asks v2 after v1, only to compare
export function withV2Shadow(
  check: ProfileCheck,
  groups: SweepGroup[],
  control: Pick<SweeperControl, "v2_shadow_count" | "v2_percent" | "max_ip_blocks" | "max_rate_limits">
): { check: ProfileCheck; finish: () => Promise<void> } {
  if (control.v2_shadow_count === 0) return { check, finish: async () => undefined };

  const picked = pickPlayers(groups, control.v2_shadow_count, control.v2_percent);
  const total = picked.size;
  const comparisons: Promise<void>[] = [];
  const v2Errors: any[] = [];
  const seen: Record<string, number> = {};
  const [changed, absent, alerts, state, skipped]: Record<string, number>[] = [{}, {}, {}, {}, {}];
  let [compared, same, v1Failed, held, rateLimits, ipBlocks] = [0, 0, 0, 0, 0, 0];

  const countLimits = (error: any) => {
    if (error?.code === TOO_MANY_REQUESTS) rateLimits++;
    if (error?.code === IP_BLOCKED) ipBlocks++;
  };

  const countCrash = (e: any) => {
    v2Errors.push({ error: `failed ${e?.name}` });
  };

  const compare = async (player: any, v1: any, context: PassContext) => {
    const v2 = await readStats(player.apiKey, true, TORN_WAIT_MS);
    if (v2.error) {
      countLimits(v2.error);
      v2Errors.push({ code: v2.error.code, error: String(v2.error.error ?? "unknown").slice(0, 40) });
      return;
    }
    const fields = fieldDifferences(v1, v2);
    const outcome = alertDifferences(player, v1, v2, context);
    const now = situations(v1, Math.floor(Date.now() / 1000));
    compared++;
    countAll(seen, Object.keys(now).filter((name) => now[name]));
    countAll(changed, fields.changed);
    countAll(absent, fields.absent);
    countAll(alerts, outcome.alerts);
    countAll(state, outcome.state);
    countAll(skipped, outcome.skipped);
    if (Object.values({ ...fields, ...outcome }).every((names) => [...names].length === 0)) same++;
  };

  return {
    check: async (subscriber, context, keyTracking, effects) => {
      let chosen = picked.delete(subscriber.uid);
      let before: any;
      try {
        // The checks change the player
        if (chosen) before = decode(encode(subscriber));
      } catch {
        chosen = false;
      }
      let v1: any;
      const onStats = (stats: any) => {
        v1 = stats;
      };
      const result = await check(subscriber, context, keyTracking, chosen && effects ? { ...effects, onStats } : effects);
      countLimits(result?.tornError);
      if (!chosen) return result;
      if (!v1 || v1.error) v1Failed++;
      else if (rateLimits > control.max_rate_limits || ipBlocks > control.max_ip_blocks) held++;
      else comparisons.push(compare(before, v1, context).catch(countCrash));
      return result;
    },
    finish: async () => {
      await Promise.all(comparisons);
      const notTried = total - compared - v2Errors.length - v1Failed - held;
      logger.info(
        `V2 shadow: ${compared} of ${total} compared, ${same} same, fields changed ${countsLine(changed)}, ` +
        `fields absent ${countsLine(absent)}, alerts changed ${countsLine(alerts)}, state changed ${countsLine(state)}, ` +
        `alerts skipped ${countsLine(skipped)}, v2 only errors ${countsLine(countTornErrors(v2Errors))}, ` +
        `v1 failed ${v1Failed}, held by limits ${held}, not tried ${notTried}, players ${countsLine(seen)}`
      );
    },
  };
}
