import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:torn_flight/torn_flight.dart';
import 'package:torn_pda/main.dart' show analytics;
import 'package:torn_pda/models/territory_map/flight_usage.dart';
import 'package:torn_pda/models/territory_map/map_usage.dart';
import 'package:torn_pda/models/travel/basket_usage.dart';
import 'package:torn_pda/utils/flight_remote_config.dart';
import 'package:torn_pda/utils/shared_prefs.dart';

void countMapUse(String feature, [int by = 1]) => TerritoryMapUsage().count(feature, by);

void countMapFailure(MapFailure failure) => countMapUse(mapFailureFeature(failure));

Future<void> _logDaily(String feature, int count) async {
  final name = feature.startsWith(basketUsagePrefix) ? 'usage_daily' : 'map_usage_daily';
  await analytics?.logEvent(name: name, parameters: {'feature': feature, 'count': count});
}

Future<void> _setProperty(String name, String value) async {
  await analytics?.setUserProperty(name: name, value: value);
}

// One pref per name, sent daily
class TerritoryMapUsage {
  TerritoryMapUsage._() : _send = _logDaily, _property = _setProperty, _flightOff = flightRemoteOff;

  @visibleForTesting
  TerritoryMapUsage.withSender(
    this._send, [
    Future<void> Function(String name, String value)? property,
    bool Function()? flightOff,
  ]) : _property = property ?? _setProperty,
       _flightOff = flightOff ?? (() => false);

  static final _shared = TerritoryMapUsage._();

  factory TerritoryMapUsage() => _shared;

  final Future<void> Function(String feature, int count) _send;
  final Future<void> Function(String name, String value) _property;
  final bool Function() _flightOff;
  final _prefs = Prefs();
  // Sent with the game off too
  late final _always = {...territoryMapFeatures, ...basketFeatures()};
  late final _known = {
    ..._always,
    ...flightFeatures(
      examLevels().values.expand((tasks) => tasks),
      local: [
        ...contracts.map(contractTask),
        ...jobs.map(jobTask),
        ...ringRaces.map((race) => race.id),
        ...BoardScenario.values.map((scenario) => scenario.id),
        flightDailyTask,
      ],
    ),
  };
  Future<void> _queue = Future.value();
  Set<MapOrigin>? _origins;

  // Count reads and writes go one at a time
  Future<void> _enqueue(Future<void> Function() job) => _queue = _queue.then((_) => job()).catchError((_) {});

  void count(String feature, [int by = 1]) {
    if (Platform.isWindows || by <= 0 || !_known.contains(feature)) return;
    unawaited(
      _enqueue(() async => _prefs.setTerritoryMapCount(feature, await _prefs.getTerritoryMapCount(feature) + by)),
    );
  }

  Future<Set<MapOrigin>> _used() async => _origins ??= readMapOrigins(await _prefs.getTerritoryMapOrigins());

  Future<void> opened(MapSetup setup) async {
    mapOpenFeatures(setup).forEach(count);
    try {
      final used = await _used();
      if (used.add(setup.origin)) await _prefs.setTerritoryMapOrigins([for (final o in used) o.name]);
    } catch (_) {}
    await sync(disabled: false);
  }

  // App start and each open
  Future<void> sync({required bool disabled}) async {
    try {
      await _enqueue(_flush);
      final value = mapUse(await _used(), disabled: disabled);
      await _property('map_use', value);
    } catch (_) {}
  }

  Future<void> flightStage(FlightStage now) => _enqueue(() async {
    final saved = flightStageFrom(await _prefs.getFlightStage());
    final furthest = furthestStage(saved, now);
    if (furthest != saved) await _prefs.setFlightStage(furthest.name);
    await _sendStage(shownStage(furthest, now));
  });

  Future<void> flightStageAtStart() => _enqueue(() async {
    final saved = flightStageFrom(await _prefs.getFlightStage());
    await _sendStage(shownStage(saved, saved));
  });

  Future<void> _sendStage(FlightStage? stage) async {
    if (stage != null) await _property('flight_stage', stage.name);
  }

  // Counts since the last day sent
  Future<void> _flush() async {
    final today = mapUsageDay(DateTime.now());
    if (await _prefs.getTerritoryMapUsageDay() == today) return;
    await _prefs.setTerritoryMapUsageDay(today);
    for (final feature in _flightOff() ? _always : _known) {
      final count = await _prefs.getTerritoryMapCount(feature);
      if (count <= 0) continue;
      await _prefs.setTerritoryMapCount(feature, 0);
      unawaited(_send(feature, count).catchError((_) {}));
    }
  }
}
