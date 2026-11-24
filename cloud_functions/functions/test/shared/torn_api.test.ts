import { test } from "node:test";
import * as assert from "node:assert/strict";
import { tornUrl } from "../../src/shared/torn_api";

test("tornUrl joins with ? or &", () => {
  assert.equal(tornUrl("https://api.torn.com/v2/user/basic", "app=pda"), "https://api.torn.com/v2/user/basic?app=pda");
  assert.equal(tornUrl("https://api.torn.com/user/?selections=bars&key=k", "app=pda"),
    "https://api.torn.com/user/?selections=bars&key=k&app=pda");
  assert.equal(tornUrl("https://api.torn.com/user/?key=k", ""), "https://api.torn.com/user/?key=k");
});
