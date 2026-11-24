import { test } from "node:test";
import * as assert from "node:assert/strict";
import {
  TICKET_TTL_MS, newTicket, readTicket, signTicket, ticketConditions, ticketFlight, ticketMetar, ticketRejection,
} from "../../src/sessions/ticket";

const KEY = "test key";
const NOW = 1_780_000_000_000;
const ticket = newTicket("uid1", 42, "rings_river", 77, "KBPT 041853Z 18005KT", NOW);

test("a signed ticket reads back", () => {
  assert.deepEqual(readTicket(signTicket(ticket, KEY), KEY), ticket);
  assert.deepEqual(readTicket(signTicket({ ...ticket, metar: null }, KEY), KEY), { ...ticket, metar: null });
});

test("a ticket with a bad signature is refused", () => {
  const signed = signTicket(ticket, KEY);
  assert.equal(readTicket(signed, "other key"), undefined);
  const [, signature] = signed.split(".");
  const forged = Buffer.from(JSON.stringify({ ...ticket, task: "rings_skyline" })).toString("base64url");
  assert.equal(readTicket(`${forged}.${signature}`, KEY), undefined);
  assert.equal(readTicket(`${signed}x`, KEY), undefined);
  for (const raw of [undefined, 5, "", "nodot", "a.b.c", "x".repeat(3000)]) assert.equal(readTicket(raw, KEY), undefined);
});

test("a well signed but malformed ticket is refused", () => {
  const bad = { ...ticket, seed: -1 } as typeof ticket;
  assert.equal(readTicket(signTicket(bad, KEY), KEY), undefined);
});

test("someone else's or a late ticket is refused", () => {
  assert.equal(ticketRejection(ticket, "uid1", 42, "rings_river", NOW + 1000), undefined);
  assert.equal(ticketRejection(ticket, "uid2", 42, "rings_river", NOW), "player");
  assert.equal(ticketRejection(ticket, "uid1", 43, "rings_river", NOW), "player");
  assert.equal(ticketRejection(ticket, "uid1", 42, "rings_skyline", NOW), "task");
  assert.equal(ticketRejection(ticket, "uid1", 42, "rings_river", NOW + TICKET_TTL_MS), "expired");
});

test("an early ticket binds its account", () => {
  const early = newTicket("uid1", 0, "rings_river", 77, null, NOW);
  assert.equal(ticketRejection(early, "uid1", 42, "rings_river", NOW), undefined);
  assert.equal(ticketRejection(early, "uid2", 42, "rings_river", NOW), "player");
});

test("turn and airliner are signed with the ticket", () => {
  const board = { x: 1200.5, z: -300, metres: 900, heading: 1.2, phase: "climbing" };
  const job = newTicket("uid1", 42, "jobs/land", 77, null, NOW, ticketFlight("job", { turn: 9 }));
  const boarding = newTicket("uid1", 42, "board_fog", 77, null, NOW, ticketFlight("board", { board }));
  assert.equal(readTicket(signTicket(job, KEY), KEY)?.turn, 9);
  assert.deepEqual(readTicket(signTicket(boarding, KEY), KEY)?.board, board);
  assert.equal(JSON.parse(ticketConditions(job)).turn, 9);
  assert.deepEqual(ticketFlight("job", {}), { turn: 0 });
  assert.deepEqual(ticketFlight("contract", { turn: 9, board }), {});
  for (const turn of [-1, 1.5, 2 ** 31, "9"]) assert.equal(ticketFlight("job", { turn }), undefined);
  for (const bad of [undefined, { ...board, phase: "landed" }, { ...board, x: 2e6 }, { ...board, z: Number.NaN }]) {
    assert.equal(ticketFlight("board", { board: bad }), undefined);
  }
  const forged = signTicket({ ...boarding, board: { ...board, phase: "landed" } }, KEY);
  assert.equal(readTicket(forged, KEY), undefined);
});

test("races fly without a recent report", () => {
  const report = (hoursOld: number) => ({ metar: "KBPT 041853Z", observed_at: NOW / 1000 - hoursOld * 3600 });
  assert.equal(ticketMetar("contract", report(2), NOW), "KBPT 041853Z");
  assert.equal(ticketMetar("free", report(1), NOW), "KBPT 041853Z");
  assert.equal(ticketMetar("contract", report(2.01), NOW), null);
  assert.equal(ticketMetar("race", report(0), NOW), null);
  assert.equal(ticketMetar("mission", report(0), NOW), null);
  assert.equal(ticketMetar("contract", { metar: null, observed_at: null }, NOW), null);
});
