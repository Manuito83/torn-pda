// Dart imports:
import 'dart:async';
import 'dart:convert';
import 'dart:developer';
import 'dart:io';

// Package imports:
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:get/get.dart';
import 'package:home_widget/home_widget.dart';
import 'package:torn_pda/main.dart';

// Project imports:
import 'package:torn_pda/models/backup/prefs_backup_model.dart';
import 'package:torn_pda/models/cityshops/city_shop_item_model.dart';
import 'package:torn_pda/models/discreet_schedule.dart';
import 'package:torn_pda/models/firebase_user_model.dart';
import 'package:torn_pda/models/profile/own_profile_basic.dart';
import 'package:torn_pda/providers/api/api_v1_calls.dart';
import 'package:torn_pda/torn-pda-native/stats/app_settings_daily.dart';
import 'package:torn_pda/utils/appwidget/installed_widgets_info.dart';
import 'package:torn_pda/utils/live_activities/live_activity_bridge.dart';
import 'package:torn_pda/utils/notification.dart';
import 'package:torn_pda/utils/sembast_db.dart';
import 'package:torn_pda/utils/shared_prefs.dart';
import 'package:torn_pda/utils/user_helper.dart';

part 'firebase_firestore_profile_deletion.dart';
part 'firebase_firestore_snapshot.dart';

class FirestoreHelper {
  static final FirestoreHelper _instance = FirestoreHelper._internal();
  FirestoreHelper._internal();

  factory FirestoreHelper() {
    return _instance;
  }

  final Completer uidCompleter = Completer();

  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseMessaging _messaging = FirebaseMessaging.instance;
  bool _alreadyUploaded = false;
  DateTime? _lastTokenReconcile;
  bool _reconcilingToken = false;
  bool _syncingPermission = false;
  Future<void> _keyRemoval = Future.value();
  Future<void>? _profileDeletion;
  FirebaseUserModel? _firebaseUserModel;
  FirebaseUserModel? get cachedUserModel => _firebaseUserModel;

  void markSignedIn() {
    if (!uidCompleter.isCompleted) {
      uidCompleter.complete();
    }
  }

  // Null while signed out or deleting
  DocumentReference<Map<String, dynamic>>? _playerDoc() {
    if (_profileDeletion != null) return null;
    final currentUid = FirebaseAuth.instance.currentUser?.uid;
    if (currentUid == null) return null;
    markSignedIn();
    return _firestore.collection("players").doc(currentUid);
  }

  String get _platform => Platform.isAndroid
      ? "android"
      : Platform.isIOS
      ? "ios"
      : "windows";

  Future<bool> _updateAlertField(String fieldName, Map<Object, Object?> update) async {
    final playerDoc = _playerDoc();
    if (playerDoc == null) return false;
    try {
      await playerDoc.update(update);
      return true;
    } catch (e, s) {
      logErrorToCrashlytics("Alert field update failed: $fieldName", e, s);
      return false;
    }
  }

  // Settings, when user initialized after API key validated
  Future<FirebaseUserModel?> uploadUsersProfileDetail(OwnProfileBasic profile, {bool userTriggered = false}) async {
    if (_alreadyUploaded && !userTriggered) return null;
    final playerDoc = _playerDoc();
    if (playerDoc == null) return null;
    _alreadyUploaded = true;

    // Generate or replace token if it already exists
    String token = "";
    if (!Platform.isWindows) {
      token = await _getMessagingToken();
      // A failed fetch returns "error"; fall back to the last known good token
      if (token == "error") token = await Prefs().getFCMToken();
    } else {
      token = "windows";
    }
    log("FCM token: $token");

    final bool validToken = token.isNotEmpty && token != "error";

    // Fetch existing Firebase profile or return a default empty model
    final existingModel = await getUserProfile(force: true);
    if (existingModel == null) return null;
    _firebaseUserModel = existingModel;

    final payload = {
      "uid": playerDoc.id,
      "name": profile.name,
      "level": profile.level,
      "apiKey": profile.userApiKey,
      "life": profile.life!.current,
      "playerId": profile.playerId,
      "energyLastCheckFull": _firebaseUserModel!.energyLastCheckFull, // Defaults
      "nerveLastCheckFull": _firebaseUserModel!.nerveLastCheckFull, // Defaults
      "drugsInfluence": _firebaseUserModel!.drugsInfluence, // Defaults
      "medicalInfluence": _firebaseUserModel!.medicalInfluence, // Defaults
      "boosterInfluence": _firebaseUserModel!.boosterInfluence, // Defaults
      "racingSent": _firebaseUserModel!.racingSent, // Defaults
      "platform": _platform,
      "version": appVersion,
      "faction": profile.faction!.factionId,
      // Ensure all users have a refill time set
      "refillsTime": _firebaseUserModel!.refillsTime, // Defaults to 22 if null (new user)
      "factionAssistMessage": _firebaseUserModel!.factionAssistMessage, // Defaults to true
    };

    // This is a unique identifier to identify this user and target notification.
    // Only write it when we have a real one, so a failed fetch doesn't overwrite
    // a valid token already stored in Firestore
    if (validToken) {
      payload["token"] = token;
      payload["tokenErrors"] = 0;
    }

    final schedule = await Prefs().getDiscreetSchedule();
    final offset = DateTime.now().timeZoneOffset.inMinutes;
    if (schedule.enabled) payload["discreetSchedule"] = schedule.toFirestore(offset);

    if (_playerDoc()?.id != playerDoc.id || profile.userApiKey != UserHelper.apiKey) return null;
    await playerDoc.set(payload, SetOptions(merge: true));
    if (schedule.enabled) await Prefs().setDiscreetScheduleSynced(offset);

    // Mark synced only after a successful write (windows uses a placeholder token)
    if (validToken && !Platform.isWindows) {
      Prefs().setFCMTokenSynced(token);
    }

    return _firebaseUserModel;
  }

