import 'package:firebase_messaging/firebase_messaging.dart';

// Stored in players, analytics and Crashlytics
String notificationPermissionText(AuthorizationStatus status) => switch (status) {
  AuthorizationStatus.authorized => "authorized",
  AuthorizationStatus.denied => "denied",
  AuthorizationStatus.deniedPermanently => "deniedPermanently",
  AuthorizationStatus.provisional => "provisional",
  AuthorizationStatus.notDetermined => "notDetermined",
};

bool notificationsOffInSystem(AuthorizationStatus? status) =>
    status == AuthorizationStatus.denied || status == AuthorizationStatus.deniedPermanently;
