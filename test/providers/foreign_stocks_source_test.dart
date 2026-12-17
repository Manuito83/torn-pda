import 'package:flutter_test/flutter_test.dart';
import 'package:torn_pda/models/travel/stock_sources.dart';
import 'package:torn_pda/providers/settings_provider.dart';
import 'package:torn_pda/utils/sembast_db.dart';
import '../chat/chat_fakes.dart' show useTempPathProvider;

void main() {
  useTempPathProvider();

  setUp(() async {
    await PrefsDatabase.clearAll();
  });

  List<StockSource> sources(SettingsProvider settings) {
    final option = settings.foreignStocksShowPdaRemoteConfig;
    return stockSources(
      fileOption: option,
      filePicked: settings.foreignStocksFilePicked,
      preferred: settings.foreignStocksDataProvider,
    );
  }

  test('showing Torn PDA keeps the YATA player', () {
    final settings = SettingsProvider()..foreignStocksSource = StockSource.yata;

    expect(sources(settings), [StockSource.yata, StockSource.tornPda, StockSource.prometheus]);
  });

  test('file first moves the player only once', () {
    final settings = SettingsProvider()..foreignStocksSource = StockSource.yata;

    settings.foreignStocksPdaDefaultRemoteConfig = true;
    expect(sources(settings).first, StockSource.tornPda);

    settings.foreignStocksSource = StockSource.yata;
    settings.foreignStocksPdaDefaultRemoteConfig = true;
    expect(sources(settings).first, StockSource.yata);
  });

  test('a hidden option ignores a saved Torn PDA pick', () {
    final settings = SettingsProvider()
      ..foreignStocksSource = StockSource.tornPda
      ..foreignStocksMix = false
      ..foreignStocksShowPdaRemoteConfig = false;

    expect(sources(settings), [StockSource.prometheus, StockSource.yata]);
    expect(settings.foreignStocksExcluded, isEmpty);

    settings.foreignStocksPdaDefaultRemoteConfig = true;
    expect(sources(settings).first, StockSource.tornPda);
    expect(settings.foreignStocksExcluded, stockOutsideSources);
  });
}
