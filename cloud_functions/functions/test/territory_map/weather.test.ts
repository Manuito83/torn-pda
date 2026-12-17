import { test } from "node:test";
import * as assert from "node:assert/strict";
import { fetchWeather, pickWeather } from "../../src/territory_map/weather";

const NOW = 1795596780 + 600;
const KBPT = { icaoId: "KBPT", obsTime: NOW - 600, rawOb: "METAR KBPT 250853Z 32009KT 10SM CLR 07/04 A3022",
  rawTaf: "TAF KBPT 250522Z 2506/2606 35012KT P6SM BKN035" };
const KLCH = { icaoId: "KLCH", obsTime: NOW - 600, rawOb: "METAR KLCH 250853Z 35008KT 10SM OVC055 08/04 A3019",
  rawTaf: "TAF KLCH 250522Z 2506/2606 35012KT P6SM -RA BKN035" };

const answer = (status: number, body = "") =>
  (async () => new Response(status === 204 ? null : body, { status })) as unknown as typeof fetch;

test("weather: KBPT wins a tie, a newer KLCH special wins", () => {
  assert.equal(pickWeather([KLCH, KBPT], NOW).station, "KBPT");
  const special = { ...KLCH, obsTime: NOW - 60, rawOb: "SPECI KLCH 250902Z 35012G20KT 3SM BR OVC008 08/07 A3019" };
  const doc = pickWeather([KBPT, special], NOW);
  assert.deepEqual([doc.station, doc.metar, doc.observed_at], ["KLCH", special.rawOb, NOW - 60]);
  assert.equal(doc.taf, KBPT.rawTaf);
});

test("weather: reports over 90 minutes leave only KBPT's TAF", () => {
  const old = (r: typeof KBPT) => ({ ...r, obsTime: NOW - 91 * 60 });
  assert.deepEqual(pickWeather([old(KBPT), old(KLCH)], NOW),
    { station: null, metar: null, observed_at: null, taf: KBPT.rawTaf, published_at: NOW });
  assert.equal(pickWeather([old(KLCH)], NOW).taf, null);
});

test("weather: 204 is an empty report, other errors throw", async () => {
  assert.equal((await fetchWeather(answer(204), NOW)).metar, null);
  assert.equal((await fetchWeather(answer(200, JSON.stringify([KBPT])), NOW)).metar, KBPT.rawOb);
  await assert.rejects(fetchWeather(answer(502), NOW), /HTTP 502/);
});
