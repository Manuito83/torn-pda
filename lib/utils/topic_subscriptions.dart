import 'dart:developer';
import 'dart:io';

import 'package:firebase_messaging/firebase_messaging.dart';

const _callTimeout = Duration(seconds: 20);

class TopicSubscriptions {
  TopicSubscriptions(this.label);

  final String label;
  Future<void> _queue = Future.value();

  Future<void> get queue => _queue;

  Future<void> subscribe(Iterable<String> list) => _each(list, FirebaseMessaging.instance.subscribeToTopic);

  Future<void> unsubscribe(Iterable<String> list) => _each(list, FirebaseMessaging.instance.unsubscribeFromTopic);

  // One queue, so calls land in order
  Future<void> _each(Iterable<String> list, Future<void> Function(String) call) {
    final pending = list.toList();
    return _queue = _queue.then((_) async {
      if (Platform.isWindows) return;
      for (final topic in pending) {
        try {
          await call(topic).timeout(_callTimeout);
        } catch (e) {
          log('$label: $topic failed: $e');
        }
      }
    });
  }
}
