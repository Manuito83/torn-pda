import { ranked } from "./analytics";
import { Store } from "./firestore";

const DAY_MS = 24 * 60 * 60 * 1000;
const HOUR_MS = 60 * 60 * 1000;
// Same window as the monthly closure
const WINDOW_MS = 30 * DAY_MS;
const TRAVEL_STEPS = 84;
const PARALLEL = 6;

// Players and Lite records seen lately
export async function estimate(pda: Store, lite: Store, now: number) {
  return {
    pda: await pda.count("players", [["lastActive", "GREATER_THAN_OR_EQUAL", now - WINDOW_MS]]),
    lite: await lite.count("activity", [["lastActive", "GREATER_THAN_OR_EQUAL", new Date(now - WINDOW_MS)]]),
  };
}

// Month, distinct players, documents
export async function closures(store: Store) {
  const docs = await store.find("metrics");
  return docs.filter((doc) => /^\d{4}-\d{2}$/.test(doc.id)).sort((a, b) => a.id.localeCompare(b.id))
    .map((doc) => [doc.id, doc.data.playerIds, doc.data.documents]);
}

// Every two hours for a week
export async function travel(store: Store, now: number) {
  // Past reads need whole minutes
  const end = Math.floor((now - 2 * 60 * 1000) / 60000) * 60000;
  const times = Array.from({ length: TRAVEL_STEPS }, (_, index) => end - (TRAVEL_STEPS - 1 - index) * 2 * HOUR_MS);
  const points: [string, number][] = [];
  for (let start = 0; start < times.length; start += PARALLEL) {
    points.push(...await Promise.all(times.slice(start, start + PARALLEL).map(async (time): Promise<[string, number]> => {
      const flying = await store.count("players",
        [["travelTimeArrival", "GREATER_THAN", Math.floor(time / 1000)]], new Date(time));
      return [new Date(time).toISOString(), flying];
    })));
  }
  return points;
}

// Reads every travelling player, once daily
export async function destinations(store: Store, now: number) {
  const flying = await store.find("players", {
    where: [["travelTimeArrival", "GREATER_THAN", Math.floor(now / 1000)]], select: ["travelDestination"],
  });
  return {
    at: new Date(now).toISOString(),
    places: ranked(flying.map((doc) => [doc.data.travelDestination ?? "", 1]), 20),
  };
}

export async function feedback(store: Store, now: number) {
  const docs = await store.find("feedback", {
    select: ["title", "status", "votesCount", "visibility", "createdAt"],
  });
  const count = (status: string) => docs.filter((doc) => doc.data.status === status).length;
  const top = docs.filter((doc) => doc.data.status === "open" && doc.data.visibility === "public")
    .sort((a, b) => (b.data.votesCount ?? 0) - (a.data.votesCount ?? 0)).slice(0, 8);
  const month = (ms: number) => new Date(ms).toISOString().slice(0, 7);
  const date = new Date(now);
  // Twelve full months
  const months = Array.from({ length: 12 }, (_, index) =>
    month(Date.UTC(date.getUTCFullYear(), date.getUTCMonth() - 12 + index, 1)));
  return {
    open: count("open"),
    completed: count("completed"),
    declined: count("declined"),
    top: top.map((doc) => [doc.data.title, doc.data.votesCount ?? 0]),
    perMonth: months.map((key) =>
      [key, docs.filter((doc) => doc.data.createdAt && month(doc.data.createdAt) === key).length]),
  };
}

export async function pilots(store: Store) {
  const docs = await store.find("badges", { where: [["basic.at", "GREATER_THAN", 0]], limit: 50 });
  return docs.map(({ data }) => ({
    name: data.name ?? "?",
    grants: Object.keys(data.grants ?? {}).sort(),
    minutes: Math.floor((data.free?.seconds ?? 0) / 60),
    races: Object.keys(data.races ?? {}).length,
  }));
}
