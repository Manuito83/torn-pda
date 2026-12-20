import 'dart:async';

import 'package:get/get.dart';
import 'package:torn_pda/models/items/item_price_history.dart';
import 'package:torn_pda/providers/api/api_v2_calls.dart';

class ItemPriceHistoryController extends GetxController {
  ItemPriceHistoryController({Future<dynamic> Function(int itemId)? fetch})
    : _request = fetch ?? ((itemId) => ApiCallsV2.getItemHistory_v2(itemId: itemId));

  final Future<dynamic> Function(int itemId) _request;

  static const _maxAge = Duration(hours: 6);
  static const _timeout = Duration(seconds: 20);

  final _cache = <int, ({DateTime fetchedAt, List<ItemPricePoint> points})>{};
  final _inFlight = <int, Future<List<ItemPricePoint>?>>{};

  List<ItemPricePoint>? cached(int itemId) {
    final entry = _cache[itemId];
    if (entry == null || DateTime.now().difference(entry.fetchedAt) >= _maxAge) return null;
    return entry.points;
  }

  // Null on failure
  Future<List<ItemPricePoint>?> history(int itemId) {
    final points = cached(itemId);
    if (points != null) return Future.value(points);
    return _inFlight[itemId] ??= _fetch(itemId).whenComplete(() {
      _inFlight.remove(itemId);
    });
  }

  Future<List<ItemPricePoint>?> _fetch(int itemId) async {
    final Object? response;
    try {
      response = await _request(itemId).timeout(_timeout, onTimeout: () => null);
    } catch (_) {
      return null;
    }
    if (response is! Map<String, dynamic>) return null;
    final points = parseItemPriceHistory(response);
    _cache[itemId] = (fetchedAt: DateTime.now(), points: points);
    return points;
  }
}