  Future<FirebaseUserModel?> softReset() async {
    try {
      final savedKey = UserHelper.apiKey;

      final dynamic myProfile = await ApiCallsV1.getOwnProfileBasic();
      if (myProfile is! OwnProfileBasic) return null;

      myProfile
        ..userApiKey = savedKey
        ..userApiKeyValid = true;

      final fb = await uploadUsersProfileDetail(myProfile, userTriggered: true);
      await uploadLastActiveTimeAndTokensToFirebase(DateTime.now().millisecondsSinceEpoch);

      if (Platform.isAndroid) {
        final alertsVibration = await Prefs().getVibrationPattern();
        reconfigureNotificationChannels(mod: alertsVibration);
        setVibrationPattern(alertsVibration);
      }

      return fb;
    } catch (e) {
      return null;
    }
  }

  Future<bool> toggleDiscreet(bool discreet) {
    return _updateAlertField("discrete", {
      "discrete": discreet, // Legacy field name (typo kept for compatibility)
    });
  }

  Future<bool> uploadDiscreetSchedule(DiscreetSchedule schedule) async {
    final offset = DateTime.now().timeZoneOffset.inMinutes;
    final success = await _updateAlertField("discreetSchedule", {"discreetSchedule": schedule.toFirestore(offset)});
    if (success) {
      await Prefs().setDiscreetScheduleSynced(offset);
    } else {
      await Prefs().setDiscreetSchedulePending();
    }
    return success;
  }

  Future<void> syncDiscreetScheduleOffset() async {
    final schedule = await Prefs().getDiscreetSchedule();
    final needsSync = discreetScheduleNeedsSync(
      schedule,
      offset: DateTime.now().timeZoneOffset.inMinutes,
      uploadedOffset: await Prefs().getDiscreetScheduleOffsetSynced(),
      pending: await Prefs().getDiscreetSchedulePending(),
    );
    if (needsSync) await uploadDiscreetSchedule(schedule);
  }

  Future<void> syncRestockWidgetFlag() async {
    if (!Platform.isIOS || !UserHelper.isApiKeyValid) return;
    final on = (await getInstalledWidgetsInfo()).isRestockWidgetInstalled;
    if (on == await Prefs().getRestockWidgetUploaded()) return;
    final saved = await _updateAlertField("widget_restocks", {"widget_restocks": on ? true : FieldValue.delete()});
    if (saved) await Prefs().setRestockWidgetUploaded(on);
  }

  Future<bool> subscribeToTravelNotification(bool? subscribe) {
    return _updateAlertField("travelNotification", {"travelNotification": subscribe});
  }

  Future<bool> subscribeToEnergyNotification(bool? subscribe) {
    return _updateAlertField("energyNotification", {"energyNotification": subscribe});
  }

