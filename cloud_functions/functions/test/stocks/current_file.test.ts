import { test } from "node:test";
import * as assert from "node:assert/strict";
import { readFileSync } from "fs";
import { join } from "path";
import { gunzipSync } from "zlib";
import { R2Files } from "../../src/shared/r2";
import {
  CURRENT_FILE_KEY, CurrentItem, buildCurrentFile, currentItem, missingFrom, publishCurrentFile,
} from "../../src/stocks/current_file";

// Both sources at 08:26 UTC, 2026-11-28
const FIXTURES = join(__dirname, "../../../test/stocks/fixtures");
const YATA = JSON.parse(readFileSync(join(FIXTURES, "yata_travel_export.json"), "utf8"));
const PROMETHEUS = JSON.parse(readFileSync(join(FIXTURES, "prometheus_travel.json"), "utf8"));
const NOW = 1795854400;

// First pass, every stock is new
function firstPass(): CurrentItem[] {
  const country = (data: any, code: string, source: string) => data.stocks[code].stocks.map((stock: any) =>
    currentItem({ ...stock, country: code }, data.stocks[code].update, source, data.stocks[code].update, 0));
  // Prometheus newer in Japan, YATA in Switzerland
  return [...country(PROMETHEUS, "jap", "Prometheus"), ...country(YATA, "swi", "YATA")];
}

function bucket(fail = false) {
  const files: Record<string, Buffer> = {};
  const puts: string[] = [];
  const r2: R2Files = {
    get: async (key) => {
      if (fail) throw new Error("R2 down");
      return files[key] ?? null;
    },
    put: async (key, body) => {
      puts.push(key);
      files[key] = body;
    },
    headPublic: async () => 200,
  };
  return { files, puts, r2 };
}

test("real YATA and Prometheus stock gives the contract", () => {
  const file = buildCurrentFile(firstPass(), NOW);
  const codes = Object.keys(file.items);
  assert.equal(codes.length, 27 + 18);
  assert.deepEqual(codes, [...codes].sort());
  assert.deepEqual(file.items["jap-Xanax"], {
    id: 206, country: "jap", name: "Xanax", cost: 707852, quantity: 0, updated: 1795854363, restock: 1795854363,
    sellout: 0, source: "prometheus",
  });
  assert.deepEqual(file.items["swi-Cannabis"], {
    id: 196, country: "swi", name: "Cannabis", cost: 2973, quantity: 0, updated: 1795854358, restock: 1795854358,
    sellout: 0, source: "yata",
  });
});

test("only a change in stock uploads again", async () => {
  const { files, puts, r2 } = bucket();
  const items = firstPass();
  await publishCurrentFile(r2, items, NOW);
  assert.deepEqual(puts, [CURRENT_FILE_KEY]);
  assert.deepEqual(JSON.parse(gunzipSync(files[CURRENT_FILE_KEY]).toString()), buildCurrentFile(items, NOW));

  // writes finish in any order
  await publishCurrentFile(r2, [...items].reverse(), NOW + 180);
  assert.equal(puts.length, 1);

  const sold = items.map((item) => (item.name === "Edelweiss" ? { ...item, quantity: 3012 } : item));
  await publishCurrentFile(r2, sold, NOW + 300);
  assert.equal(puts.length, 2);
  assert.equal(JSON.parse(gunzipSync(files[CURRENT_FILE_KEY]).toString()).items["swi-Edelweiss"].quantity, 3012);
});

test("the same file goes up again after 5 minutes", async () => {
  const { puts, r2 } = bucket();
  await publishCurrentFile(r2, firstPass(), NOW);
  await publishCurrentFile(r2, firstPass(), NOW + 299);
  assert.equal(puts.length, 1);
  await publishCurrentFile(r2, firstPass(), NOW + 300);
  assert.equal(puts.length, 2);
});

test("missing stock counts by id, not by name", () => {
  const extra = missingFrom(PROMETHEUS.stocks.jap.stocks, YATA.stocks.jap.stocks);
  // YATA says Wooden Nunchaku, Prometheus Wooden Nunchakus
  assert.deepEqual(extra.map((stock) => stock.name), ["Ketamine", "Opium", "Shrooms"]);
  assert.deepEqual(missingFrom(YATA.stocks.swi.stocks, PROMETHEUS.stocks.swi.stocks), []);
});

test("bucket failures", async () => {
  const unreadable = bucket();
  unreadable.files[CURRENT_FILE_KEY] = Buffer.from("not gzip");
  await publishCurrentFile(unreadable.r2, firstPass(), NOW);
  assert.equal(unreadable.puts.length, 1);

  const down = bucket(true);
  await assert.doesNotReject(publishCurrentFile(down.r2, firstPass(), NOW));
  assert.equal(down.puts.length, 0);
});
