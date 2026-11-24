import 'dart:async';
import 'dart:io';

import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:torn_pda/main.dart';
import 'package:torn_pda/models/notification_permission.dart';
import 'package:torn_pda/utils/firebase_firestore.dart';

class NotificationPermissionController extends ChangeNotifier {
  AuthorizationStatus? _status;
  bool get notificationsOff => notificationsOffInSystem(_status);

  Future<void> refresh() async {
    if (Platform.isWindows) return;
    try {
      final settings = await FirebaseMessaging.instance.getNotificationSettings().timeout(const Duration(seconds: 5));
      final status = settings.authorizationStatus;
      final permission = notificationPermissionText(status);
      unawaited(FirestoreHelper().syncNotificationPermission(permission));
      if (status == _status) return;
      _status = status;
      notifyListeners();
      analytics?.setUserProperty(name: "notif_permission", value: permission);
      FirebaseCrashlytics.instance.setCustomKey("notif_permission", permission);
    } catch (e) {
      debugPrint("Notification permission check failed: $e");
    }
  }
}