  Future<bool> subscribeToForeignRestockNotification(bool? subscribe) async {
    final Map<String, Object?> update = {"foreignRestockNotification": subscribe};
    if (subscribe != true) {
      final success = await _updateAlertField("foreignRestockNotification", update);
      if (success) Prefs().setRestocksNotificationEnabled(false);
      return success;
    }
    // Reset existing stock alert timestamps to now so alerts are not
    // triggered on the first pass after enabling
    final alerts = await _updateWithMarksNow(
      "restockActiveAlerts",
      DateTime.now().millisecondsSinceEpoch,
      "foreignRestockNotification",
      update,
    );
    if (alerts == null) return false;
    Prefs().setRestocksNotificationEnabled(true);
    Prefs().setActiveRestocks(json.encode(alerts));
    return true;
  }

  Future<bool> changeForeignRestockNotificationOnlyCurrentCountry(bool enabled) {
    // Waiting for the landing only makes sense while limited to the current country
    return _updateAlertField("foreignRestockNotificationOnlyCurrentCountry", {
      "foreignRestockNotificationOnlyCurrentCountry": enabled,
      if (!enabled) "foreignRestockNotificationOnlyLanded": false,
    });
  }

  Future<bool> changeForeignRestockNotificationOnlyLanded(bool enabled) {
    return _updateAlertField("foreignRestockNotificationOnlyLanded", {
      "foreignRestockNotificationOnlyLanded": enabled,
    });
  }

  Future<bool> changeForeignRestockSellout(bool enabled) async {
    final Map<String, Object?> update = {"foreignRestockNotificationSellout": enabled};
    if (!enabled) return _updateAlertField("foreignRestockNotificationSellout", update);
    // Reset existing stock alert timestamps to now, so that old sellouts are not
    // notified on the first pass after enabling
    final alerts = await _updateWithMarksNow(
      "restockActiveAlerts",
      DateTime.now().millisecondsSinceEpoch,
      "foreignRestockNotificationSellout",
      update,
    );
    if (alerts == null) return false;
    Prefs().setActiveRestocks(json.encode(alerts));
    return true;
  }

  Future<bool> changeTravelStocksInNotification(bool enabled) {
    return _updateAlertField("travelStocksInNotification", {"travelStocksInNotification": enabled});
  }

  Future<bool> subscribeToAbroadStayNotification(bool? subscribe) {
    final Map<String, Object?> update = {"abroadStayNotification": subscribe};
    // When disabling, also clear the per-stay tracking so the next activation
    // starts fresh instead of resuming from a stale landing timestamp
    if (subscribe != true) {
      update["abroadLandingTs"] = 0;
      update["abroadIntervalsSent"] = <int>[];
    }
    return _updateAlertField("abroadStayNotification", update);
  }

  Future<bool> setAbroadStayIntervals(List<int> intervalsMinutes) {
    return _updateAlertField("abroadStayIntervals", {
      "abroadStayIntervals": intervalsMinutes,
      // A change to the interval list invalidates any previously-sent flags
      // for the current stay so the user gets the new schedule from now on
      "abroadIntervalsSent": <int>[],
    });
  }

  Future<bool> setAbroadStayIncludeHospital(bool include) {
    return _updateAlertField("abroadStayIncludeHospital", {"abroadStayIncludeHospital": include});
  }

  Future<DocumentSnapshot> getStockInformation(String codeName) async {
    return _firestore.collection("stocks-main").doc(codeName).get();
  }

  // null removes the key
  Future<bool> setRestockActiveAlert(String codeName, int? time) async {
    final playerDoc = _playerDoc();
    if (playerDoc == null) return false;
    return playerDoc
        .update({
          FieldPath(["restockActiveAlerts", codeName]): time ?? FieldValue.delete(),
        })
        .then((value) {
          return true;
        })
        .catchError((e) {
          return false;
        });
  }

  // Returns false without writing anything if the update fails
  Future<bool> subscribeToCityShopRestockNotification(bool? subscribe) async {
    final Map<String, Object?> update = {"cityShopRestockNotification": subscribe};
    if (subscribe == true) {
      return _updateWithCityShopMarksNow("cityShopRestockNotification", update);
    }
    return _updateAlertField("cityShopRestockNotification", update);
  }

  // Returns false without writing anything if the update fails
  Future<bool> setCityShopOnlyConfirmed(bool enabled) async {
    final Map<String, Object?> update = {"cityShopOnlyConfirmed": enabled};
    if (enabled) {
      return _updateWithCityShopMarksNow("cityShopOnlyConfirmed", update);
    }
    return _updateAlertField("cityShopOnlyConfirmed", update);
  }

