import 'dart:async';
import 'dart:developer';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:get/get.dart';
import 'package:html/dom.dart' as dom;
import 'package:html/parser.dart';
import 'package:http/http.dart' as http;
import 'package:torn_pda/main.dart';
import 'package:torn_pda/models/items_model.dart';
import 'package:torn_pda/models/travel/foreign_stock_out.dart';
import 'package:torn_pda/models/travel/shop_capacity.dart';
import 'package:torn_pda/models/travel/stock_sources.dart';
import 'package:torn_pda/models/travel/travel_window.dart';
import 'package:torn_pda/providers/api/api_v1_calls.dart';
import 'package:torn_pda/providers/settings_provider.dart';
import 'package:torn_pda/providers/travel_report_controller.dart';
import 'package:torn_pda/torn-pda-native/stats/usage_counters.dart';
import 'package:torn_pda/utils/js_snippets/js_snippets.dart';
import 'package:torn_pda/utils/js_snippets/remote_snippets.dart';
import 'package:torn_pda/utils/shared_prefs.dart';

const _travelHomeSelector = ".travel-home, .travel-home-header-button";
const _stockRowsSelector = 'div[class*="stockTableWrapper"] div[class*="row___"]';
const _shopTitle = "[class*='titleContainer'] h4";
const _oldShopTitle = ".content-title > h4";
const _shopTitleSelector = "$_shopTitle, $_oldShopTitle";
const _shopMessage = '[class*="messageContent___"]';

// Answers once, also on page exit
const _waitForSelectorJS = '''
  return await new Promise((resolve) => {
    let done = false;
    let observer = null;
    let timer = null;
    const finish = () => {
      if (done) return;
      done = true;
      if (observer) observer.disconnect();
      clearTimeout(timer);
      window.removeEventListener("pagehide", finish);
      resolve(document.querySelector(selector) !== null);
    };
    if (document.querySelector(selector)) return finish();
    observer = new MutationObserver(() => {
      if (document.querySelector(selector)) finish();
    });
    observer.observe(document.documentElement, { childList: true, subtree: true });
    timer = setTimeout(finish, timeout);
    window.addEventListener("pagehide", finish);
  });
''';

class ForeignStocksWebviewHandler {
  final InAppWebViewController? webViewController;
  final Function(bool) onTravelStatusChanged;
  final SettingsProvider settingsProvider;

  DateTime? _foreignStocksSentTime;
  // Newest travel check wins
  int _travelCheck = 0;
  ({String country, int carried})? _landing;

  ForeignStocksWebviewHandler({
    required this.webViewController,
    required this.onTravelStatusChanged,
    required this.settingsProvider,
  });

  int _parseCost(String text) {
    text = text.replaceAll('\$', '').trim().toLowerCase();
    double multiplier = 1;
    if (text.endsWith('m')) {
      multiplier = 1000000;
      text = text.substring(0, text.length - 1);
    } else if (text.endsWith('b')) {
      multiplier = 1000000000;
      text = text.substring(0, text.length - 1);
    } else if (text.endsWith('k')) {
      multiplier = 1000;
      text = text.substring(0, text.length - 1);
    }

    text = text.replaceAll(',', '');
    final value = double.tryParse(text) ?? 0;
    return (value * multiplier).toInt();
  }

  Future<bool> _pageShows(String selector, Duration timeout) async {
    try {
      final result = await webViewController
          ?.callAsyncJavaScript(
            functionBody: _waitForSelectorJS,
            arguments: {"selector": selector, "timeout": timeout.inMilliseconds},
          )
          .timeout(timeout + const Duration(seconds: 2));
      return result?.value == true;
    } catch (_) {
      return false;
    }
  }

  Future<dom.Document> _freshDocument(dom.Document fallback) async {
    final html = await webViewController?.getHtml();
    return html != null ? parse(html) : fallback;
  }

  Future<void> assessTravel(dom.Document document) async {
    final check = ++_travelCheck;
    bool abroad = document.querySelectorAll(_travelHomeSelector).isNotEmpty;
    if (!abroad && await _pageShows(_travelHomeSelector, const Duration(seconds: 6))) {
      abroad = true;
      document = await _freshDocument(document);
    }
    // A newer page took over
    if (check != _travelCheck) return;

    if (abroad) {
      _handleTravelUI(document);
      _sendStockInformation(document);
      onTravelStatusChanged(true);
    } else {
      onTravelStatusChanged(false);
    }
  }

