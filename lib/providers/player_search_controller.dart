import 'dart:async';

import 'package:get/get.dart';
import 'package:torn_pda/models/player_search/player_search_results.dart';
import 'package:torn_pda/models/player_search/search_rate_guard.dart';
import 'package:torn_pda/providers/api/api_utils.dart';
import 'package:torn_pda/providers/api/api_v2_calls.dart';

typedef PlayerSearchOutcome = ({PlayerSearchResults? results, String? error});

class PlayerSearchController extends GetxController {
  final _guard = SearchRateGuard();

  Future<PlayerSearchOutcome> search(Map<String, String> query) async {
    final wait = _guard.secondsToWait(DateTime.now());
    if (wait != null) return (results: null, error: _limitMessage(wait));
    _guard.record(DateTime.now());

    final response = await ApiCallsV2.searchUsers_v2(
      query: query,
    ).timeout(const Duration(seconds: 25), onTimeout: () => ApiError(errorId: 100));

    if (response is ApiError) {
      if (response.errorId == 5) {
        _guard.markExhausted(DateTime.now());
        return (results: null, error: _limitMessage(SearchRateGuard.window.inSeconds));
      }
      return (results: null, error: 'Search failed: ${response.errorReason}');
    }
    try {
      return (results: PlayerSearchResults.fromJson(response as Map<String, dynamic>), error: null);
    } catch (_) {
      return (results: null, error: 'Search failed: unexpected answer');
    }
  }

  String _limitMessage(int seconds) => 'Search limit reached, try again in ${seconds}s';
}
