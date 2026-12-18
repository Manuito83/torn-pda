import { inTime } from "../shared/helpers";
import { Analytics, analyticsClient, propertyDay, zoneName } from "./analytics";
import { crashes } from "./crashes";
import { alertDelivery } from "./delivery";
import { adoption, errors, explore, profile } from "./features";
import { firestore, Store } from "./firestore";
import { Api } from "./google";
import { closures, destinations, estimate, pilots, travel } from "./players";
import { liveReleases, releaseStarts } from "./releases";
import { CAUSE_CHARS, serverLoad } from "./server";
import { stockFlags } from "./stock";
import { appStore } from "./stores";
import { countries, devices, events, flight, heat, retention, users, versions } from "./usage";

const SECTION_MS = 90000;

export interface Sources {
  now: number;
  project: string;
  api: Api;
  ga: Analytics;
  pda: Store;
  lite: Store;
}

export type Sections = Record<string, () => Promise<unknown>>;

export interface Config {
  project: string;
  // Analytics property and Lite project
  analytics: string;
  lite: string;
}

export function sources(api: Api, config: Config, now: number): Sources {
  return {
    now, api,
    project: config.project,
    ga: analyticsClient(api, config.analytics),
    pda: firestore(api, config.project),
    lite: firestore(api, config.lite),
  };
}

export interface Block {
  block: "daily" | "hourly";
  updated: string;
  data: Record<string, unknown>;
  errors: string[];
  // Why each of those failed
  causes: Record<string, string>;
}

// A bad source spares the rest
export async function collect(block: Block["block"], now: number, sections: Sections,
  failed: (name: string, error: unknown) => void, budgetMs = Infinity): Promise<Block> {
  const result: Block = { block, updated: new Date(now).toISOString(), data: {}, errors: [], causes: {} };
  const end = Date.now() + budgetMs;
  // In turn, Analytics limits parallel requests
  for (const [name, section] of Object.entries(sections)) {
    const waitMs = Math.max(0, Math.min(SECTION_MS, end - Date.now()));
    try {
      result.data[name] = await inTime(section(), waitMs, `No answer in ${waitMs} ms`);
    } catch (error) {
      failed(name, error);
      result.data[name] = null;
      result.errors.push(name);
      result.causes[name] = String(error).slice(0, CAUSE_CHARS);
    }
  }
  return result;
}

export function dailySections({ now, project, api, ga, pda, lite }: Sources): Sections {
  return {
    zone: async () => zoneName(now, await ga.timeZone()),
    users: () => users(ga, now),
    versions: () => versions(ga, now),
    countries: () => countries(ga),
    heat: () => heat(ga),
    events: () => events(ga, now),
    explore: () => explore(ga, now),
    adoption: () => adoption(ga),
    retention: () => retention(ga, now),
    devices: () => devices(ga),
    profile: () => profile(ga),
    errors: () => errors(ga),
    flight: () => flight(ga),
    crashes: async () => crashes(api, project, await releaseStarts(ga, now)),
    store: () => appStore(ga),
    closures: async () => ({ pda: await closures(pda), lite: await closures(lite) }),
    destinations: () => destinations(pda, now),
    pilots: () => pilots(pda),
  };
}

export function hourlySections({ now, project, api, ga, pda, lite }: Sources): Sections {
  return {
    day: async () => propertyDay(now, await ga.timeZone()),
    estimate: () => estimate(pda, lite, now),
    travel: () => travel(pda, now),
    stockFlags: () => stockFlags(api, project),
    server: () => serverLoad(api, project, now),
    delivery: () => alertDelivery(api, project, pda, now),
    releases: () => liveReleases(ga, now),
  };
}
