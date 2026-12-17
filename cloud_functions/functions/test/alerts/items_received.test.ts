import { test } from "node:test";
import * as assert from "node:assert/strict";
import { isItemReceivedEvent } from "../../src/alerts/notification";

test("items sent are recognized, with or without message", () => {
  assert.equal(isItemReceivedEvent("You were sent 350x Xanax from Glasnost"), true);
  assert.equal(isItemReceivedEvent("You were sent a Young Lady Mask from Duke"), true);
  assert.equal(
    isItemReceivedEvent("You were sent a Bottle of Beer from Zoot with the message: Have a happy Thanksgiving!"),
    true,
  );
});

test("money sent is not an item", () => {
  assert.equal(
    isItemReceivedEvent("You were sent $1,000,000 from Glyr with the message: 95th Place! SKS Family Race!"),
    false,
  );
  assert.equal(isItemReceivedEvent("You were sent $4,732,688 from CptAceRimmer."), false);
});