  Future<void> _handleTravelUI(dom.Document document) async {
    final shouldHideInfo = await Prefs().getRemoveForeignItemsDetails();
    final preventBasketKeyboard = await Prefs().getPreventBasketKeyboard();
    final foreignStocksBuyMaxEnabled = await Prefs().getForeignStocksBuyMaxEnabled();
    if (shouldHideInfo) {
      await webViewController?.evaluateJavascript(source: hideItemInfoJS());
    }
    if (foreignStocksBuyMaxEnabled) {
      await webViewController?.evaluateJavascript(source: buyMaxAbroadJS(preventBasketKeyboard: preventBasketKeyboard));
    }
    await _showBasket(document);
  }

  Future<void> _showBasket(dom.Document document) async {
    if (_shopCountry(document).isEmpty) {
      if (!await _pageShows(_shopTitleSelector, const Duration(seconds: 7))) return;
      document = await _freshDocument(document);
    }
    final country = _shopCountry(document);
    if (country.isEmpty) return;
    if (_shopCarrying(document) == null && await _pageShows(_shopMessage, const Duration(seconds: 7))) {
      document = await _freshDocument(document);
    }
    final carrying = _shopCarrying(document);

    if (carrying != null) {
      await Prefs().setForeignStocksShopCapacity(baseShopCapacity(carrying, DateTime.now()));
      final landing = _landing;
      if (landing == null || landing.country != country || carrying.carried < landing.carried) {
        _landing = (country: country, carried: carrying.carried);
      }
    }

    if (!settingsProvider.travelBasketShopEnabledRemoteConfig) return;
    if (!await Prefs().getForeignStocksHighlightBasket()) return;
    final basket = (await Prefs().getForeignStocksBaskets())[country];
    final valid =
        basket != null &&
        savedForThisTrip(
          countryCode: basket.countryCode,
          savedAt: basket.savedAt,
          shopCountryCode: country,
          now: DateTime.now(),
          reductionPercent: settingsProvider.travelTimeReduction,
        );
    await webViewController?.evaluateJavascript(
      source: basketAbroadJS(valid ? basket : null, carriedAtLanding: _landing?.carried ?? 0),
    );
  }

  ShopCarrying? _shopCarrying(dom.Document document) {
    final message = document.querySelector(_shopMessage)?.text;
    return message == null ? null : shopCarrying(message);
  }

  // Three letter code, empty if unknown
  String _shopCountry(dom.Document document) {
    final h4 = document.querySelector(_shopTitle) ?? document.querySelector(_oldShopTitle);
    final title = h4?.text.trim() ?? "";
    return title.length < 3 ? "" : title.substring(0, 3).toLowerCase();
  }

  List<dom.Element> _stockRows(dom.Document document) {
    // Find item elements
    final elements = <dom.Element>[];

    // Find wrappers
    for (final wrapper in document.querySelectorAll('div[class*="stockTableWrapper"]')) {
      // Find rows (divs with class row___)
      elements.addAll(wrapper.querySelectorAll('div[class*="row___"]'));
    }
    return elements;
  }

  Future<void> _sendStockInformation(dom.Document document) async {
    var elements = _stockRows(document);

    // Retry if empty as it might take additional time to load after [assessTravel] is called
    if (elements.isEmpty && await _pageShows(_stockRowsSelector, const Duration(seconds: 7))) {
      document = await _freshDocument(document);
      elements = _stockRows(document);
    }

    if (elements.isNotEmpty) {
      try {
        // Parse stocks
        final items = <ForeignStockOutItem>[];
        for (final el in elements) {
          int id = 0;
          int quantity = -1;
          int cost = 0;

          // ID
          final img = el.querySelector("img.torn-item");
          if (img != null) {
            final src = img.attributes['src'] ?? "";
            final match = RegExp(r'/items/(\d+)/').firstMatch(src);
            if (match != null) {
              id = int.tryParse(match.group(1)!) ?? 0;
            }
          }

          // Cost & Stock
          final spans = el.querySelectorAll("span");
          for (final span in spans) {
            final text = span.text.trim();
            // Cost
            if (text.contains('\$') && span.attributes['aria-hidden'] != 'true') {
              cost = _parseCost(text);
            }
            // Stock
            if (text.toLowerCase().contains('stock')) {
              final parent = span.parent;
              if (parent != null) {
                quantity = int.tryParse(parent.text.replaceAll(RegExp(r"[^0-9]"), "")) ?? 0;
              }
            }
          }

          if (quantity == -1) quantity = 0;

          if (id != 0 && cost != 0) {
            items.add(ForeignStockOutItem(id: id, quantity: quantity, cost: cost));
          }
        }

        final country = _shopCountry(document);
        if (country.isEmpty) return;

        final stockModel = ForeignStockOutModel(
          client: "Torn PDA",
          version: appVersion,
          authorName: "Manuito",
          authorId: 2225097,
          country: country,
          items: items,
        );

        if (kDebugMode) {
          await _printItemFoundFlutterSide(stockModel);
        }

        if (stockModel.items.isEmpty) {
          log("Foreign stocks are empty!!");
          return;
        }

        // Avoid repetitive submissions
        if (_foreignStocksSentTime != null && (DateTime.now().difference(_foreignStocksSentTime!).inSeconds) < 3) {
          return;
        }
        _foreignStocksSentTime = DateTime.now();

        final body = foreignStockOutModelToJson(stockModel);
        var futures = <Future>[];
        if (settingsProvider.yataUploadEnabledRemoteConfig) {
          futures.add(
            _uploadStocks(provider: "YATA", url: Uri.parse('https://yata.yt/api/v1/travel/import/'), body: body),
          );
        }
        if (settingsProvider.prometheusUploadEnabledRemoteConfig) {
          futures.add(_uploadStocks(provider: "Prometheus", url: Uri.parse(StockSource.prometheus.url!), body: body));
        }
        if (Get.isRegistered<TravelReportController>()) {
          futures.add(Get.find<TravelReportController>().sendVisit(stockModel));
        }

        await Future.wait(futures);
      } catch (e) {
        // Error parsing
      }
    }
  }

