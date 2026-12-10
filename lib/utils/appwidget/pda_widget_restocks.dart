import 'dart:convert';
import 'dart:developer';
import 'dart:typed_data';

import 'package:home_widget/home_widget.dart';
import 'package:http/http.dart' as http;
import 'package:torn_pda/models/appwidget/appwidget_restocks.dart';
import 'package:torn_pda/models/profile/own_profile_basic.dart';
import 'package:torn_pda/models/travel/foreign_stock_in.dart';
import 'package:torn_pda/models/travel/stock_file.dart';
import 'package:torn_pda/models/travel/stock_forecast.dart';
import 'package:torn_pda/models/travel/stock_history_file.dart';
import 'package:torn_pda/models/travel/stock_sources.dart';
import 'package:torn_pda/utils/appwidget/installed_widgets_info.dart';
import 'package:torn_pda/utils/appwidget/widgets_last_open.dart';
import 'package:torn_pda/utils/background_prefs.dart';
import 'package:torn_pda/utils/remote_files.dart';
import 'package:workmanager/workmanager.dart';

const _historyTimeout = Duration(seconds: 6);
const _backupSources = [StockSource.yata, StockSource.prometheus];

Future<List<String>> watchedRestocks() async {
  try {
    return (jsonDecode(await BackgroundPrefs().getActiveRestocks()) as Map).keys.cast<String>().toList();
  } catch (_) {
    return [];
  }
}

Future<bool> _hasSavedApiKey() async {
  try {
    return (ownProfileBasicFromJson(await BackgroundPrefs().getOwnDetails()).userApiKey ?? '').isNotEmpty;
  } catch (_) {
    return false;
  }
}

const restockRetryTask = 'wm_restockRetry';
const _restockRetryDelay = Duration(seconds: 70);

Future<void> refreshWidgetRestocksNow({RestockNotice? notice}) async {
  if (!(await getInstalledWidgetsInfo()).isRestockWidgetInstalled || !await _hasSavedApiKey()) return;
  if (await widgetsArePaused()) return;
  final ahead = await refreshWidgetRestocks(notice: notice);
  await updateInstalledWidgets(InstalledWidgetsInfo(names: {foreignRestockWidgetName}));
  if (!ahead) return;
  try {
    await Workmanager().registerOneOffTask(
      'pdaWidget_restock_retry',
      restockRetryTask,
      initialDelay: _restockRetryDelay,
      constraints: Constraints(networkType: NetworkType.connected),
      existingWorkPolicy: ExistingWorkPolicy.replace,
    );
  } catch (e) {
    log("Widget restocks: retry not scheduled: $e");
  }
}

// True if the file is behind the notice
Future<bool> refreshWidgetRestocks({RestockNotice? notice}) async {
  var sameWatched = true;
  try {
    final watched = await watchedRestocks();
    final watchedJson = jsonEncode(watched);
    final files = await _widgetFiles();
    if (watched.isEmpty || files.sample) {
      await HomeWidget.saveWidgetData<String>('restocks_list', '[]');
      await HomeWidget.saveWidgetData<String>('restocks_watched', watchedJson);
      await HomeWidget.saveWidgetData<String>('restocks_source', '');
      await HomeWidget.saveWidgetData<String>('restocks_error', '');
      return false;
    }

    sameWatched = await HomeWidget.getWidgetData<String>('restocks_watched') == watchedJson;
    Map<String, ForeignStock>? stocks;
    StockSource? backup;
    Object failure = const FormatException('stock files old or broken');
    try {
      final read = await _readStockFiles(files);
      if (!read.reached) throw read.error!;
      final excluded = await _widgetMixExcluded();
      stocks = newestStockFile(
        firebase: read.firebase,
        worker: read.worker,
        now: DateTime.now(),
        keep: (stock) => stockInMix(stock.source, excluded),
      )?.stocks;
    } catch (e) {
      if (!restockBackupDue(e)) rethrow;
      failure = e;
    }
    if (stocks == null || stocks.isEmpty) {
      log("Widget restocks: stock files failed ($failure), trying backups");
      final read = await _backupStocks(error: failure);
      stocks = read.stocks;
      backup = read.source;
    }

    var rows = appWidgetRestockRows(stocks, watched).cast<Map<String, dynamic>>();
    if (backup == null) {
      final withHistory = await HomeWidget.getWidgetData<bool>('restocks_history_file') ?? false;
      final histories = withHistory ? await _restockHistories(files, rows) : const <String, dynamic>{};
      rows = withRestockTimes(rows, histories, now: DateTime.now());
    }
    await HomeWidget.saveWidgetData<String>('restocks_list', jsonEncode(rows));
    await HomeWidget.saveWidgetData<String>('restocks_watched', watchedJson);
    await HomeWidget.saveWidgetData<String>('restocks_source', backup?.label ?? '');
    await HomeWidget.saveWidgetData<String>('restocks_error', '');
    return notice != null && restockNoticeAhead(stocks, notice);
  } catch (e) {
    log("Widget restocks refresh failed: $e");
    // Rows of another watch list are wrong
    if (!sameWatched) await HomeWidget.saveWidgetData<String>('restocks_list', null);
    await HomeWidget.saveWidgetData<String>('restocks_error', 'Could not load stocks');
    return false;
  }
}

