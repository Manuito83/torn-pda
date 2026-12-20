import 'dart:convert';
import 'dart:developer';

import 'package:home_widget/home_widget.dart';
import 'package:torn_pda/models/appwidget/appwidget_api_model.dart';
import 'package:torn_pda/models/appwidget/appwidget_lists.dart';
import 'package:torn_pda/models/appwidget/appwidget_stocks.dart';
import 'package:torn_pda/models/stockmarket/stockmarket_model.dart';
import 'package:torn_pda/models/stockmarket/stockmarket_user_model.dart';
import 'package:torn_pda/providers/api/api_utils.dart';
import 'package:torn_pda/providers/api/api_v1_calls.dart';
import 'package:torn_pda/providers/api/api_v2_calls.dart';
import 'package:torn_pda/utils/appwidget/installed_widgets_info.dart';

Future<void> refreshWidgetLists(String apiKey, InstalledWidgetsInfo installed, AppWidgetApiModel user) async {
  try {
    final withCounter = installed.names.contains(pdaWidgetName);
    final withMessages = installed.names.contains(messagesWidgetName);
    final selections = [
      if (installed.names.contains(eventsWidgetName)) 'events',
      if (withMessages) 'messages' else if (withCounter) 'newmessages',
    ];
    if (selections.isNotEmpty) {
      var lists = await ApiCallsV2.getAppWidgetUser_v2(
        selections: selections.join(','),
        apiKey: apiKey,
        limit: withCounter ? 100 : appWidgetListLimit,
      );
      // One refused selection fails them all
      if (selections.length > 1 && selectionRefused(lists)) {
        lists = await ApiCallsV2.getAppWidgetUser_v2(selections: 'events', apiKey: apiKey);
      }
      if (lists is Map) {
        final events = appWidgetEvents(lists['events'], newIds: appWidgetNewIds(user.events));
        if (events != null) HomeWidget.saveWidgetData<String>('events_list', jsonEncode(events));
        final messages = withMessages ? appWidgetMessages(lists['messages']) : null;
        if (messages != null) HomeWidget.saveWidgetData<String>('messages_list', jsonEncode(messages));
        final unseen = withCounter ? appWidgetUnseenCount(lists['messages']) : null;
        if (unseen != null) HomeWidget.saveWidgetData<int>('messages', unseen);
      }
    }

    if (installed.names.contains(logsWidgetName)) {
      final response = await ApiCallsV2.getAppWidgetUser_v2(selections: 'log', apiKey: apiKey);
      if (response is ApiError && response.errorId == 16) {
        HomeWidget.saveWidgetData<String>('logs_list', '[]');
        HomeWidget.saveWidgetData<String>('logs_error', logsAccessLevelError);
      } else if (response is Map) {
        final logs = appWidgetLogs(response['log']);
        if (logs != null) {
          HomeWidget.saveWidgetData<String>('logs_list', jsonEncode(logs));
          HomeWidget.saveWidgetData<String>('logs_error', '');
        }
      }
    }
  } catch (e) {
    log("Widget lists refresh failed: $e");
  }
}

Future<void> refreshWidgetStocks(String apiKey, StockMarketUserModel? userStocks) async {
  try {
    final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    Map<String, dynamic> prices = {};
    try {
      prices = jsonDecode(await HomeWidget.getWidgetData<String>('stocks_prices') ?? '{}');
    } catch (_) {}

    final pricesAt = await HomeWidget.getWidgetData<int>('stocks_prices_at') ?? 0;
    var portfolio = now - pricesAt < stockPricesMaxAgeSeconds ? appWidgetStockPortfolio(userStocks, prices) : null;

    // Stale prices or a new stock
    if (portfolio == null) {
      await HomeWidget.saveWidgetData<int>('stocks_prices_at', now);
      final market = await ApiCallsV1.getAllStocks(forcedApiKey: apiKey);
      if (market is StockMarketModel) {
        prices = appWidgetStockPrices(market);
        final ownedIds = {
          for (final stock in userStocks?.stocks?.values ?? const <Stock>[])
            if (stock.stockId != null && prices.containsKey('${stock.stockId}')) stock.stockId!,
        };
        final dayStarts = await Future.wait(
          ownedIds.map(
            (id) async => stockDayStartPrice(await ApiCallsV2.getAppWidgetStock_v2(stockId: id, apiKey: apiKey)),
          ),
        );
        for (final (index, id) in ownedIds.indexed) {
          final dayStart = dayStarts[index];
          if (dayStart != null) prices['$id']!['dayStart'] = dayStart;
        }
        await HomeWidget.saveWidgetData<String>('stocks_prices', jsonEncode(prices));
        portfolio = appWidgetStockPortfolio(userStocks, prices);
      }
    }

    if (portfolio != null) HomeWidget.saveWidgetData<String>('stocks_portfolio', jsonEncode(portfolio));
  } catch (e) {
    log("Widget stocks refresh failed: $e");
  }
}

Future<void> clearWidgetListsAndStocks() async {
  await HomeWidget.saveWidgetData<String>('events_list', '[]');
  await HomeWidget.saveWidgetData<String>('messages_list', '[]');
  await HomeWidget.saveWidgetData<int>('messages', null);
  await HomeWidget.saveWidgetData<String>('logs_list', '[]');
  await HomeWidget.saveWidgetData<String>('logs_error', '');
  await HomeWidget.saveWidgetData<String>('stocks_portfolio', '');
  await HomeWidget.saveWidgetData<bool>('stocks_denied', false);
  await HomeWidget.saveWidgetData<String>('restocks_list', '[]');
  await HomeWidget.saveWidgetData<String>('restocks_etag', '');
}