  // Returns false without writing anything if the update fails
  Future<bool> setCityShopOnlyInTorn(bool enabled) {
    return _updateAlertField("cityShopOnlyInTorn", {"cityShopOnlyInTorn": enabled});
  }

  // ms until which the server skips city shop alerts; 0 clears it
  // Returns false without writing anything if the update fails
  Future<bool> setCityShopMutedUntil(int untilMs) async {
    final success = await _updateAlertField("cityShopMutedUntil", {"cityShopMutedUntil": untilMs});
    if (success) {
      _firebaseUserModel?.cityShopMutedUntil = untilMs;
    }
    return success;
  }

  // Hours are TCT minutes of the day
  // Returns false without writing anything if the update fails
  Future<bool> setCityShopHours({required bool enabled, required int fromMin, required int toMin}) {
    return _updateAlertField("cityShopHoursEnabled", {
      "cityShopHoursEnabled": enabled,
      "cityShopHoursFrom": fromMin,
      "cityShopHoursTo": toMin,
    });
  }

  Future<bool> _updateWithCityShopMarksNow(String fieldName, Map<String, Object?> update) async {
    final alerts = await _updateWithMarksNow("cityShopActiveAlerts", FieldValue.serverTimestamp(), fieldName, update);
    if (alerts == null) return false;
    _firebaseUserModel?.cityShopActiveAlerts = alerts;
    return true;
  }

  // Null if the alerts can't be read
  Future<Map<String, dynamic>?> _updateWithMarksNow(
    String alertsField,
    Object mark,
    String fieldName,
    Map<String, Object?> fields,
  ) async {
    final playerDoc = _playerDoc();
    if (playerDoc == null) return null;
    Map<String, dynamic> alerts;
    try {
      final doc = await playerDoc.get();
      final remote = doc.data()?[alertsField];
      alerts = remote is Map ? Map<String, dynamic>.from(remote) : <String, dynamic>{};
    } catch (e, s) {
      logErrorToCrashlytics("Alert field update failed: $fieldName", e, s);
      return null;
    }
    final now = DateTime.now().millisecondsSinceEpoch;
    final Map<Object, Object?> update = {...fields};
    for (final key in alerts.keys) {
      alerts[key] = now;
      update[FieldPath([alertsField, key])] = mark;
    }
    return await _updateAlertField(fieldName, update) ? alerts : null;
  }

  // Single key, the server writes the others
  Future<bool> setCityShopActiveAlert(String key, bool active) async {
    final playerDoc = _playerDoc();
    if (playerDoc == null) return false;
    return playerDoc
        .update({
          "cityShopActiveAlerts.$key": active ? FieldValue.serverTimestamp() : FieldValue.delete(),
          if (!active) "cityShopHeadsUp.$key": FieldValue.delete(),
        })
        .then((value) {
          final alerts = _firebaseUserModel?.cityShopActiveAlerts;
          if (active) {
            alerts?[key] = DateTime.now().millisecondsSinceEpoch;
          } else {
            alerts?.remove(key);
          }
          return true;
        })
        .catchError((e) {
          return false;
        });
  }

  Future<Map<String, dynamic>?> getCityShopActiveAlerts() => _getActiveAlerts("cityShopActiveAlerts");

  Future<Map<String, dynamic>?> getRestockActiveAlerts() => _getActiveAlerts("restockActiveAlerts");

  // Read from the player document, marks as milliseconds; null without a user
  Future<Map<String, dynamic>?> _getActiveAlerts(String field) async {
    final playerDoc = _playerDoc();
    if (playerDoc == null) return null;
    final doc = await playerDoc.get();
    final remote = doc.data()?[field];
    if (remote is! Map) return <String, dynamic>{};
    return remote.map(
      (key, value) => MapEntry(key.toString(), value is Timestamp ? value.millisecondsSinceEpoch : value),
    );
  }

  // Null on failure, empty when the document doesn't exist yet
  Future<List<CityShopItemModel>?> getCityShopItems() async {
    try {
      final doc = await _firestore
          .collection("cityshops")
          .doc("items")
          .get(const GetOptions(source: Source.server))
          .timeout(const Duration(seconds: 8));
      final raw = doc.data()?["json"];
      if (raw is! String) return [];
      final data = json.decode(raw);
      if (data is! Map) return [];
      return [
        for (final value in data.values)
          if (value is Map) CityShopItemModel.fromJson(Map<String, dynamic>.from(value)),
      ];
    } catch (e) {
      log("City shop items fetch failed: $e");
      return null;
    }
  }

