import { test } from "node:test";
import * as assert from "node:assert/strict";
import { commentNeedsOwner, ownerSetOf, responseNeedsOwner } from "../../src/feedback/owner_history";

const owners = ownerSetOf([
  { id: "1", name: "Manu", owner: true },
  { id: "2", name: "Beta", owner: false },
  { id: "3", name: "Other" },
]);

test("only owners count", () => {
  assert.deepEqual([...owners.ids], [1]);
  assert.deepEqual([...owners.names], ["Manu"]);
});

test("marks old owner comments once", () => {
  assert.equal(commentNeedsOwner({ isModerator: true, authorPlayerId: 1 }, owners), true);
  assert.equal(commentNeedsOwner({ isModerator: true, authorPlayerId: 1, isOwner: true }, owners), false);
  assert.equal(commentNeedsOwner({ isModerator: true, authorPlayerId: 2 }, owners), false);
  assert.equal(commentNeedsOwner({ authorPlayerId: 1 }, owners), false);
});

test("matches old responses by name", () => {
  assert.equal(responseNeedsOwner({ authorName: "Manu" }, owners), true);
  assert.equal(responseNeedsOwner({ authorName: "Manu", isOwner: true }, owners), false);
  assert.equal(responseNeedsOwner({ authorName: "Beta" }, owners), false);
  assert.equal(responseNeedsOwner(undefined, owners), false);
});
