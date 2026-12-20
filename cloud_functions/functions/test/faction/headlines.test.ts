import { test } from "node:test";
import * as assert from "node:assert/strict";
import {
  Headline,
  keyBatch,
  keyCandidates,
  newUrgentHeadlines,
  parseHeadlines,
  readSeen,
} from "../../src/faction/headlines";
import { keyHash } from "../../src/shared/rejected_keys";

const now = 1_800_000_000;

function headline(id: number, importance: string, start: number, end: number): Headline {
  return { id, headline: `h${id}`, importance, start_at: start, end_at: end };
}

const list = [
  headline(1, "urgent", now - 500, now + 500),
  headline(2, "normal", now - 500, now + 500),
  headline(3, "urgent", now + 60, now + 500),
  headline(4, "urgent", now - 900, now - 1),
  headline(5, "urgent", now - 100, now + 500),
];

test("first pass memorises started urgent headlines without notifying", () => {
  const result = newUrgentHeadlines(list, undefined, now);
  assert.deepEqual(result.fresh, []);
  assert.equal(result.seen, "1,4,5");
});

test("only unseen urgent headlines in force are new, newest first", () => {
  const result = newUrgentHeadlines(list, [], now);
  assert.deepEqual(result.fresh.map((h) => h.id), [5, 1]);

  const later = newUrgentHeadlines(list, [1, 4], now);
  assert.deepEqual(later.fresh.map((h) => h.id), [5]);
  assert.equal(later.seen, "1,4,5");
});

test("a scheduled urgent headline is new once it starts", () => {
  const before = newUrgentHeadlines(list, [1, 4, 5], now);
  assert.deepEqual(before.fresh, []);

  const after = newUrgentHeadlines(list, readSeen(before.seen), now + 61);
  assert.deepEqual(after.fresh.map((h) => h.id), [3]);
});

test("an empty seen list still counts as checked", () => {
  assert.deepEqual(readSeen(""), []);
  assert.equal(readSeen(undefined), undefined);
  assert.deepEqual(readSeen("12,x,40"), [12, 40]);
});

test("parseHeadlines needs the list, cleans the text and drops broken rows", () => {
  assert.equal(parseHeadlines({ error: { code: 7 } }), undefined);
  const parsed = parseHeadlines({
    headlines: [
      { id: 9, headline: "Chain &amp; war <b>now</b>", importance: "urgent", start_at: 1, end_at: 2 },
      { id: 11, headline: "<br>", importance: "urgent", start_at: 1, end_at: 2 },
      { id: "x", headline: "b", importance: "urgent", start_at: 1, end_at: 2 },
      { id: 10, importance: "urgent", start_at: 1, end_at: 2 },
    ],
  });
  assert.deepEqual(parsed?.map((h) => [h.id, h.headline]), [[9, "Chain & war now"]]);
});

test("keys without permission are skipped batch by batch before pausing", () => {
  const subscribers = Array.from({ length: 7 }, (_, i) => ({ apiKey: `key${i}`, lastActive: 100 - i }));
  const rejected: Record<string, number> = {};

  const first = keyBatch(keyCandidates(subscribers, rejected), 5);
  assert.deepEqual(first.batch, ["key0", "key1", "key2", "key3", "key4"]);
  assert.equal(first.lastBatch, false);

  for (const key of first.batch) rejected[keyHash(key)] = now;
  const second = keyBatch(keyCandidates(subscribers, rejected), 5);
  assert.deepEqual(second.batch, ["key5", "key6"]);
  assert.equal(second.lastBatch, true);
});

test("keyCandidates puts recent players first and skips rejected keys", () => {
  const subscribers = [
    { apiKey: "old", lastActive: 10 },
    { apiKey: "recent", lastActive: 30 },
    { apiKey: "", lastActive: 50 },
    { apiKey: "banned", lastActive: 40 },
    { apiKey: "recent", lastActive: 20 },
    { lastActive: 60 },
  ];
  assert.deepEqual(keyCandidates(subscribers, { [keyHash("banned")]: now }), ["recent", "old"]);
});