// Straight from R2, each file keeps its ETag and gzip for 304s
Future<({Uint8List? firebase, Uint8List? worker, bool reached, Object? error})> _readStockFiles(
  RemoteFiles files,
) async {
  var reached = false;
  final errors = <Object>[];
  Future<Uint8List?> read(String path, String slot) async {
    final etagKey = 'restocks_${slot}_etag';
    final gzipKey = 'restocks_${slot}_gzip';
    HeldFile<Uint8List>? held;
    try {
      final etag = await HomeWidget.getWidgetData<String>(etagKey) ?? '';
      final stored = await HomeWidget.getWidgetData<String>(gzipKey) ?? '';
      if (etag.isNotEmpty && stored.isNotEmpty) {
        final bytes = base64Decode(stored);
        held = (file: bytes, etag: etag, generatedAt: stockFileFromGzip(bytes).generatedAt);
      }
    } catch (_) {}
    try {
      final download = await files.downloadStockFile(path, viaWorker: false, etag: held?.etag ?? '');
      reached = true;
      final kept = heldAfter(
        held,
        download,
        (bytes) => (file: bytes, generatedAt: stockFileFromGzip(bytes).generatedAt),
      );
      if (kept != null && !identical(kept.file, held?.file)) {
        await HomeWidget.saveWidgetData<String>(etagKey, kept.etag);
        await HomeWidget.saveWidgetData<String>(gzipKey, base64Encode(kept.file));
      }
      return kept?.file;
    } catch (e) {
      log('Widget restocks: $path failed: $e');
      errors.add(e);
      return held?.file;
    }
  }

  final (firebase, worker) = await (read(stockFilePath, 'file'), read(workerStockFilePath, 'worker')).wait;
  return (firebase: firebase, worker: worker, reached: reached, error: errors.firstOrNull);
}

// No restock times from backups
Future<({Map<String, ForeignStock> stocks, StockSource source})> _backupStocks({required Object error}) async {
  for (final source in await _widgetBackupSources()) {
    try {
      final response = await http.get(Uri.parse(source.url!)).timeout(const Duration(seconds: 6));
      if (response.statusCode != 200) throw HttpStatusException(response.statusCode);
      final model = stockSourceModel(source, response.bodyBytes, now: DateTime.now())!;
      return (stocks: stocksByCodeName(model), source: source);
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
        viaWorker: false,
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

Future<void> shareMapHosts(String hosts) async {
  try {
    await HomeWidget.saveWidgetData<String>('map_hosts', hosts);
  } catch (e) {
    log("Widget restocks: hosts not shared: $e");
  }
}

Future<void> shareBlockedSources(String value) async {
  try {
    await HomeWidget.saveWidgetData<String>('restocks_blocked_sources', value);
    await _shareBackupUrls();
  } catch (e) {
    log("Widget restocks: mix not shared: $e");
  }
}

Future<Set<StockSource>> _widgetMixExcluded() async =>
    stockMixExcluded(await HomeWidget.getWidgetData<String>('restocks_blocked_sources') ?? '');

// Excluded sources are no backup either
Future<List<StockSource>> _widgetBackupSources() async {
  final excluded = await _widgetMixExcluded();
  return _backupSources.where((source) => !excluded.contains(source)).toList();
}

Future<void> _shareBackupUrls() async {
  final sources = await _widgetBackupSources();
  await HomeWidget.saveWidgetData<String>(
    'stock_backup_urls',
    jsonEncode([
      for (final source in sources) [source.label, source.url],
    ]),
  );
}

// Background isolates have no Remote Config
Future<RemoteFiles> _widgetFiles() async {
  final files = RemoteFiles();
  final hosts = await HomeWidget.getWidgetData<String>('map_hosts');
  if (hosts != null) files.hosts.setList(hosts);
  return files;
}

// The iOS extension downloads the files itself
Future<void> shareRestocksWithIosWidget() async {
  final files = await _widgetFiles();
  await HomeWidget.saveWidgetData<String>('restocks_watched', jsonEncode(await watchedRestocks()));
  await HomeWidget.saveWidgetData<String>('stock_file_url', files.sample ? '' : '${files.baseUrl}/$stockFilePath');
  await HomeWidget.saveWidgetData<String>(
    'stock_worker_file_url',
    files.sample ? '' : '${files.baseUrl}/$workerStockFilePath',
  );
  await HomeWidget.saveWidgetData<String>(
    'stock_history_url',
    files.sample ? '' : '${files.baseUrl}/${stockHistoryPath('{country}')}',
  );
  await HomeWidget.saveWidgetData<String>('stock_file_header', files.headers['x-pda-map'] ?? '');
  await HomeWidget.saveWidgetData<int>('restock_wide_margin', wideRestockMargin.inSeconds);
  await HomeWidget.saveWidgetData<int>('restock_history_max_age', stockHistoryMaxAge.inSeconds);
  await _shareBackupUrls();
}
