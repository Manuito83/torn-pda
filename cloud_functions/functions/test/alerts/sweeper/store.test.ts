import { test } from "node:test";
import * as assert from "node:assert/strict";
import { FieldValue } from "firebase-admin/firestore";
import type { SubscriberQuery } from "../../../src/alerts/pass";
import { DocChange, Listen, SubscriberStore, applyUpdates } from "../../../src/alerts/sweeper/store";

const QUERIES: SubscriberQuery[] = [
  { label: "iOS", query: () => null as any },
  { label: "iOS", query: () => null as any, optional: true, keep: (s) => s.widget_push_token !== s.widget_push_bad_token },
  { label: "Android High", query: () => null as any },
];

function setup(mode = { shadow: false }) {
  let now = 1795000000000;
  let opened = 0;
  const alive = new Set<number>();
  const open: { next: (changes: DocChange[]) => void; fail: (e: unknown) => void }[] = [];
  const listen: Listen = (query, next, fail) => {
    const id = opened++;
    alive.add(id);
    open[QUERIES.indexOf(query)] = {
      next,
      fail: (e) => {
        alive.delete(id);
        fail(e);
      },
    };
    return () => alive.delete(id);
  };
  const store = new SubscriberStore(QUERIES, listen, () => now, () => mode.shadow);
  store.heal();
  return { store, open, tick: (ms: number) => (now += ms), opened: () => opened, alive: () => alive.size };
}

const added = (id: string, data: object = {}): DocChange => ({ type: "added", id, data });

test("players are joined by uid with the label of their query", () => {
  const { store, open } = setup();
  open[0].next([added("a"), added("b")]);
  assert.match(store.problem() ?? "", /1 of 3 listeners/);

  open[2].next([added("c")]);
  open[1].next([added("b", { widget_push_token: "t" }), added("w", { widget_push_token: "x", widget_push_bad_token: "x" })]);
  open[2].next([{ type: "removed", id: "c", data: {} }]);
  assert.equal(store.problem(), undefined);
  assert.deepEqual(
    store.groups().map((g) => [g.label, g.subscribers.map((s) => s.uid)]),
    [["iOS", ["a", "b"]]]
  );
});

test("a failed optional listener only drops its players", () => {
  const { store, open, opened } = setup();
  open[0].next([added("a")]);
  open[1].next([added("w", { widget_push_token: "t" })]);
  open[2].next([]);
  open[1].fail(new Error("index missing"));
  assert.equal(store.problem(), undefined);
  assert.deepEqual(store.groups().flatMap((g) => g.subscribers.map((s) => s.uid)), ["a"]);

  store.heal();
  assert.equal(opened(), 4);
});

test("silent listener keeps its copy until reopened", () => {
  const { store, open, tick, opened } = setup();
  open[0].next([added("a")]);
  open[1].next([]);
  open[2].next([added("c")]);
  tick(10 * 60000);
  open[0].next([added("b")]);
  tick(6 * 60000);
  store.heal();
  assert.equal(opened(), 5);
  assert.equal(store.problem(), undefined);
  assert.deepEqual(store.groups().flatMap((g) => g.subscribers.map((s) => s.uid)), ["a", "b", "c"]);

  open[2].next([added("d")]);
  assert.deepEqual(store.groups().flatMap((g) => g.subscribers.map((s) => s.uid)), ["a", "b", "d"]);
});

test("reopening twice leaves one live subscription per listener", () => {
  const { store, open, tick, alive } = setup();
  open.forEach((listener) => listener.next([added("a")]));
  tick(16 * 60000);
  store.heal();
  tick(16 * 60000);
  store.heal();
  assert.equal(alive(), 6);

  open[0].next([added("b")]);
  open[1].fail(new Error("index missing"));
  assert.equal(alive(), 3);
  store.heal();
  open.forEach((listener) => listener.next([]));
  assert.equal(alive(), 3);
  store.close();
  assert.equal(alive(), 0);
});

test("updates reach every copy of the player", () => {
  const { store, open } = setup();
  open[0].next([added("a", { la_travel_push_token: "t", restockActiveAlerts: { x: 1 } })]);
  open[1].next([added("a", { la_travel_push_token: "t", restockActiveAlerts: { x: 1 } })]);
  open[2].next([]);
  store.apply("a", { "restockActiveAlerts.y": 2 });
  const [a] = store.groups()[0].subscribers;
  assert.deepEqual(a.restockActiveAlerts, { x: 1, y: 2 });
});

const modified = (id: string, data: object): DocChange => ({ type: "modified", id, data });

function firstPlayer(store: SubscriberStore) {
  return store.groups()[0].subscribers[0];
}

test("a shadow copy keeps its own marks and takes the player's changes", () => {
  const { store, open } = setup({ shadow: true });
  open[0].next([added("a", { energyNotification: true, energyLastCheckFull: false, restockActiveAlerts: { x: 1, y: 2 } })]);
  open[1].next([]);
  open[2].next([]);
  store.apply("a", { "restockActiveAlerts.y": 7, "knownEvents": ["e1"] });

  open[0].next([
    modified("a", {
      energyNotification: false,
      energyLastCheckFull: true,
      knownEvents: ["e1", "e2"],
      restockActiveAlerts: { y: 9, z: 0 },
    }),
  ]);
  const a = firstPlayer(store);
  assert.equal(a.energyNotification, false);
  assert.equal(a.energyLastCheckFull, false);
  assert.deepEqual(a.knownEvents, ["e1"]);
  assert.deepEqual(a.restockActiveAlerts, { y: 7, z: 0 });
});

