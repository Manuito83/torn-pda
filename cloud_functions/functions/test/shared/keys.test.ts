import { afterEach, test } from "node:test";
import * as assert from "node:assert/strict";
import { territoryMapKey, tornKey } from "../../src/shared/keys";

afterEach(() => {
  delete process.env.TORN_KEY;
  delete process.env.TERRITORY_MAP_KEY;
  delete process.env.FUNCTIONS_CONTROL_API;
});

test("the app loads without key files or secrets", async () => {
  process.env.FUNCTIONS_CONTROL_API = "true";
  await import("../../src/index");
});

test("missing or empty secret throws with its name", () => {
  assert.throws(() => tornKey(), /TORN_KEY is not set/);
  process.env.TORN_KEY = "";
  assert.throws(() => tornKey(), /TORN_KEY is not set/);
  process.env.TORN_KEY = "abc";
  assert.equal(tornKey(), "abc");
});

test("JSON secret is parsed, bad JSON never echoes the value", () => {
  process.env.TERRITORY_MAP_KEY = JSON.stringify({ r2Bucket: "bucket", mapHeader: "h" });
  assert.deepEqual(territoryMapKey(), { r2Bucket: "bucket", mapHeader: "h" });

  process.env.TERRITORY_MAP_KEY = "{ r2SecretAccessKey: hunter2";
  assert.throws(() => territoryMapKey(), { message: "TERRITORY_MAP_KEY is not valid JSON" });

  process.env.TERRITORY_MAP_KEY = "[1, 2]";
  assert.throws(() => territoryMapKey(), /TERRITORY_MAP_KEY is not a JSON object/);
});
