import 'package:flutter_test/flutter_test.dart';
import 'package:torn_pda/models/test_notification_result.dart';

void main() {
  test('reads the old bool and the detailed answer', () {
    expect(testNotificationOutcome(true).result, TestNotificationResult.accepted);
    expect(testNotificationOutcome(false).result, TestNotificationResult.error);
    expect(testNotificationOutcome(null).result, TestNotificationResult.error);
    expect(testNotificationOutcome({"result": "invalid_token"}).result, TestNotificationResult.invalidToken);
    expect(testNotificationOutcome({"result": "no_token"}).result, TestNotificationResult.noToken);

    final failed = testNotificationOutcome({"result": "error", "code": "messaging/internal-error"});
    expect(failed.result, TestNotificationResult.error);
    expect(failed.code, "messaging/internal-error");

    expect(testNotificationOutcome({"result": "something new"}).result, TestNotificationResult.error);
  });

  test('a sent test with notifications off points to the phone settings', () {
    const sent = (result: TestNotificationResult.accepted, code: null);
    expect(
      testNotificationText(sent, notificationsOff: true, ios: true),
      "Sent, but notifications are off in your phone settings",
    );
    expect(testNotificationText(sent, notificationsOff: false, ios: true), contains("Focus"));
    expect(testNotificationText(sent, notificationsOff: false, ios: false), contains("Do Not Disturb"));
  });

  test('the error code shows only when the server gives one', () {
    expect(
      testNotificationText(
        (result: TestNotificationResult.error, code: "timeout"),
        notificationsOff: false,
        ios: false,
      ),
      "Could not send the test (timeout)",
    );
    expect(
      testNotificationText((result: TestNotificationResult.error, code: null), notificationsOff: false, ios: false),
      "Could not send the test",
    );
  });
}
