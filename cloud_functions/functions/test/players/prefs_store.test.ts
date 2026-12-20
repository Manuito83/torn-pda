import { test } from "node:test";
import * as assert from "node:assert/strict";
import { knownPrefs, tooBigMessage, withoutScriptKeys } from "../../src/players/prefs_store";

test("unknown and null settings are left out", () => {
  assert.deepEqual(knownPrefs({ pda_shortcutTile: "both", pda_userScriptsList: null, pda_other: "x" }), { pda_shortcutTile: "both" });
});

test("size limit per setting", () => {
  const scripts = (megas: number) => JSON.stringify([{ name: "Big", source: "x".repeat(megas * 1024 * 1024) }]);
  assert.equal(tooBigMessage({ pda_userScriptsList: scripts(20), pda_targetsList: ["x".repeat(2 * 1024 * 1024)] }), undefined);
  assert.match(tooBigMessage({ pda_userScriptsList: scripts(25) }), /user scripts/);
  assert.match(tooBigMessage({ pda_targetsList: ["x".repeat(5 * 1024 * 1024)] }), /targets/);
});

test("script keys are emptied", () => {
  const list = JSON.stringify([{ name: "A", customApiKey: "k" }, { name: "B" }, null]);
  assert.deepEqual(JSON.parse(withoutScriptKeys(list)), [{ name: "A", customApiKey: "" }, { name: "B", customApiKey: "" }]);
  assert.equal(withoutScriptKeys("not json"), undefined);
  assert.equal(withoutScriptKeys('{"customApiKey":"k"}'), undefined);
});
