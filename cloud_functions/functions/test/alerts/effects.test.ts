import { mock, test } from "node:test";
import * as assert from "node:assert/strict";
import { logger } from "firebase-functions/v2";
import { countTornErrors, mayAct, passEffects, tornErrorsLine } from "../../src/alerts/effects";

function sentLines(act: () => void): string[] {
  const info = mock.method(logger, "info", (): void => undefined);
  try {
    act();
    return info.mock.calls.map((call) => String(call.arguments[0]));
  } finally {
    info.mock.restore();
  }
}

test("each counted send leaves one line with the hashed player", () => {
  const lines = sentLines(() => {
    const functions = { ...passEffects("functions", true, true), uid: "uid-secret-1" };
    const shadow = { ...passEffects("sweeper", false, false), uid: "uid-secret-1" };
    assert.equal(mayAct(functions, "send", "Alerts energy"), true);
    assert.equal(mayAct(shadow, "send", "la travel start"), false);
    mayAct(shadow, "write", "players");
    mayAct(passEffects("sweeper", false, false), "send", "widget");
    mayAct(undefined, "send", "Alerts nerve");
  });

  assert.equal(lines.length, 2);
  assert.match(lines[0], /^Alert sent: functions ([0-9a-f]{10}) \d{4}-\d\d-\d\dT[\d:.]+Z Alerts energy$/);
  assert.match(lines[1], /^Alert sent: sweeper ([0-9a-f]{10}) \S+ la travel start$/);
  assert.equal(lines[0].split(" ")[3], lines[1].split(" ")[3]);
  assert.ok(lines.every((line) => !line.includes("uid-secret")));
});

test("errors are counted by code, or by text without one", () => {
  const counts = countTornErrors([
    { code: 8, error: "IP block" },
    { code: 2, error: "Incorrect key" },
    { code: 2, error: "Incorrect key" },
    { error: "HTTP 502" },
    { code: 5, error: "Too many requests" },
    { error: "HTTP 502" },
    { error: "Non-JSON response from API" },
    { code: 10, error: "Key owner is in federal jail" },
  ]);
  assert.deepEqual(counts, { "2": 2, "5": 1, "8": 1, "10": 1, "HTTP 502": 2, "Non-JSON response from API": 1 });
  assert.match(tornErrorsLine("iOS", counts), /^iOS Torn errors: 8 \(2: 2, 5: 1, 8: 1, 10: 1, HTTP 502: 2, Non-JSON/);
  assert.equal(tornErrorsLine("Android Low", {}), "Android Low Torn errors: 0");
});
