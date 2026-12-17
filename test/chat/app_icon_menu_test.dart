import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:torn_pda/models/chat/chat_rooms.dart';
import 'package:torn_pda/providers/chat/chat_backup.dart';
import 'package:torn_pda/providers/chat/chat_prefs.dart';
import 'package:torn_pda/providers/chat/chat_prefs_store.dart';
import 'package:torn_pda/utils/app_icon_menu.dart';
import 'package:torn_pda/utils/shared_prefs.dart';
import 'package:torn_pda/widgets/chat/native_chat.dart';

import 'chat_fakes.dart';

void main() {
  useTempPathProvider();

  final published = <List<String>>[];
  final titles = <String>[];
  late AppIconMenuController menu;

  setUp(() {
    published.clear();
    titles.clear();
    menu = AppIconMenuController(
      setItems: (items) async {
        published.add([for (final i in items) i.type]);
        titles.addAll(items.map((i) => i.localizedTitle));
      },
    );
    pdaChat().prefs.inAppEnabled = true;
    pdaChat().session.keyValid.value = true;
    pdaChat().prefs.shortcutCache = [];
  });

  test('only sections and chats with a title make it to the menu', () {
    final names = {'faction': 'Faction', 'dm:7': 'Bravo'};
    final items = appIconMenuItems(['chat:dm:7', '', 'open_gym', 'chat:company', 'open_old'], (id) => names[id]);
    expect([for (final i in items) (i.type, i.localizedTitle)], [('chat:dm:7', 'Bravo'), ('open_gym', 'Gym')]);

    final twice = appIconMenuItems(['open_gym', 'chat:dm:7', 'open_gym', 'chat:dm:7'], (id) => names[id]);
    expect(twice.map((i) => i.type), ['open_gym', 'chat:dm:7']);
  });

  test('a chat has a title only while the chat can open it', () {
    expect(NativeChat.shortcutTitle('faction'), 'Faction');
    expect(NativeChat.shortcutTitle('dm:7'), isNull);
    pdaChat().prefs.shortcutCache = ['dm:7|Bravo'];
    expect(NativeChat.shortcutTitle('dm:7'), 'Bravo');

    pdaChat().prefs.setRoomState('faction', ChatRoomState.hidden);
    addTearDown(() => pdaChat().prefs.setRoomState('faction', ChatRoomState.live));
    expect(NativeChat.shortcutTitle('faction'), isNull);

    pdaChat().session.keyValid.value = false;
    expect(NativeChat.shortcutTitle('dm:7'), isNull);
    pdaChat().session.keyValid.value = true;
    pdaChat().prefs.inAppEnabled = false;
    expect(NativeChat.shortcutTitle('dm:7'), isNull);
  });

  test('a slot change publishes and caches chat titles', () async {
    await menu.setSlots([for (final s in AppIconMenuController.sections) s.type]);
    await menu.setSlot(1, 'chat:faction');
    expect(published.last, ['open_torn', 'chat:faction', 'open_crimes', 'open_travel']);
    expect(await Prefs().getAppIconMenu(), ['open_torn', 'chat:faction', 'open_crimes', 'open_travel']);
    expect(pdaChat().prefs.shortcutCache, ['faction|Faction']);

    pdaChat().session.keyValid.value = false;
    await menu.setSlot(3, '');
    expect(published.last, ['open_torn', 'open_crimes']);
    expect(pdaChat().prefs.shortcutCache, ['faction|Faction']);
  });

  test('a change before the saved menu loads builds on it', () async {
    await Prefs().setAppIconMenu(['open_travel', '', 'chat:dm:7', 'open_torn']);
    pdaChat().prefs.shortcutCache = ['dm:7|Bravo'];
    await Future.wait([menu.publish(), menu.setSlot(1, 'open_gym')]);
    expect(menu.slots.value, ['open_travel', 'open_gym', 'chat:dm:7', 'open_torn']);
    expect(published.first, ['open_travel', 'chat:dm:7', 'open_torn']);
    expect(published.last, ['open_travel', 'open_gym', 'chat:dm:7', 'open_torn']);
    expect(titles.take(3), ['Travel', 'Bravo', 'Torn Home']);
  });

  test('the app icon menu comes back with the chat settings', () async {
    final registered = Get.find<AppIconMenuController>();
    final prefs = ChatPrefs(MemoryChatPrefsStore());
    addTearDown(prefs.dispose);
    await registered.setSlots(['chat:faction', 'open_gym', '', 'open_torn']);
    final exported = ChatBackup.export(prefs, DateTime.now(), appIconMenu: registered.slots.value);
    await registered.setSlots([for (final s in AppIconMenuController.sections) s.type]);

    final restore = pdaChat().slots.onBackupApplied!;
    await restore(ChatBackup.parse(exported).appIconMenu);
    expect(registered.slots.value, ['chat:faction', 'open_gym', '', 'open_torn']);
    final short = jsonEncode({
      'version': 1,
      'prefs': {
        'appIconMenu': ['open_gym'],
      },
    });
    await restore(ChatBackup.parse(short).appIconMenu);
    expect(registered.slots.value, ['chat:faction', 'open_gym', '', 'open_torn']);
  });
}
