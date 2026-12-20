import { test } from "node:test";
import * as assert from "node:assert/strict";
import { networkOf } from "../../src/feedback/input";

test("neighbouring IPv6 blocks share a network", () => {
  assert.equal(networkOf("2001:db8:1:2::"), networkOf("2001:db8:1:ffff::"));
  assert.notEqual(networkOf("2001:db8:1:2::"), networkOf("2001:db8:2:2::"));
});

test("only grouped IPv6 has a network", () => {
  for (const ip of ["203.0.113.7", "2001:db8::", "::1", "unknown"]) assert.equal(networkOf(ip), undefined);
});
