import 'package:torn_pda/providers/chat/chat_prefs.dart';
import 'package:torn_pda/providers/chat/pda_chat_hosts.dart';

mixin ChatPrefsStorage {
  Future<bool> getTornChatDmPush() => const PdaChatPrefsStore().getTornChatDmPush();

  Future<bool> getNativeChatWarnApiKey() => const PdaChatPrefsStore().getNativeChatWarnApiKey();
}
