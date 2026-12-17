import 'dart:async';

import 'chat_fakes.dart';

Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  resetTestChat();
  await testMain();
}
