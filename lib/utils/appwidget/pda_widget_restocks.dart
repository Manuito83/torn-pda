import 'dart:convert';
import 'dart:developer';

import 'package:home_widget/home_widget.dart';
import 'package:http/http.dart' as http;
import 'package:torn_pda/models/appwidget/appwidget_restocks.dart';
import 'package:torn_pda/models/travel/stock_file.dart';
import 'package:torn_pda/models/travel/stock_forecast.dart';
import 'package:torn_pda/models/travel/stock_history_file.dart';
import 'package:torn_pda/models/travel/stock_sources.dart';
import 'package:torn_pda/utils/background_prefs.dart';
import 'package:torn_pda/utils/remote_files.dart';

const _historyTimeout = Duration(seconds: 6);
const _backupSources = [StockSource.yata, StockSource.prometheus];

Future<List<String>> _watchedRestocks() async {
  try {
    return (jsonDecode(await BackgroundPrefs().getActiveRestocks()) as Map).keys.cast<String>().toList();
  } catch (_) {
    return [];
  }
}

Future<void> refreshWidgetRestocks() async {
  var sameWatched = true;
  try {
    final watched = await _watchedRestocks();
    final watchedJson = jsonEncode(watched);
    final files = RemoteFiles();
    if (watched.isEmpty || files.sample) {
      await HomeWidget.saveWidgetData<String>('restocks_list', '[]');
      await HomeWidget.saveWidgetData<String>('restocks_watched', watchedJson);
      await HomeWidget.saveWidgetData<String>('restocks_source', '');
      await HomeWidget.saveWidgetData<String>('restocks_error', '');
      return;
    }

    // A new watch list skips the ETag
    sameWatched = await HomeWidget.getWidgetData<String>('restocks_watched') == watchedJson;
    final etag = sameWatched ? await HomeWidget.getWidgetData<String>('restocks_etag') ?? '' : '';
    List<Map<String, dynamic>>? rows;
    StockSource? backup;
    try {
      final download = await files.download(stockFilePath, etag: etag);
      if (download.bytes case final bytes?) {
        rows = appWidgetRestockRows(stockFileFromGzip(bytes).stocks, watched);
        await HomeWidget.saveWidgetData<String>('restocks_etag', download.etag);
      }
    } catch (e) {
      if (!restockBackupDue(e)) rethrow;
      log("Widget restocks: stock file failed ($e), trying backups");
      final read = await _backupRows(watched, error: e);
      rows = read.rows;
      backup = read.source;
      await HomeWidget.saveWidgetData<String>('restocks_etag', '');
    }

    if (backup == null) {
      // 304 keeps the rows, times may change
      final stored = rows == null ? await HomeWidget.getWidgetData<String>('restocks_list') : null;
      if (stored != null) rows = (jsonDecode(stored) as List).cast<Map<String, dynamic>>();
      if (rows != null) {
        final withHistory = await HomeWidget.getWidgetData<bool>('restocks_history_file') ?? false;
        final histories = withHistory ? await _restockHistories(files, rows) : const <String, dynamic>{};
        rows = withRestockTimes(rows, histories, now: DateTime.now());
      }
    }
    if (rows != null) {
      await HomeWidget.saveWidgetData<String>('restocks_list', jsonEncode(rows));
      await HomeWidget.saveWidgetData<String>('restocks_watched', watchedJson);
    }
    await HomeWidget.saveWidgetData<String>('restocks_source', backup?.label ?? '');
    await HomeWidget.saveWidgetData<String>('restocks_error', '');
  } catch (e) {
    log("Widget restocks refresh failed: $e");
    // Rows of another watch list are wrong
    if (!sameWatched) await HomeWidget.saveWidgetData<String>('restocks_list', null);
    await HomeWidget.saveWidgetData<String>('restocks_error', 'Could not load stocks');
  }
}

// No restock times from backups
Future<({List<Map<String, dynamic>> rows, StockSource source})> _backupRows(
  List<String> watched, {
  required Object error,
}) async {
  for (final source in _backupSources) {
    try {
      final response = await http.get(Uri.parse(source.url!)).timeout(const Duration(seconds: 6));
      if (response.statusCode != 200) throw HttpStatusException(response.statusCode);
      final model = stockSourceModel(source, response.bodyBytes, now: DateTime.now())!;
      return (rows: appWidgetRestockRows(stocksByCodeName(model), watched), source: source);
    } catch (e) {
      log("Widget restocks: ${source.label} failed: $e");
    }
  }
  throw error;
}

// Failed or 304 keeps the last read
Future<Map<String, dynamic>> _restockHistories(RemoteFiles files, List<Map<String, dynamic>> rows) async {
  Map<String, dynamic> stored;
  try {
    stored = jsonDecode(await HomeWidget.getWidgetData<String>('restocks_history') ?? '{}') as Map<String, dynamic>;
  } catch (_) {
    stored = {};
  }
  final histories = <String, dynamic>{};
  for (final country in restockHistoryCountries(rows)) {
    final previous = stored[country] as Map<String, dynamic>?;
    try {
      final download = await files.downloadStockFile(
        stockHistoryPath(country),
        viaWorker: true,
        etag: previous?['etag'] as String? ?? '',
        timeout: _historyTimeout,
      );
      final bytes = download.bytes;
      histories[country] = bytes == null ? previous : {...restockHistoryFromGzip(bytes), 'etag': download.etag};
    } catch (e) {
      log("Widget restocks: $country history failed: $e");
      histories[country] = previous;
    }
  }
  await HomeWidget.saveWidgetData<String>('restocks_history', jsonEncode(histories));
  return histories;
}

Future<void> shareRestockHistorySwitch(bool on) async {
  try {
    await HomeWidget.saveWidgetData<bool>('restocks_history_file', on);
  } catch (e) {
    log("Widget restocks: switch not shared: $e");
  }
}

// The iOS extension downloads the files itself
Future<void> shareRestocksWithIosWidget() async {
  final files = RemoteFiles();
  await HomeWidget.saveWidgetData<String>('restocks_watched', jsonEncode(await _watchedRestocks()));
  await HomeWidget.saveWidgetData<String>('stock_file_url', files.sample ? '' : '${files.baseUrl}/$stockFilePath');
  await HomeWidget.saveWidgetData<String>(
    'stock_history_url',
    files.sample ? '' : '${files.baseUrl}/${stockHistoryPath('{country}')}',
  );
  await HomeWidget.saveWidgetData<String>('stock_file_header', files.headers['x-pda-map'] ?? '');
  await HomeWidget.saveWidgetData<int>('restock_wide_margin', wideRestockMargin.inSeconds);
  await HomeWidget.saveWidgetData<int>('restock_history_max_age', stockHistoryMaxAge.inSeconds);
  await HomeWidget.saveWidgetData<String>(
    'stock_backup_urls',
    jsonEncode([
      for (final source in _backupSources) [source.label, source.url],
    ]),
  );
}
