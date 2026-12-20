const HOSPITAL_ICON = "15";
const FIRST_LIKELY_TIMESTAMP = 1e9;
export const TIME_UNITS: [string, number][] = [["day", 86400], ["hour", 3600], ["minute", 60], ["second", 1]];
const HAS_TIME = /\d+ (day|hour|minute|second)/i;

function num(value: unknown): number | undefined {
  const parsed = typeof value === "string" && value.trim() !== "" ? Number(value) : value;
  return typeof parsed === "number" && Number.isFinite(parsed) ? parsed : undefined;
}

// Null is how v2 says none
const numOrNone = (value: unknown) => (value === null ? 0 : num(value));

function text(value: unknown): string | undefined {
  if (typeof value === "string") return value;
  return Number.isSafeInteger(value) ? String(value) : undefined;
}

function flag(value: unknown): 0 | 1 | undefined {
  if (value === true || value === 1 || value === "1" || value === "true") return 1;
  if (value === false || value === 0 || value === "0" || value === "false") return 0;
  return undefined;
}

// Undefined when any field is missing
function complete<T extends object>(fields: T): T | undefined {
  return Object.values(fields).includes(undefined) ? undefined : fields;
}

// One bad entry spoils the list
function byId<T>(list: unknown, entry: (item: any) => T | undefined, prefix = ""): Record<string, T> | undefined {
  if (!Array.isArray(list)) return undefined;
  const entries = list.map((item) => ({ id: text(item?.id), value: entry(item ?? {}) }));
  if (entries.some(({ id, value }) => !id || value === undefined)) return undefined;
  return Object.fromEntries(entries.map(({ id, value }) => [`${prefix}${id}`, value]));
}

function timeLeft(seconds: number): string {
  let rest = Math.max(0, seconds);
  const parts: string[] = [];
  for (const [unit, size] of TIME_UNITS) {
    const amount = Math.floor(rest / size);
    rest -= amount * size;
    if (amount > 0) parts.push(`${amount} ${unit}${amount === 1 ? "" : "s"}`);
  }
  if (parts.length < 2) return parts[0] ?? "0 seconds";
  return `${parts.slice(0, -1).join(", ")} and ${parts[parts.length - 1]}`;
}

// v1 ends the text with the time
function iconText(icon: any, nowS: number): string | undefined {
  if (!text(icon.title)) return undefined;
  const label = [text(icon.title), text(icon.description)]
    .filter(Boolean)
    .join(" - ")
    .replace(/<br\s*\/?>/gi, " - ")
    .replace(/<[^>]*>/g, "");
  const until = num(icon.until);
  return until && !HAS_TIME.test(label) ? `${label} - ${timeLeft(until - nowS)}` : label;
}

// Undefined when a race shows no time
function raceTimed(raceIcon = ""): true | undefined {
  return raceIcon.includes("Currently racing") && !HAS_TIME.test(raceIcon) ? undefined : true;
}

function barFrom(bar: any) {
  const [current, maximum] = [num(bar?.current), num(bar?.maximum)];
  if (current === undefined || maximum === undefined || maximum <= 0) return undefined;
  return { current, maximum, fulltime: current >= maximum ? 0 : num(bar.full_time) };
}

function chainFrom(chain: any, nowS: number) {
  if (chain === null) return { cooldown: 0 };
  const cooldown = num(chain?.cooldown);
  if (cooldown === undefined) return undefined;
  return { cooldown: cooldown >= FIRST_LIKELY_TIMESTAMP ? Math.max(0, cooldown - nowS) : cooldown };
}

function travelFrom(travel: any) {
  const converted = complete({
    destination: text(travel?.destination) || undefined,
    timestamp: numOrNone(travel?.arrival_at),
    departed: numOrNone(travel?.departed_at),
    time_left: num(travel?.time_left),
  });
  if (!converted) return undefined;
  const flying = converted.time_left !== undefined && converted.time_left > 0;
  return flying && !(converted.timestamp && converted.departed) ? undefined : converted;
}

function hospitalFrom(status: any, icons: unknown) {
  let until = num(status?.until);
  if (status?.state !== "Hospital") {
    if (!text(status?.state) || !Array.isArray(icons) || !icons.every((icon) => text(icon?.id))) return undefined;
    const icon = icons.find(({ id }) => text(id) === HOSPITAL_ICON);
    if (!icon) return { hospital_timestamp: 0 };
    until = num(icon.until);
  }
  return until ? { hospital_timestamp: until } : undefined;
}

// v1 shape, unreliable fields stay undefined
export function statsFromV2(body: any, nowS: number) {
  const { profile, bars, travel, icons, cooldowns, messages, events, workstats } = body;
  if (profile === undefined && body.player_id !== undefined) {
    return { error: { error: "Torn v2 answered a v1 profile" } };
  }
  const iconTexts = byId(icons, (icon) => iconText(icon, nowS), "icon");
  return {
    player_id: num(profile?.id),
    name: text(profile?.name) || undefined,
    faction: complete({ faction_id: numOrNone(profile?.faction_id) }),
    status: complete({
      state: text(profile?.status?.state) || undefined,
      color: text(profile?.status?.color),
      until: numOrNone(profile?.status?.until),
    }),
    states: hospitalFrom(profile?.status, icons),
    last_action: complete({ status: text(profile?.last_action?.status) || undefined }),
    energy: barFrom(bars?.energy),
    nerve: barFrom(bars?.nerve),
    happy: barFrom(bars?.happy),
    life: barFrom(bars?.life),
    chain: chainFrom(bars?.chain, nowS),
    travel: travelFrom(travel),
    cooldowns: { drug: num(cooldowns?.drug), medical: num(cooldowns?.medical), booster: num(cooldowns?.booster) },
    icons: iconTexts,
    race_timed: raceTimed(iconTexts?.icon17),
    messages: byId(messages, ({ sender, topic, seen, read }) =>
      complete({ name: text(sender?.name) ?? "", title: text(topic), seen: flag(seen), read: flag(read) })
    ),
    events: byId(events, ({ event }) => complete({ event: text(event) })),
    manual_labor: num(workstats?.manual_labor),
    intelligence: num(workstats?.intelligence),
    endurance: num(workstats?.endurance),
    server_time: nowS,
  };
}

// Paths like "cooldowns.drug"
export const fieldAt = (userStats: any, path: string): any => path.split(".").reduce((value, key) => value?.[key], userStats);

export function hasFields(userStats: any, paths: string[]): boolean {
  return paths.every((path) => fieldAt(userStats, path) !== undefined);
}
