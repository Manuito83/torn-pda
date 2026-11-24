import 'dart:async';

import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:torn_pda/providers/chat/chat_prefs.dart';
import 'package:torn_pda/providers/chat/chat_stats_host.dart';
import 'package:torn_pda/torn-pda-native/stats/stats_controller.dart';
import 'package:torn_pda/widgets/chat/native_chat.dart';

class PdaChatStatsHost extends ChatStatsHost {
  const PdaChatStatsHost();

  @override
  void countStat(String feature, [int by = 1]) => unawaited(StatsController.chat.count(feature, by));

  @override
  void countSent(String roomId) => countStat('sent_${StatsController.chat.roomKind(roomId)}');

  @override
  void reportNonFatal(String source, String reason, [StackTrace? stack]) => reason.isEmpty
      // Plain message keeps its old issue
      ? FirebaseCrashlytics.instance.recordError(source, stack)
      : FirebaseCrashlytics.instance.recordError(StateError(source), stack ?? StackTrace.current, reason: reason);

  @override
  void recordUnknownRoom(String roomId) => StatsController.chat.unknownRoom(roomId);

  @override
  void recordHealth(Map<dynamic, dynamic> data) => StatsController.chat.health(data);

  @override
  void recordNotificationOpen(String source, String target) => StatsController.chat.notificationOpen(source, target);

  @override
  void reportStats(ChatPrefs prefs, {required bool remote, required bool loaded}) => unawaited(
    StatsController.chat.report(
      prefs,
      remote: remote,
      loaded: loaded,
      hideWeb: pdaChat().tornTab.web?.chatRemovalActiveGlobal ?? false,
    ),
  );
}
