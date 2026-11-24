import 'dart:async';
import 'dart:convert';
import 'dart:developer';

import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:get/get.dart';
import 'package:http/http.dart' as http;
import 'package:torn_pda/main.dart';
import 'package:torn_pda/models/travel/departure_report.dart';
import 'package:torn_pda/models/travel/foreign_stock_out.dart';
import 'package:torn_pda/providers/chain_status_controller.dart';
import 'package:torn_pda/providers/settings_provider.dart';
import 'package:torn_pda/torn-pda-native/stats/usage_counters.dart';
import 'package:torn_pda/utils/shared_prefs.dart';

// Debug only, e.g. http://10.0.2.2:8787
const _devUrl = String.fromEnvironment('STOCKS_WORKER_URL');
const _timeout = Duration(seconds: 8);

class TravelReportController extends GetxController {
  TravelReportController(this._settings);

  final SettingsProvider _settings;
  final _prefs = Prefs();
  final _status = Get.find<ChainStatusController>().laStatusInputData;
  Worker? _statusWorker;
  bool _checkingDeparture = false;

  bool get _devMode => kDebugMode && _devUrl.isNotEmpty;
  bool get _enabled => _settings.travelReportEnabledRemoteConfig || _devMode;
  String get _baseUrl => _devMode ? _devUrl : 'https://stocks.tornpda.com';

  @override
  void onInit() {
    super.onInit();
    _statusWorker = ever(_status, _checkDeparture);
    _checkDeparture(_status.value);
  }

  @override
  void onClose() {
    _statusWorker?.dispose();
    super.onClose();
  }

  Future<void> sendVisit(ForeignStockOutModel stock) async {
    if (!_enabled) return;
    final idToken = await _idToken();
    if (idToken == null) return;
    final bars = _status.value?.barsAndStatusModel;
    final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    final body = stock.toVisitJson(
      travel: bars?.travel,
      statusTime: bars?.serverTime,
      now: now,
      reductionPercent: _settings.travelTimeReduction,
    );
    await _post('visits', body, idToken);
  }

  Future<void> _checkDeparture(StatusObservable? status) async {
    if (!_enabled || _checkingDeparture) return;
    _checkingDeparture = true;
    try {
      final report = departureReport(
        status?.barsAndStatusModel?.travel,
        lastSentDeparted: await _prefs.getTravelReportLastDeparted(),
        now: DateTime.now().millisecondsSinceEpoch ~/ 1000,
        version: appVersion,
        reductionPercent: _settings.travelTimeReduction,
      );
      if (report == null) return;
      final idToken = await _idToken();
      if (idToken == null) return;
      if (await _post('departures', report, idToken)) {
        await _prefs.setTravelReportLastDeparted(report['departed'] as int);
      }
    } finally {
      _checkingDeparture = false;
    }
  }

  Future<String?> _idToken() async {
    try {
      return await FirebaseAuth.instance.currentUser?.getIdToken().timeout(_timeout);
    } catch (_) {
      return null;
    }
  }

  // True unless worth retrying
  Future<bool> _post(String path, Map<String, Object?> body, String idToken) async {
    Object? failure;
    int? status;
    try {
      final headers = {'Content-Type': 'application/json', 'Authorization': 'Bearer $idToken'};
      final appCheck = await FirebaseAppCheck.instance
          .getToken()
          .timeout(const Duration(seconds: 3))
          .catchError((_) => null);
      if (appCheck != null) headers['X-Firebase-AppCheck'] = appCheck;

      final response = await http
          .post(Uri.parse('$_baseUrl/v1/$path'), headers: headers, body: jsonEncode(body))
          .timeout(_timeout);
      log("Stocks worker replied to $path with ${response.statusCode}");
      if (response.statusCode >= 200 && response.statusCode < 300) return true;
      status = response.statusCode;
    } catch (e) {
      failure = e;
    }
    log("Error sending $path to stocks worker: ${failure ?? status}");
    unawaited(UsageCounters.apiError('stocks', failure, status: failure == null ? status : null));
    return status != null && status >= 400 && status < 500 && status != 429;
  }
}
