import 'dart:async';
import 'dart:developer';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:torn_pda/main.dart';
import 'package:torn_pda/models/api_v2/torn_v2.swagger.dart';
import 'package:torn_pda/models/profile/own_profile_model.dart';
import 'package:torn_pda/models/travel/foreign_stock_in.dart';
import 'package:torn_pda/models/travel/oc_travel_check.dart';
import 'package:torn_pda/models/travel/travel_window.dart';
import 'package:torn_pda/providers/api/api_v1_calls.dart';
import 'package:torn_pda/providers/api/api_v2_calls.dart';
import 'package:torn_pda/providers/settings_provider.dart';
import 'package:torn_pda/utils/alarm_kit_service_ios.dart';
import 'package:torn_pda/utils/country_check.dart';
import 'package:torn_pda/utils/shared_prefs.dart';
import 'package:torn_pda/utils/user_helper.dart';

const leaveBeforeAlertIds = (notification: 221, inAppAlarm: 222, alarmKit: 'leave_before');

Future<Object?> _profileFromApi() => ApiCallsV1.getOwnProfileExtended(limit: 3);

Future<Object?> _ocFromApi() async => ApiCallsV2.getUserOC2Crime_v2();

Future<void> _cancelLeaveBeforeAlert() async {
  await flutterLocalNotificationsPlugin.cancel(id: leaveBeforeAlertIds.notification);
  await flutterLocalNotificationsPlugin.cancel(id: leaveBeforeAlertIds.inAppAlarm);
  if (Platform.isIOS && await AlarmKitServiceIos.isAvailable()) {
    await AlarmKitServiceIos.cancelAlarm(leaveBeforeAlertIds.alarmKit);
  }
}

class TravelClocksController extends ChangeNotifier {
  TravelClocksController({
    Future<Object?> Function() readProfile = _profileFromApi,
    Future<Object?> Function() readOc = _ocFromApi,
    Future<void> Function() cancelAlert = _cancelLeaveBeforeAlert,
  }) : _readProfile = readProfile,
       _readOc = readOc,
       _cancelAlert = cancelAlert;

  final Future<Object?> Function() _readProfile;
  final Future<Object?> Function() _readOc;
  final Future<void> Function() _cancelAlert;

  OwnProfileExtended? _profile;
  final _active = {...TravelClock.values};
  DateTime? _ocReadyAt;
  bool _ocRequested = false;
  bool _ocLoading = false;
  bool _ocFailed = false;
  CountryName? _away;
  bool _followed = false;
  bool _profileLoading = false;
  bool _disposed = false;

  Set<TravelClock> get active => Set.unmodifiable(_active);

  bool get ocLoading => _ocLoading;

  bool get ocFailed => _ocFailed;

  bool get abroad => _profile?.status?.state == 'Abroad';

  Map<TravelClock, DateTime?> readyAt(DateTime now) =>
      (_profile == null ? <TravelClock, DateTime?>{} : profileReadyAt(_profile!, now: now))
        ..[TravelClock.oc] = _ocReadyAt;

  TravelLimit? limit(DateTime now) =>
      _profile == null ? null : travelLimit(readyAt: readyAt(now), active: _active, now: now);

  LeaveBefore? lastDeparture(SettingsProvider settings, DateTime now) {
    final profile = _profile;
    if (profile == null) return null;
    return leaveBefore(
      profile,
      ocReadyAt: _ocReadyAt,
      active: _active,
      usualTicket: settings.travelTicket,
      reductionPercent: settings.travelTimeReduction,
      now: now,
    );
  }

  Future<void> reloadActive() async {
    final off = await Prefs().getStockTravelClocksOff();
    final active = TravelClock.values.where((clock) => !off.contains(clock.name)).toSet();
    if (_disposed || setEquals(active, _active)) return;
    _active
      ..clear()
      ..addAll(active);
    _changed();
  }

  void toggle(TravelClock clock) {
    if (!_active.remove(clock)) _active.add(clock);
    Prefs().setStockTravelClocksOff([
      for (final clock in TravelClock.values)
        if (!_active.contains(clock)) clock.name,
    ]);
    _changed();
  }

  void useProfile(OwnProfileExtended? profile) {
    final state = profile?.status?.state;
    final description = profile?.status?.description;
    final destination = profile?.travel?.destination;
    // Missing data does not mean back home
    if (state == null || (state == 'Hospital' && description == null)) return;
    final away = state == 'Abroad' || isInForeignHospital(state: state, description: description);
    if (away && destination == null) return;
    _follow(away ? CountryHelper.fromName(destination) : null);
    _profile = profile;
    _changed();
  }

  // Null country when not abroad
  Future<void> followStay(String? country, {required bool ocWanted}) async {
    _follow(country == null ? null : CountryHelper.fromName(country));
    await reloadActive();
    if (_away == null || _profile != null || _profileLoading) return;

    _profileLoading = true;
    final Object? profile;
    try {
      profile = await _readProfile();
    } finally {
      _profileLoading = false;
    }
    if (_disposed || _away == null || profile is! OwnProfileExtended) return;
    _profile = profile;
    _changed();
    await loadOc(wanted: ocWanted);
  }

  Future<void> loadOc({required bool wanted}) async {
    if (_ocRequested || !wanted || !_active.contains(TravelClock.oc)) return;
    _ocRequested = true;
    _ocLoading = true;
    _changed();
    Object? response;
    try {
      response = await _readOc().timeout(const Duration(seconds: 15));
    } catch (e) {
      log('travel clocks: OC failed: $e');
    }
    if (_disposed) return;
    _ocLoading = false;
    _ocFailed = response is! UserOrganizedCrimeResponse;
    if (response is UserOrganizedCrimeResponse) {
      _ocReadyAt = ocReadyAt(crime: response.organizedCrime, playerId: UserHelper.playerId)?.at;
    }
    _changed();
  }

  void _follow(CountryName? country) {
    final away = country == CountryName.TORN ? null : country;
    if (_followed && away == _away) return;
    if (away == null) unawaited(_cancelAlert());
    if (_followed) {
      _profile = null;
      _ocReadyAt = null;
      _ocRequested = false;
      _ocFailed = false;
    }
    _away = away;
    _followed = true;
  }

  void _changed() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
