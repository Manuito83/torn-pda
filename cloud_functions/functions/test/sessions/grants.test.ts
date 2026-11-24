import { test } from "node:test";
import * as assert from "node:assert/strict";
import { StoredResult } from "../../src/sessions/badges";
import {
  Grants, dueGrants, grantWrites, grantsFrom, heldGrants, requiresFrom, unmetRequires,
} from "../../src/sessions/grants";

const result: StoredResult = { score: 80, end: 9000, extra: 0, mark: "00ff00ff00ff00ff", format: 2, at: 1 };
const done = (...tasks: string[]) => Object.fromEntries(tasks.map((task) => [task, result]));

const grants: Grants = {
  basic: { level: 2, tasks: ["a", "b"], needs: [] },
  x: { level: 3, tasks: ["c"], needs: ["basic"] },
  y: { level: 3, tasks: ["d"], needs: ["basic"] },
  z: { level: 3, tasks: ["e", "f"], needs: ["basic", "x", "y"] },
  w: { level: 4, tasks: ["g"], needs: ["z"] },
};

test("the grants table must be well formed", () => {
  assert.deepEqual(grantsFrom(grants), grants);
  const bad: unknown[] = [
    undefined,
    [],
    { x: grants.x },
    { basic: { ...grants.basic, level: 3 } },
    { basic: { ...grants.basic, level: 1 } },
    { basic: grants.basic, x: { ...grants.x, tasks: [] } },
    { basic: grants.basic, x: { ...grants.x, needs: ["later"] }, later: grants.y },
    { basic: grants.basic, x: { ...grants.x, level: 5 } },
    { basic: grants.basic, X: grants.x },
    { basic: grants.basic, x: { ...grants.x, tasks: ["c d"] } },
  ];
  for (const raw of bad) assert.equal(grantsFrom(raw), undefined, JSON.stringify(raw));
});

test("a badge needs all its tasks", () => {
  assert.deepEqual(dueGrants(grants, done("a"), [], 4), []);
  assert.deepEqual(dueGrants(grants, done("a", "b"), [], 2), ["basic"]);
  assert.deepEqual(dueGrants(grants, done("a", "b"), ["basic"], 2), []);
});

test("earlier badges come first, even in one go", () => {
  const all = done("a", "b", "c", "d", "e", "f");
  assert.deepEqual(dueGrants(grants, all, [], 3), ["basic", "x", "y", "z"]);
  assert.deepEqual(dueGrants(grants, done("c", "d", "e", "f"), [], 3), []);
  assert.deepEqual(dueGrants(grants, done("e", "f", "d"), ["basic", "x"], 3), ["y", "z"]);
});

test("a badge above the player's level waits", () => {
  const all = done("a", "b", "c", "d", "e", "f", "g");
  assert.deepEqual(dueGrants(grants, all, [], 1), []);
  assert.deepEqual(dueGrants(grants, all, [], 2), ["basic"]);
  assert.deepEqual(dueGrants(grants, all, ["basic", "x", "y", "z"], 3), []);
  assert.deepEqual(dueGrants(grants, all, ["basic", "x", "y", "z"], 4), ["w"]);
});

test("a task waits for its badges and tasks", () => {
  const requires = requiresFrom({ e: { badges: ["x"], tasks: ["d"] }, g: { badges: ["z"], tasks: [] } }, grants);
  assert.ok(requires !== undefined);
  assert.deepEqual(unmetRequires(requires.e, undefined, []), ["x", "d"]);
  assert.deepEqual(unmetRequires(requires.e, done("d"), ["basic"]), ["x"]);
  assert.deepEqual(unmetRequires(requires.e, done("d"), ["x"]), []);
  assert.deepEqual(unmetRequires(requires.c, undefined, []), []);
  const bad: unknown[] = [undefined, { e: { badges: ["nope"], tasks: [] } }, { e: { badges: [], tasks: ["a b"] } }, { e: [] }];
  for (const raw of bad) assert.equal(requiresFrom(raw, grants), undefined, JSON.stringify(raw));
});

test("the basic badge keeps its own field", () => {
  assert.deepEqual(grantWrites(["basic", "x"], 5), { basic: { at: 5 }, grants: { x: { at: 5 } } });
  assert.deepEqual(grantWrites(["y"], 6), { grants: { y: { at: 6 } } });
  assert.deepEqual(grantWrites([], 6), {});
  assert.deepEqual(heldGrants({ basic: { at: 5 }, grants: { x: { at: 5 } } }), ["basic", "x"]);
  assert.deepEqual(heldGrants({ grants: "x" }), []);
  assert.deepEqual(heldGrants(undefined), []);
});
