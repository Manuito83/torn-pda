import { test } from "node:test";
import * as assert from "node:assert/strict";
import { currentMembers, keptMemberIds, readMemberIds } from "../../src/faction/members";

const DAY = 24 * 60 * 60 * 1000;
const NOW = 1_800_000_000_000;

test("reads the member ids of both API versions", () => {
  assert.deepEqual(readMemberIds({ members: { "11": { name: "A" }, "12": { name: "B" } } }), new Set([11, 12]));
  assert.deepEqual(readMemberIds({ members: [{ id: 11 }, { id: 12 }, {}] }), new Set([11, 12]));
});

test("no list is not an empty faction", () => {
  const empty: any[] = [undefined, { error: { code: 9 } }, { members: {} }, { members: [] }];
  for (const response of empty) {
    assert.equal(readMemberIds(response), undefined);
  }
});

test("only current members", () => {
  const players: any[] = [
    { verifiedPlayerId: 11, verifiedAt: NOW - 60 * DAY },
    { verifiedPlayerId: 12, verifiedAt: NOW - DAY },
    { playerId: 11, verifiedAt: NOW },
  ];
  assert.deepEqual(currentMembers(players, new Set([11]), NOW), [players[0]]);
});

test("without a list, only recently verified players", () => {
  const players: any[] = [
    { verifiedPlayerId: 11, verifiedAt: NOW - 60 * DAY },
    { verifiedPlayerId: 12, verifiedAt: NOW - DAY },
    { verifiedPlayerId: 13 },
  ];
  assert.deepEqual(currentMembers(players, undefined, NOW), [players[1]]);
});

test("a kept list is asked again after five minutes, a failed one at once", async () => {
  const answers = [undefined, new Set([11]), new Set([12])];
  const asked: number[] = [];
  const memberIds = keptMemberIds(async (factionId) => {
    asked.push(factionId);
    return answers.shift();
  });
  const minute = 60 * 1000;
  assert.equal(await memberIds(7, "k", 1000, NOW), undefined);
  assert.deepEqual(await memberIds(7, "k", 1000, NOW), new Set([11]));
  assert.deepEqual(await memberIds(7, "k", 1000, NOW + 4 * minute), new Set([11]));
  assert.deepEqual(await memberIds(7, "k", 1000, NOW + 5 * minute), new Set([12]));
  assert.deepEqual(asked, [7, 7, 7]);
});