test("a city shop heads-up goes away with its alert", () => {
  const { store, open } = setup({ shadow: true });
  open[0].next([added("a", { cityShopActiveAlerts: { k1: 0, k2: 0 } })]);
  open[1].next([]);
  open[2].next([]);
  store.apply("a", { "cityShopActiveAlerts.k1": 5, "cityShopHeadsUp.k1": 3, "cityShopHeadsUp.k2": 4 });

  open[0].next([modified("a", { cityShopActiveAlerts: { k2: 8 }, cityShopHeadsUp: { k2: 6, k3: 1 } })]);
  const a = firstPlayer(store);
  assert.deepEqual(a.cityShopActiveAlerts, { k2: 0 });
  assert.deepEqual(a.cityShopHeadsUp, { k2: 4 });
});

test("writing takes everything from the listener, after a fresh snapshot", () => {
  const mode = { shadow: true };
  const { store, open } = setup(mode);
  open[0].next([added("a", { energyLastCheckFull: false, restockActiveAlerts: { x: 1 } })]);
  open[1].next([]);
  open[2].next([]);
  open[0].next([modified("a", { energyLastCheckFull: true, restockActiveAlerts: { x: 4 } })]);
  assert.equal(firstPlayer(store).energyLastCheckFull, false);

  mode.shadow = false;
  store.heal();
  assert.match(store.problem() ?? "", /2 of 3 listeners/);
  open[0].next([added("a", { energyLastCheckFull: true, restockActiveAlerts: { x: 4 } })]);
  open[1].next([]);
  open[2].next([]);
  assert.equal(firstPlayer(store).energyLastCheckFull, true);

  open[0].next([modified("a", { energyLastCheckFull: false, restockActiveAlerts: { x: 9 } })]);
  assert.deepEqual(firstPlayer(store).restockActiveAlerts, { x: 9 });
});

test("starting with write on reads the snapshot once", () => {
  const mode = { shadow: true };
  const { store, open, opened } = setup(mode);
  open.forEach((listener) => listener.next([added("a")]));

  mode.shadow = false;
  store.heal();
  assert.equal(opened(), 3);
  assert.equal(store.problem(), undefined);
});

test("write switched off and on between heals still resyncs", () => {
  const mode = { shadow: false };
  const { store, open } = setup(mode);
  open.forEach((listener) => listener.next([added("a", { energyLastCheckFull: false })]));
  store.heal();

  mode.shadow = true;
  store.apply("a", { energyLastCheckFull: true });
  mode.shadow = false;
  store.heal();
  assert.match(store.problem() ?? "", /2 of 3 listeners/);
});

test("a shadow copy survives reopening a silent listener", () => {
  const { store, open, tick } = setup({ shadow: true });
  open[0].next([added("a", { energyNotification: true, energyLastCheckFull: false })]);
  open[1].next([]);
  open[2].next([]);
  store.apply("a", { energyLastCheckFull: true });

  tick(16 * 60000);
  store.heal();
  open[0].next([added("a", { energyNotification: false, energyLastCheckFull: false })]);
  const a = firstPlayer(store);
  assert.equal(a.energyNotification, false);
  assert.equal(a.energyLastCheckFull, true);
});

test("dotted paths set and delete inside maps without touching the original", () => {
  const doc = {
    energyLastCheckFull: false,
    restockActiveAlerts: { "argentina-plushie": 100, "uk-flower": 200 },
    cityShopActiveAlerts: { "206": 5 },
  };
  const result = applyUpdates(doc, {
    energyLastCheckFull: true,
    "restockActiveAlerts.argentina-plushie": 300,
    "restockActiveAlerts.uk-flower": FieldValue.delete(),
    "cityShopActiveAlerts.206": FieldValue.delete(),
    "cityShopHeadsUp.206": 1795000000000,
  });
  assert.deepEqual(result, {
    energyLastCheckFull: true,
    restockActiveAlerts: { "argentina-plushie": 300 },
    cityShopActiveAlerts: {},
    cityShopHeadsUp: { "206": 1795000000000 },
  });
  assert.deepEqual(doc.restockActiveAlerts, { "argentina-plushie": 100, "uk-flower": 200 });
  assert.deepEqual(doc.cityShopActiveAlerts, { "206": 5 });
});

test("top level replaces and deletes whole fields", () => {
  const doc = { abroadIntervalsSent: [1, 2], restockActiveAlerts: { a: 1 }, verifiedName: "Manuito" };
  const result = applyUpdates(doc, {
    abroadIntervalsSent: [],
    restockActiveAlerts: { b: 2 },
    verifiedName: FieldValue.delete(),
    "abroadLandingTs.x": 1,
  });
  assert.deepEqual(result, { abroadIntervalsSent: [], restockActiveAlerts: { b: 2 }, abroadLandingTs: { x: 1 } });
});

test("deleting inside a missing map creates nothing", () => {
  const doc = { restockActiveAlerts: { a: 1 } };
  const result = applyUpdates(doc, {
    "cityShopActiveAlerts.206": FieldValue.delete(),
    "restockActiveAlerts.a.deep": FieldValue.delete(),
  });
  assert.deepEqual(result, { restockActiveAlerts: { a: 1 } });
});

test("other field values are refused", () => {
  assert.throws(() => applyUpdates({}, { tokenErrors: FieldValue.increment(1) }));
});