  Future<bool> subscribeToNerveNotification(bool? subscribe) {
    return _updateAlertField("nerveNotification", {
      "nerveNotification": subscribe,
      // Initialize field for existing users who might not have nerve notifications
      "nerveLastCheckFull": true,
    });
  }

  Future<bool> subscribeToLifeNotification(bool? subscribe) {
    return _updateAlertField("lifeNotification", {
      "lifeNotification": subscribe,
      // Initialize field for existing users who predate life notifications
      "lifeLastCheckFull": true,
    });
  }

  Future<bool> subscribeToDrugsNotification(bool? subscribe) {
    return _updateAlertField("drugsNotification", {
      "drugsNotification": subscribe,
      // Initialize field for existing users who predate drugs notifications
      "drugsInfluence": false,
    });
  }

  Future<bool> subscribeToMedicalNotification(bool? subscribe) {
    return _updateAlertField("medicalNotification", {
      "medicalNotification": subscribe,
      // Initialize field for existing users who predate medical notifications
      "medicalInfluence": false,
    });
  }

  Future<bool> subscribeToBoosterNotification(bool? subscribe) {
    return _updateAlertField("boosterNotification", {
      "boosterNotification": subscribe,
      // Initialize field for existing users who predate booster notifications
      "boosterInfluence": false,
    });
  }

  Future<bool> subscribeToRacingNotification(bool? subscribe) {
    return _updateAlertField("racingNotification", {
      "racingNotification": subscribe,
      // Initialize field for existing users who predate racing notifications
      "racingSent": true,
    });
  }

  Future<bool> subscribeToMessagesNotification(bool? subscribe) {
    return _updateAlertField("messagesNotification", {"messagesNotification": subscribe});
  }

  Future<bool> subscribeToEventsNotification(bool? subscribe) {
    return _updateAlertField("eventsNotification", {"eventsNotification": subscribe});
  }

  Future<void> addToEventsFilter(String filter) async {
    final playerDoc = _playerDoc();
    if (playerDoc == null) return;
    final List currentFilter = _firebaseUserModel!.eventsFilter;
    currentFilter.add(filter);
    await playerDoc.update({"eventsFilter": currentFilter});
  }

  Future<void> removeFromEventsFilter(String filter) async {
    final playerDoc = _playerDoc();
    if (playerDoc == null) return;
    final List currentFilter = _firebaseUserModel!.eventsFilter;
    // Avoid duplicities by removing more than one item if they exist
    currentFilter.removeWhere((element) => element == filter);
    await playerDoc.update({"eventsFilter": currentFilter});
  }

  Future<bool> subscribeToRefillsNotification(bool? subscribe) {
    int? currentRefillsTime = _firebaseUserModel!.refillsTime;
    return _updateAlertField("refillsNotification", {
      "refillsNotification": subscribe,
      "refillsTime": currentRefillsTime,
    });
  }

  Future<bool> setRefillTime(int? time) {
    return _updateAlertField("refillsTime", {"refillsTime": time});
  }

  Future<void> addToRefillsRequested(String request) async {
    final playerDoc = _playerDoc();
    if (playerDoc == null) return;
    final List currentRequests = _firebaseUserModel!.refillsRequested;
    if (!currentRequests.contains(request)) {
      currentRequests.add(request);
    }
    await playerDoc.update({"refillsRequested": currentRequests});
  }

  Future<void> removeFromRefillsRequested(String request) async {
    final playerDoc = _playerDoc();
    if (playerDoc == null) return;
    final List currentRequests = _firebaseUserModel!.refillsRequested;
    // Avoid duplicities by removing more than one item if they exist
    currentRequests.removeWhere((element) => element == request);
    await playerDoc.update({"refillsRequested": currentRequests});
  }

  Future<bool> subscribeToHospitalNotification(bool? subscribe) {
    return _updateAlertField("hospitalNotification", {"hospitalNotification": subscribe});
  }

