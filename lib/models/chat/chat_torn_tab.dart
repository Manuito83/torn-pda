import 'package:torn_chat_core/torn_url.dart';

int? tornTabIndex(List<String?> urls, Iterable<int> order, {bool Function(int)? live, int made = -1}) {
  final torn = [
    for (final i in order)
      if (i >= 0 && i < urls.length && isTornUrl(urls[i])) i,
  ];
  final found = torn.where((i) => live?.call(i) ?? true).firstOrNull ?? torn.firstOrNull;
  if (found != null || made < 0 || made >= urls.length) return found;
  return switch (urls[made]) {
    null || '' || 'about:blank' => made,
    _ => null,
  };
}
