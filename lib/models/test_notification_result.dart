enum TestNotificationResult { accepted, invalidToken, noToken, error }

typedef TestNotificationOutcome = ({TestNotificationResult result, String? code});

// Servers without detail answer a bool
TestNotificationOutcome testNotificationOutcome(Object? data) {
  if (data == true) return (result: TestNotificationResult.accepted, code: null);
  if (data is! Map) return (result: TestNotificationResult.error, code: null);
  final code = data["code"];
  final result = switch (data["result"]) {
    "accepted" => TestNotificationResult.accepted,
    "invalid_token" => TestNotificationResult.invalidToken,
    "no_token" => TestNotificationResult.noToken,
    _ => TestNotificationResult.error,
  };
  return (result: result, code: code is String ? code : null);
}

String testNotificationText(TestNotificationOutcome outcome, {required bool notificationsOff, required bool ios}) =>
    switch (outcome.result) {
      TestNotificationResult.accepted when notificationsOff => "Sent, but notifications are off in your phone settings",
      TestNotificationResult.accepted =>
        ios ? "Sent. Not showing? Check Focus and Scheduled Summary" : "Sent. Not showing? Check Do Not Disturb",
      TestNotificationResult.invalidToken => "Alerts token not valid, tap Soft Reset and test again",
      TestNotificationResult.noToken => "No alerts token saved, tap Soft Reset and test again",
      TestNotificationResult.error =>
        outcome.code == null ? "Could not send the test" : "Could not send the test (${outcome.code})",
    };
