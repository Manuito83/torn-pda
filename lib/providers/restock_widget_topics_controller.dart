import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:torn_pda/models/appwidget/appwidget_restocks.dart';
import 'package:torn_pda/utils/appwidget/installed_widgets_info.dart';
import 'package:torn_pda/utils/appwidget/pda_widget_restocks.dart';
import 'package:torn_pda/utils/shared_prefs.dart';
import 'package:torn_pda/utils/topic_subscriptions.dart';
import 'package:torn_pda/utils/user_helper.dart';

class RestockWidgetTopicsController {
  final _topics = TopicSubscriptions('Restock widget');
  Future<void> _pending = Future.value();

  // Startup and token refresh rejoin all
  Future<void> reconcile({bool joinAll = false}) {
    if (!Platform.isAndroid) return Future.value();
    return _pending = _pending.then((_) => _reconcile(joinAll));
  }

  Future<void> _reconcile(bool joinAll) async {
    try {
      final widgetOn = (await getInstalledWidgetsInfo()).isRestockWidgetInstalled;
      final wanted = widgetOn && UserHelper.isApiKeyValid
          ? [for (final codeName in await watchedRestocks()) restockWidgetTopic(codeName)]
          : <String>[];
      final changes = restockTopicChanges(await Prefs().getRestockWidgetTopics(), wanted);
      await _topics.unsubscribe(changes.leave);
      await _topics.subscribe(joinAll ? wanted : changes.join);
      await Prefs().setRestockWidgetTopics(wanted);
      debugPrint('Restock widget topics: joined ${joinAll ? wanted : changes.join}, left ${changes.leave}');
      if (widgetOn && (changes.join.isNotEmpty || changes.leave.isNotEmpty)) {
        unawaited(refreshWidgetRestocksNow());
      }
    } catch (e) {
      debugPrint('Restock widget topics failed: $e');
    }
  }
}
