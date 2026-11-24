import { BASIC_LEVEL, StoredResult, isRecord, isTask, levelFrom } from "./badges";

export const BASIC_GRANT = "basic";

export interface Grant {
  level: number;
  tasks: string[];
  needs: string[];
}

export type Grants = Record<string, Grant>;

export function grantsFrom(raw: unknown): Grants | undefined {
  if (!isRecord(raw)) return undefined;
  const grants: Grants = {};
  for (const [id, grant] of Object.entries(raw)) {
    if (!/^[a-z]{1,20}$/.test(id) || !isRecord(grant)) return undefined;
    const { level, tasks, needs } = grant;
    if (typeof level !== "number" || levelFrom(level) !== level || level < BASIC_LEVEL) return undefined;
    if (!Array.isArray(tasks) || tasks.length === 0 || !tasks.every(isTask)) return undefined;
    if (!Array.isArray(needs) || !needs.every((need) => typeof need === "string" && need in grants)) return undefined;
    grants[id] = { level, tasks, needs };
  }
  return grants[BASIC_GRANT]?.level === BASIC_LEVEL ? grants : undefined;
}

export function heldGrants(doc: { basic?: unknown; grants?: unknown } | undefined): string[] {
  const held = isRecord(doc?.grants) ? Object.keys(doc.grants) : [];
  return doc?.basic === undefined ? held : [BASIC_GRANT, ...held];
}

export function dueGrants(
  grants: Grants,
  results: Record<string, StoredResult> | undefined,
  held: string[],
  level: number
): string[] {
  const have = new Set(held);
  const due: string[] = [];
  for (const [id, grant] of Object.entries(grants)) {
    if (have.has(id) || grant.level > level) continue;
    if (!grant.tasks.every((task) => results?.[task] !== undefined)) continue;
    if (!grant.needs.every((need) => have.has(need))) continue;
    have.add(id);
    due.push(id);
  }
  return due;
}

export interface Requires {
  badges: string[];
  tasks: string[];
}

export function requiresFrom(raw: unknown, grants: Grants): Record<string, Requires> | undefined {
  if (!isRecord(raw)) return undefined;
  const requires: Record<string, Requires> = {};
  for (const [task, needs] of Object.entries(raw)) {
    if (!isTask(task) || !isRecord(needs)) return undefined;
    const { badges, tasks } = needs;
    if (!Array.isArray(badges) || !badges.every((id) => typeof id === "string" && id in grants)) return undefined;
    if (!Array.isArray(tasks) || !tasks.every(isTask)) return undefined;
    requires[task] = { badges, tasks };
  }
  return requires;
}

export function unmetRequires(
  requires: Requires | undefined,
  results: Record<string, StoredResult> | undefined,
  held: string[]
): string[] {
  if (requires === undefined) return [];
  return [
    ...requires.badges.filter((id) => !held.includes(id)),
    ...requires.tasks.filter((task) => results?.[task] === undefined),
  ];
}

export function grantWrites(due: string[], at: number): Record<string, unknown> {
  const others = due.filter((id) => id !== BASIC_GRANT);
  return {
    ...(due.includes(BASIC_GRANT) ? { [BASIC_GRANT]: { at } } : {}),
    ...(others.length > 0 ? { grants: Object.fromEntries(others.map((id) => [id, { at }])) } : {}),
  };
}
