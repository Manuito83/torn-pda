import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:torn_pda/models/notification_permission.dart';

void main() {
  test('only a denied permission shows the warning', () {
    expect(notificationsOffInSystem(AuthorizationStatus.denied), isTrue);
    expect(notificationsOffInSystem(AuthorizationStatus.deniedPermanently), isTrue);
    expect(notificationsOffInSystem(AuthorizationStatus.authorized), isFalse);
    expect(notificationsOffInSystem(AuthorizationStatus.provisional), isFalse);
    expect(notificationsOffInSystem(AuthorizationStatus.notDetermined), isFalse);
    expect(notificationsOffInSystem(null), isFalse);
  });
}
