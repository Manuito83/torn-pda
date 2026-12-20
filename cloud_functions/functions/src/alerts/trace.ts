import { playerHash } from "./effects";
import type { Subscriber } from "./subscriber";

export interface TraceBefore {
  state: Record<string, unknown>;
  subs: string[];
  knownEvents: Set<string>;
  knownMessages: Set<string>;
}

// Same players on both sides
export function inSample(uid: string, percent: number): boolean {
  if (!(percent > 0)) return false;
  return parseInt(playerHash(uid).slice(0, 8), 16) % 10000 < percent * 100;
}

const count = (value: unknown) =>
  Array.isArray(value) ? value.length : typeof value === "object" && value !== null ? Object.keys(value).length : 0;

const orNull = (value: unknown) => (value === undefined ? null : value);

// Read before the checks change it
export function traceBefore(subscriber: Subscriber, subs: string[]): TraceBefore {
  return {
    state: {
      eFull: orNull(subscriber.energyLastCheckFull),
      nFull: orNull(subscriber.nerveLastCheckFull),
      lFull: orNull(subscriber.lifeLastCheckFull),
      hosp: orNull(subscriber.hospitalLastStatus),
      drugs: orNull(subscriber.drugsInfluence),
      medical: orNull(subscriber.medicalInfluence),
      booster: orNull(subscriber.boosterInfluence),
      race: orNull(subscriber.racingSent),
      km: count(subscriber.knownMessages),
      ke: count(subscriber.knownEvents),
      tta: orNull(subscriber.travelTimeArrival),
      abroad: orNull(subscriber.abroadLandingTs),
      abroadSent: count(subscriber.abroadIntervalsSent),
      restocks: count(subscriber.restockActiveAlerts),
      shops: count(subscriber.cityShopActiveAlerts),
      shares: count(subscriber.stockMarketShares),
      work: [subscriber.workStatsManualLaborTarget, subscriber.workStatsIntelligenceTarget, subscriber.workStatsEnduranceTarget]
        .filter((target) => Number(target) > 0).length,
    },
    subs,
    knownEvents: new Set(Array.isArray(subscriber.knownEvents) ? subscriber.knownEvents : []),
    knownMessages: new Set(Array.isArray(subscriber.knownMessages) ? subscriber.knownMessages : []),
  };
}

// Numbers, states and counts only
export function traceLine(
  who: string,
  uid: string,
  atMs: number,
  before: TraceBefore,
  outcome: { userStats?: any; failed?: boolean },
  sent: string[]
): string {
  const stats = outcome.userStats;
  const bar = (b: any) => [b?.current ?? null, b?.maximum ?? null];
  const body: Record<string, unknown> = {};
  if (stats && !stats.error) {
    const events = typeof stats.events === "object" && stats.events !== null ? Object.keys(stats.events) : [];
    const messages: [string, any][] =
      typeof stats.messages === "object" && stats.messages !== null ? Object.entries(stats.messages) : [];
    body.torn = {
      e: bar(stats.energy),
      n: bar(stats.nerve),
      l: bar(stats.life),
      st: stats.status?.state ?? null,
      su: stats.status?.until ?? null,
      ht: stats.states?.hospital_timestamp ?? null,
      on: stats.last_action?.status ?? null,
      tr: [stats.travel?.destination ?? null, stats.travel?.timestamp ?? null, stats.travel?.time_left ?? null],
      cd: [stats.cooldowns?.drug ?? null, stats.cooldowns?.medical ?? null, stats.cooldowns?.booster ?? null],
      r17: stats.icons?.icon17 ? 1 : 0,
      r18: stats.icons?.icon18 ? 1 : 0,
      ev: events.length,
      evNew: events.filter((key) => !before.knownEvents.has(key)).length,
      msg: messages.length,
      msgNew: messages.filter(([key, m]) => m?.seen === 0 && m?.read === 0 && !before.knownMessages.has(key)).length,
      srv: stats.server_time ?? null,
    };
  } else if (stats?.error) {
    const code = stats.error.code;
    body.err = typeof code === "number" ? code : String(stats.error.error ?? "unknown").slice(0, 40);
  }
  if (outcome.failed) body.failed = 1;
  body.state = before.state;
  body.subs = before.subs;
  body.sent = sent.map((what) => what.replace(/^Alerts /, ""));
  return `Alert trace: ${who} ${playerHash(uid)} ${new Date(atMs).toISOString()} ${JSON.stringify(body)}`;
}