  Future<bool> uploadLastActiveTimeAndTokensToFirebase(int timeStamp) async {
    final playerDoc = _playerDoc();
    if (playerDoc == null) return false;

    var restockWidgetOn = false;
    try {
      final Map<String, dynamic> updatePayload = {
        "uid": playerDoc.id,
        "lastActive": timeStamp,
        "active": true,
        "platform": _platform,
        "version": appVersion,
      };

      final apiKey = UserHelper.apiKey;
      if (apiKey.isNotEmpty) {
        updatePayload["apiKey"] = apiKey;
      }

      // In case the profile call fails
      final playerId = UserHelper.playerId;
      if (playerId > 0) {
        updatePayload["playerId"] = playerId;
      }

      if (Platform.isIOS && kSdkIos >= 17.2) {
        final laTravelEnabled = await Prefs().getIosLiveActivityTravelEnabled();
        final laRacingEnabled = await Prefs().getIosLiveActivityRacingEnabled();
        if (laTravelEnabled || laRacingEnabled) {
          final bridgeController = Get.find<LiveActivityBridgeController>();

          if (laTravelEnabled) {
            final String? tokenToUpdate = await bridgeController.getPushToStartTokenOnly(
              activityType: LiveActivityType.travel,
            );

            if (tokenToUpdate != null) {
              updatePayload['la_travel_push_token'] = tokenToUpdate;
              await Prefs().setLaPushToken(token: tokenToUpdate, activityType: LiveActivityType.travel);
            }
          }

          if (laRacingEnabled) {
            final String? tokenToUpdate = await bridgeController.getPushToStartTokenOnly(
              activityType: LiveActivityType.racing,
            );

            if (tokenToUpdate != null) {
              updatePayload['la_racing_push_token'] = tokenToUpdate;
              await Prefs().setLaPushToken(token: tokenToUpdate, activityType: LiveActivityType.racing);
            }
          }
        }
      }

      if (Platform.isIOS) {
        final widgetToken = await HomeWidget.getWidgetData<String>('widget_push_token') ?? "";
        updatePayload['widget_push_token'] = widgetToken.isEmpty ? FieldValue.delete() : widgetToken;
        restockWidgetOn = (await getInstalledWidgetsInfo()).isRestockWidgetInstalled;
        updatePayload['widget_restocks'] = restockWidgetOn ? true : FieldValue.delete();
      }

      if (_playerDoc()?.id != playerDoc.id) return false;
      log("Uploading data to Firestore: $updatePayload");
      await playerDoc.update(updatePayload);
      if (Platform.isIOS) await Prefs().setRestockWidgetUploaded(restockWidgetOn);
      return true;
    } catch (error) {
      log("Error in uploadLastActiveTime: $error");
      return false;
    }
  }

  // Init State in alerts
  Future<FirebaseUserModel?> getUserProfile({bool force = false, bool fromServer = false}) async {
    if (_firebaseUserModel != null && !force) return _firebaseUserModel;
    final docRef = _playerDoc();
    if (docRef == null) return null;
    DocumentSnapshot<Map<String, dynamic>> userReceived;
    if (fromServer) {
      try {
        userReceived = await docRef.get(const GetOptions(source: Source.server)).timeout(const Duration(seconds: 8));
      } catch (e) {
        userReceived = await docRef.get();
      }
    } else {
      userReceived = await docRef.get();
    }
    if (userReceived.data() == null) {
      // New user returns nothing, so use default model fields
      return FirebaseUserModel();
    }
    _firebaseUserModel = FirebaseUserModel.fromMap(userReceived.data()!);
    // Persist a local snapshot for auth-recovery fallback
    persistLocalSnapshot();

    if (!Platform.isWindows) {
      analytics?.setUserProperty(name: "alerts_on", value: AppSettingsDaily.countBucket(_firebaseUserModel!.activeAlerts.length));
    }
    return _firebaseUserModel;
  }

  Future<bool> applyAlertsFromPayload(Map<String, dynamic> payload, {bool resetRestockTimestamps = false}) async {
    final playerDoc = _playerDoc();
    if (playerDoc == null) return false;

    final now = DateTime.now().millisecondsSinceEpoch;

    Map<String, dynamic> restocks = {};
    if (payload.containsKey("restockActiveAlerts") && payload["restockActiveAlerts"] is Map) {
      restocks = Map<String, dynamic>.from(payload["restockActiveAlerts"] as Map);
      if (resetRestockTimestamps) {
        restocks = restocks.map((k, _) => MapEntry(k.toString(), now));
      }
    }

    Map<String, dynamic> cityShopAlerts = {};
    if (payload.containsKey("cityShopActiveAlerts") && payload["cityShopActiveAlerts"] is Map) {
      cityShopAlerts = Map<String, dynamic>.from(payload["cityShopActiveAlerts"] as Map);
      if (resetRestockTimestamps) {
        cityShopAlerts = cityShopAlerts.map((k, _) => MapEntry(k.toString(), now));
      }
    }

    final Map<String, dynamic> updates = {};
    void addIfPresent(String key) {
      if (payload.containsKey(key)) updates[key] = payload[key];
    }

    // Use centralized list from main.dart
    for (final field in kAlertFirestoreFields) {
      addIfPresent(field);
    }

    if (restocks.isNotEmpty) {
      updates["restockActiveAlerts"] = restocks;
    }

    if (cityShopAlerts.isNotEmpty) {
      updates["cityShopActiveAlerts"] = cityShopAlerts;
    }

    if (updates.isEmpty) return false;

    await playerDoc.set(updates, SetOptions(merge: true));
    return true;
  }