  /// Fire-and-forget upload with a couple of retries
  Future<void> _uploadStocks({required String provider, required Uri url, required String body}) async {
    const retryDelays = [Duration(seconds: 2), Duration(seconds: 5)];
    String error = "";
    Object? failure;
    int? status;

    for (int attempt = 0; attempt <= retryDelays.length; attempt++) {
      try {
        final response = await http
            .post(url, headers: const <String, String>{'Content-Type': 'application/json; charset=UTF-8'}, body: body)
            .timeout(const Duration(seconds: 12));

        log("$provider replied with status code ${response.statusCode}. Response: ${response.body}");
        if (response.statusCode == 200) return;
        error = "Status code ${response.statusCode}";
        status = response.statusCode;
        failure = null;
        // Client errors... does not make sense to retry
        if (response.statusCode < 500) break;
      } on TimeoutException catch (e) {
        error = "Timed out";
        failure = e;
      } on SocketException catch (e) {
        error = "Connection error: $e";
        failure = e;
      } on http.ClientException catch (e) {
        error = "Connection error: $e";
        failure = e;
      } catch (e) {
        error = "Catched exception: $e";
        failure = e;
        break;
      }

      if (attempt < retryDelays.length) {
        await Future.delayed(retryDelays[attempt]);
      }
    }

    log('Error sending Foreign Stocks to $provider: $error');
    unawaited(UsageCounters.apiError(provider.toLowerCase(), failure, status: failure == null ? status : null));
    logToUser("Error sending Foreign Stocks to $provider");
  }

  Future<void> _printItemFoundFlutterSide(ForeignStockOutModel stockModel) async {
    var logMsg = StringBuffer();
    logMsg.writeln('\n--------------------------------------------------');
    logMsg.writeln('SENDING TRAVEL DATA');
    logMsg.writeln('Country: ${stockModel.country}');
    logMsg.writeln('Client: ${stockModel.client} (v${stockModel.version})');
    logMsg.writeln('Author: ${stockModel.authorName} (${stockModel.authorId})');
    logMsg.writeln('--------------------------------------------------');

    Map<String, String> itemNames = {};
    try {
      var apiResult = await ApiCallsV1.getItems();
      if (apiResult is ItemsModel && apiResult.items != null) {
        for (var item in stockModel.items) {
          if (apiResult.items!.containsKey(item.id.toString())) {
            itemNames[item.id.toString()] = apiResult.items![item.id.toString()]!.name ?? "Unknown";
          }
        }
      }
    } catch (e) {
      log("Error fetching items for debug log: $e");
    }

    if (itemNames.isNotEmpty) {
      logMsg.writeln('${"ID".padRight(10)} | ${"Name".padRight(25)} | ${"Cost".padRight(15)} | Quantity');
      logMsg.writeln('--------------------------------------------------');
      for (var item in stockModel.items) {
        String name = itemNames[item.id.toString()] ?? "Unknown";
        if (name.length > 24) name = "${name.substring(0, 21)}...";
        logMsg.writeln(
          '${item.id.toString().padRight(10)} | ${name.padRight(25)} | ${item.cost.toString().padRight(15)} | ${item.quantity}',
        );
      }
    } else {
      logMsg.writeln('${"ID".padRight(10)} | ${"Cost".padRight(15)} | Quantity');
      logMsg.writeln('--------------------------------------------------');
      for (var item in stockModel.items) {
        logMsg.writeln('${item.id.toString().padRight(10)} | ${item.cost.toString().padRight(15)} | ${item.quantity}');
      }
    }
    logMsg.writeln('--------------------------------------------------');
    log(logMsg.toString());
  }
}
