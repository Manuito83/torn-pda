import 'dart:io';

import 'package:home_widget/home_widget.dart';

const String pdaWidgetName = 'HomeWidgetTornPda';
const String rankedWarWidgetName = 'HomeWidgetRankedWar';
const String eventsWidgetName = 'HomeWidgetEvents';
const String messagesWidgetName = 'HomeWidgetMessages';
const String logsWidgetName = 'HomeWidgetLogs';
const String stocksWidgetName = 'HomeWidgetStocks';
const String foreignRestockWidgetName = 'HomeWidgetForeignRestock';

// Android class name and iOS kind
const List<String> allPdaWidgetNames = [
  pdaWidgetName,
  rankedWarWidgetName,
  'HomeWidgetCooldowns',
  'HomeWidgetCooldownSingle',
  'HomeWidgetBarSingle',
  'HomeWidgetTravel',
  'HomeWidgetChain',
  'HomeWidgetStatuses',
  eventsWidgetName,
  messagesWidgetName,
  logsWidgetName,
  stocksWidgetName,
  foreignRestockWidgetName,
];

class InstalledWidgetsInfo {
  final Set<String> names;

  InstalledWidgetsInfo({this.names = const {}});

  bool get isRankedWarWidgetInstalled => names.contains(rankedWarWidgetName);
  bool get isRestockWidgetInstalled => names.contains(foreignRestockWidgetName);
  bool get anyWidgetInstalled => names.isNotEmpty;

  // All but Ranked War read user data
  bool get needsUserData => names.any((name) => name != rankedWarWidgetName);
}

Future<InstalledWidgetsInfo> getInstalledWidgetsInfo() async {
  final installedWidgets = await HomeWidget.getInstalledWidgets();
  final names = <String>{};
  for (final widget in installedWidgets) {
    final name = Platform.isAndroid ? widget.androidClassName?.split('.').last : widget.iOSKind;
    if (allPdaWidgetNames.contains(name)) names.add(name!);
  }
  return InstalledWidgetsInfo(names: names);
}

// Android throws on missing provider classes
Future<void> updateInstalledWidgets([InstalledWidgetsInfo? installed]) async {
  installed ??= await getInstalledWidgetsInfo();
  for (final name in installed.names) {
    await HomeWidget.updateWidget(name: name, iOSName: name);
  }
}