  Future<void> setVibrationPattern(String? pattern) async {
    final playerDoc = _playerDoc();
    if (playerDoc == null) return;
    _firebaseUserModel?.vibration = pattern;
    await playerDoc.update({"vibration": pattern});
  }

  Future<void> subscribeToStockMarketNotification(bool? subscribe) async {
    final playerDoc = _playerDoc();
    if (playerDoc == null) return;
    await playerDoc.update({"stockMarketNotification": subscribe});
  }

  Future<bool> addStockMarketShare(String? ticker, String action) async {
    final playerDoc = _playerDoc();
    if (playerDoc == null) return false;
    final List currentStocks = _firebaseUserModel!.stockMarketShares;
    // Format: ticker-gain-price-loss-price ('n' for empty)
    // Example: YAZ-G-840-L-n
    // Example to delete: YAZ-remove
    currentStocks.removeWhere((element) => element.contains(ticker));
    if (!action.contains("remove")) {
      currentStocks.add(action);
    }

    return playerDoc
        .update({"stockMarketShares": currentStocks})
        .then((value) {
          return true;
        })
        .catchError((error) {
          return false;
        });
  }

  Future<bool> toggleFactionAssistMessage(bool? active) {
    return _updateAlertField("factionAssistMessage", {"factionAssistMessage": active});
  }

  /// [host] stands for someone that does not have proper Faction API permissions
  Future<bool> toggleRetaliationNotification(bool active, {bool host = true}) {
    bool isHost = host;
    if (!active) isHost = false;
    _firebaseUserModel?.retalsNotificationHost = isHost;

    return _updateAlertField("retalsNotification", {
      "retalsNotification": active,
      "retalsNotificationHost": isHost,
    });
  }

  /// [host] stands for someone that does not have proper Faction API permissions
  Future<bool> toggleRetaliationDonor(bool donor) {
    return _updateAlertField("retalsNotificationDonor", {"retalsNotificationDonor": donor});
  }

  Future<bool> toggleFactionHeadlinesNotification(bool active) {
    return _updateAlertField("factionHeadlinesNotification", {"factionHeadlinesNotification": active});
  }

  Future<void> toggleNpcAlert({required String id, required int level, required bool active}) async {
    final playerDoc = _playerDoc();
    if (playerDoc == null) return;
    if (active) {
      if (!_firebaseUserModel!.lootAlerts.contains("$id:$level")) {
        _firebaseUserModel!.lootAlerts.add("$id:$level");
        await playerDoc.update({"lootAlerts": _firebaseUserModel!.lootAlerts});
      }
    } else {
      _firebaseUserModel!.lootAlerts.remove("$id:$level");
      await playerDoc.update({"lootAlerts": _firebaseUserModel!.lootAlerts});
    }
  }

  Future<bool> subscribeToLootRangersNotification(bool? subscribe) {
    return _updateAlertField("lootRangersNotification", {"lootRangersNotification": subscribe});
  }

  Future<bool> setLootAlertAheadSeconds(int seconds) {
    return _updateAlertField("lootAlertAheadSeconds", {"lootAlertAheadSeconds": seconds});
  }

  Future<bool> setLootRangersAheadSeconds(int seconds) {
    return _updateAlertField("lootRangersAheadSeconds", {"lootRangersAheadSeconds": seconds});
  }

  Future<bool> subscribeToForumsSubcriptionsNotification(bool? subscribe) {
    return _updateAlertField("forumsSubscriptionsNotification", {
      "forumsSubscriptionsNotification": subscribe,
      "forumsSubscriptionsNotified": [],
    });
  }

  Future<String> _getMessagingToken() async {
    // On iOS, ensure the APNS token exists before getting the FCM one
    if (Platform.isIOS) {
      await FirebaseMessaging.instance.getAPNSToken();
    }

    // getToken can block on network
    final String? currentToken =
        await _messaging.getToken().timeout(const Duration(seconds: 20)).onError((error, stackTrace) {
      log("TOKEN ERROR!");
      return "error";
    });

    if (currentToken != null) {
      Prefs().setFCMToken(currentToken);
      return currentToken;
    }
    return "error";
  }

