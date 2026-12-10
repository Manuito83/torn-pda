import { test } from "node:test";
import * as assert from "node:assert/strict";
import { readFileSync } from "fs";
import { join } from "path";
import { ProviderShop, addComparison, compareProviders, newSpread } from "../../src/stocks/source_check";

// Japan 83 s apart, Switzerland 3 s
const FIXTURES = join(__dirname, "../../../test/stocks/fixtures");
const YATA = JSON.parse(readFileSync(join(FIXTURES, "yata_travel_export.json"), "utf8")).stocks;
const PROMETHEUS = JSON.parse(readFileSync(join(FIXTURES, "prometheus_travel.json"), "utf8")).stocks;
const RUN = 1795854420;

function shop(update: number, ...stocks: [number, number, number][]): ProviderShop {
  return { update, stocks: stocks.map(([id, quantity, cost]) => ({ id, name: `item ${id}`, quantity, cost })) };
}

test("real snapshot differs in Japan", () => {
  const spread = compareProviders(YATA, PROMETHEUS, RUN + 5);
  assert.equal(spread.compared, 26);
  assert.equal(spread.same, 22);
  assert.equal(spread.echo, 14);
  assert.equal(spread.only_first, 7);
  assert.equal(spread.only_second, 1);
  assert.deepEqual(spread.gap, [26, 0]);
  assert.deepEqual(spread.worst.map((m) => m.name), ["Speed", "Counterfeit Manga", "Cherry Blossom", "Whale Meat"]);
  assert.deepEqual(spread.worst[2].quantity, [4455, 4427]);
  assert.deepEqual(spread.worst[0].updated, [1795854280, 1795854363]);
});

test("each pair counts in one run", () => {
  assert.equal(compareProviders(YATA, PROMETHEUS, RUN - 5).compared, 0);
  assert.equal(compareProviders(YATA, PROMETHEUS, RUN + 175).compared, 26);
  assert.equal(compareProviders(YATA, PROMETHEUS, RUN + 185).compared, 0);
});

test("ten minute window", () => {
  const yata = { jap: shop(RUN - 10, [1, 100, 50]) };
  assert.equal(compareProviders(yata, { jap: shop(RUN - 10 - 601, [1, 100, 50]) }, RUN).compared, 0);
  const spread = compareProviders(yata, { jap: shop(RUN - 10 - 590, [1, 100, 50]) }, RUN);
  assert.equal(spread.compared, 1);
  assert.deepEqual(spread.gap, [0, 1]);
});

test("pairs a minute apart are echoes", () => {
  const yata = { jap: shop(RUN - 10, [1, 100, 50], [2, 0, 70]) };
  const spread = compareProviders(yata, { jap: shop(RUN - 70, [1, 90, 50]) }, RUN);
  assert.deepEqual([spread.compared, spread.same, spread.echo, spread.only_first], [0, 0, 1, 1]);
  assert.deepEqual(spread.worst, []);
  assert.equal(compareProviders(yata, { jap: shop(RUN - 71, [1, 90, 50]) }, RUN).compared, 1);
});

test("differences land in their bands", () => {
  const spread = newSpread();
  addComparison(spread, "mex", { id: 1, name: "a", quantity: 5, cost: 100 }, { id: 1, name: "a", quantity: 0, cost: 100 },
    [0, 120]);
  addComparison(spread, "mex", { id: 2, name: "b", quantity: 960, cost: 100 }, { id: 2, name: "b", quantity: 1000, cost: 130 },
    [0, 300]);
  assert.deepEqual(spread.quantity_abs[0], [0, 1, 0, 0, 0, 0]);
  assert.deepEqual(spread.quantity_pct[0], [0, 0, 0, 0, 0, 0, 1]);
  assert.deepEqual(spread.quantity_abs[1], [0, 0, 1, 0, 0, 0]);
  assert.deepEqual(spread.quantity_pct[1], [0, 0, 1, 0, 0, 0, 0]);
  assert.deepEqual(spread.cost_pct, [1, 0, 0, 0, 1, 0, 0]);
  assert.deepEqual(spread.worst.map((m) => m.id), [2, 1]);
});

test("keeps the five worst", () => {
  const spread = newSpread();
  for (const quantity of [10, 70, 20, 60, 30, 50, 40]) {
    addComparison(spread, "can", { id: quantity, name: "x", quantity, cost: 1 }, { id: quantity, name: "x", quantity: 0, cost: 1 },
      [0, 0]);
  }
  assert.deepEqual(spread.worst.map((m) => m.quantity[0]), [70, 60, 50, 40, 30]);
});
