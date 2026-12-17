import 'package:torn_pda/config/webview_config.dart';

export 'package:torn_chat_core/torn_url.dart';

String get webviewUserAgentSuffix {
  const unknown = '##deviceBrand=unknown##deviceModel=unknown##deviceSoftware=unknown##';
  final device = WebviewConfig.userAgentForUser.isNotEmpty ? WebviewConfig.userAgentForUser : unknown;
  return '${WebviewConfig.agent} $device'.trim();
}