  // FCM only fires onTokenRefresh when the token rotates, so tokens that rotated
  // before we had a listener stay stale in Firestore (server sees NotRegistered)
  Future<void> reconcileMessagingToken() async {
    if (Platform.isWindows || _reconcilingToken) return;
    final last = _lastTokenReconcile;
    if (last != null && DateTime.now().difference(last).inMinutes < 10) return;
    _reconcilingToken = true;
    try {
      await uidCompleter.future;
      if (_playerDoc() == null) return;
      final token = await _getMessagingToken();
      if (token == "error") return;
      final playerDoc = _playerDoc();
      if (playerDoc == null) return;
      _lastTokenReconcile = DateTime.now();
      final synced = await Prefs().getFCMTokenSynced();
      if (token == synced) return;

      final written = await _writeMessagingToken(playerDoc, token);
      if (written && synced.isNotEmpty) {
        analytics?.logEvent(name: "fcm_token_healed");
      }
    } catch (e, s) {
      log("Failed to reconcile FCM token: $e");
      logErrorToCrashlytics("Failed to reconcile FCM token", e, s);
    } finally {
      _reconcilingToken = false;
    }
  }

  // Called from the onTokenRefresh stream when FCM rotates the token
  Future<void> onMessagingTokenRefreshed(String newToken) async {
    if (Platform.isWindows || newToken.isEmpty) return;
    try {
      await uidCompleter.future;
      final playerDoc = _playerDoc();
      if (playerDoc == null) return;

      Prefs().setFCMToken(newToken);
      await _writeMessagingToken(playerDoc, newToken);
    } catch (e, s) {
      log("Failed to handle FCM token refresh: $e");
      logErrorToCrashlytics("Failed to handle FCM token refresh", e, s);
    }
  }

  // Writes the token and marks it synced only on success
  Future<bool> _writeMessagingToken(DocumentReference<Map<String, dynamic>> playerDoc, String token) async {
    try {
      await playerDoc.set({"token": token, "tokenErrors": 0}, SetOptions(merge: true));
      Prefs().setFCMTokenSynced(token);
      return true;
    } catch (e, s) {
      log("Failed to sync FCM token: $e");
      logErrorToCrashlytics("Failed to sync FCM token", e, s);
      return false;
    }
  }

  Future<void> syncNotificationPermission(String permission) async {
    if (_syncingPermission) return;
    _syncingPermission = true;
    try {
      await uidCompleter.future;
      final playerDoc = _playerDoc();
      if (playerDoc == null) return;
      final synced = "${playerDoc.id}:$permission";
      if (synced == await Prefs().getNotificationPermissionSynced()) return;
      // Update, not set: never create a partial player
      await playerDoc.update({"notificationPermission": permission});
      await Prefs().setNotificationPermissionSynced(synced);
    } catch (e, s) {
      if (e is FirebaseException && e.code == "not-found") return;
      logErrorToCrashlytics("Failed to sync notification permission", e, s);
    } finally {
      _syncingPermission = false;
    }
  }

  Future<void> disableLiveActivityTravel() async {
    final playerDoc = _playerDoc();
    if (playerDoc == null) return;

    log("Disabling Live Activities for travel. Deleting token from Firestore");
    await playerDoc.update({
      "la_travel_push_token": FieldValue.delete(),
      "la_travel_activity_push_token": FieldValue.delete(),
    });
  }

  Future<void> disableLiveActivityRacing() async {
    final playerDoc = _playerDoc();
    if (playerDoc == null) return;

    log("Disabling Live Activities for racing. Deleting token from Firestore");
    await playerDoc.update({
      "la_racing_push_token": FieldValue.delete(),
      "la_racing_activity_push_token": FieldValue.delete(),
    });
  }

  Future<bool> subscribeToWorkStatsNotification(bool? subscribe) {
    return _updateAlertField("workStatsNotification", {"workStatsNotification": subscribe});
  }

  Future<void> setWorkStatsTargets({
    required int manualLabor,
    required int intelligence,
    required int endurance,
  }) async {
    final playerDoc = _playerDoc();
    if (playerDoc == null) return;
    await playerDoc.update({
      "workStatsManualLaborTarget": manualLabor,
      "workStatsIntelligenceTarget": intelligence,
      "workStatsEnduranceTarget": endurance,
    });
  }
}
