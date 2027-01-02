import 'package:flutter_font_icons/flutter_font_icons.dart';
import 'package:get/get.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:torn_pda/models/chat/chat_models.dart';
import 'package:torn_pda/models/chat/chat_ranked_war.dart';
import 'package:torn_pda/models/chat/chat_script_link.dart';
import 'package:torn_pda/models/chat/chat_watch.dart';
import 'package:torn_pda/models/tabsave_model.dart';
import 'package:torn_pda/pages/chat/settings/chat_testing_settings_page.dart';
import 'package:torn_pda/pages/settings/app_icon_menu_page.dart';
import 'package:torn_pda/models/territory_map/map_share.dart';
import 'package:torn_pda/models/territory_map/map_usage.dart';
import 'package:torn_pda/providers/ffscouter_cache_controller.dart';
import 'package:torn_pda/providers/friends_provider.dart';
import 'package:torn_pda/providers/inventory_provider.dart';
import 'package:torn_pda/providers/player_notes_controller.dart';
import 'package:torn_pda/providers/profile_api_calls_controller.dart';
import 'package:torn_pda/providers/settings_provider.dart';
import 'package:torn_pda/providers/stakeouts_controller.dart';
import 'package:torn_pda/providers/targets_provider.dart';
import 'package:torn_pda/providers/territory_map_usage.dart';
import 'package:torn_pda/providers/user_controller.dart';
import 'package:torn_pda/providers/userscripts_provider.dart';
import 'package:torn_pda/providers/webview_provider.dart';
import 'package:torn_pda/utils/app_icon_menu.dart';
import 'package:torn_pda/utils/shared_prefs.dart';
import 'package:torn_pda/utils/territory_map/territory_map_chat.dart';
import 'package:torn_pda/utils/user_helper.dart';
import 'package:torn_pda/utils/webview_dialog_helper.dart';
import 'package:torn_pda/widgets/chat/chat_chain_sheets.dart';
import 'package:torn_pda/widgets/chat/hub_settings.dart';
import 'package:torn_pda/widgets/chat/chat_faction_cards.dart';
import 'package:torn_pda/widgets/chat/chat_faction_ops_widgets.dart';
import 'package:torn_pda/widgets/chat/chat_feature_slots.dart';
import 'package:torn_pda/widgets/chat/chat_map_card.dart';
import 'package:torn_pda/widgets/chat/chat_player_actions_widgets.dart';
import 'package:torn_pda/widgets/chat/chat_script_widgets.dart';
import 'package:torn_pda/widgets/chat/chat_toast.dart';
import 'package:torn_pda/widgets/chat/native_chat.dart';
import 'package:torn_pda/widgets/diagrams/feature_diagrams.dart';
import 'package:torn_pda/widgets/player_notes_dialog.dart';
import 'package:torn_pda/widgets/profile_check/profile_check_add_button.dart';
import 'package:torn_pda/widgets/territory_map/map_link_picker.dart';
import 'package:torn_pda/widgets/territory_map/map_thumbnail.dart';

ChatFeatureSlots buildPdaChatFeatureSlots(NativeChat chat) {
  var askedFriends = false;
  return ChatFeatureSlots(
    factionTitlePillsBuilder: (context, roomId, builder, {chainOnly = false}) => ChatFactionOpsBuilder(
      prefs: chat.prefs,
      builder: (context, now) =>
          builder(context, now.isEmpty ? null : ChatFactionPills(now: now, chainOnly: chainOnly, roomId: roomId)),
    ),
    factionInboxFooterBuilder: (context) => ChatFactionFooter(prefs: chat.prefs),
    factionTestStripBuilder: (context, roomId) => ChatTestStrip(roomId: roomId),
    factionRosterActionsBuilder: (context, roomId) => [
      ChatRetalRadar(prefs: chat.prefs, roomId: roomId),
      Semantics(
        button: true,
        label: 'Chain options',
        excludeSemantics: true,
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: () => showChatChainSheet(context, roomId: roomId),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
            child: Icon(
              MaterialCommunityIcons.sword_cross,
              size: 20,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      ),
    ],
    activeWarEnemyId: (context) {
      if (!Get.isRegistered<UserController>()) return null;
      final ranked = Get.isRegistered<ProfileApiCallsController>()
          ? Get.find<ProfileApiCallsController>().factionRankedWar
          : null;
      return warOf(ranked, UserHelper.factionId, DateTime.now())?.enemyId;
    },
    specialMessageBuilder: (context, message, {required foreground, required isMine}) =>
        switch (chatSpecialOf(message, factionRoom: true, now: DateTime.now())) {
          (hit: final call?, retal: _, watch: _) => ChatHitCard(
            message: message,
            call: call,
            color: foreground,
            isMine: isMine,
          ),
          (hit: _, retal: final call?, watch: _) => ChatRetalCard(message: message, call: call, color: foreground),
          (hit: _, retal: _, watch: true) => ChatWatchCard(message: message, color: foreground),
          _ => null,
        },
    localBannerBuilder: (context, message) => ChatLocalLine(message: message),
    onDismissRetal: (id) => chat.factionOps.dismissRetal(id),
    factionOpsSettingsBuilder: (context) {
      final prefs = chat.prefs;
      return [
        HubSettings(chat.hubSource),
        SwitchListTile(
          title: const Text('Chain in faction chat'),
          subtitle: const Text('Hits and timeout in the header, a note when it gets low, a summary when it ends'),
          value: prefs.factionChain,
          onChanged: prefs.setFactionChain,
        ),
        SwitchListTile(
          title: const Text('Taking watch turns on the Watcher'),
          subtitle: const Text('Leaving watch turns it off again if taking watch turned it on'),
          value: prefs.watchTurnsOnWatcher,
          onChanged: prefs.setWatchTurnsOnWatcher,
        ),
        SwitchListTile(
          title: const Text('War in faction chat'),
          subtitle: const Text('Ranked war score on top and a summary when it ends'),
          value: prefs.factionWar,
          onChanged: prefs.setFactionWar,
        ),
        SwitchListTile(
          title: const Text('Enemy chain in faction chat'),
          subtitle: const Text('Hits and time left of the enemy chain during a ranked war'),
          value: prefs.factionEnemyChain,
          onChanged: prefs.setFactionEnemyChain,
        ),
      ];
    },
    testingSettingsPageBuilder: (context) => const ChatTestingSettingsPage(),
    isMapEnabled: territoryMapOn,
    mapLinkCardBuilder: (context, link, color) {
      if (!territoryMapOn(context)) return null;
      if (readMapLink(link.url) case final view?) return ChatMapCard(link: link, view: view, color: color);
      return null;
    },
    onOpenMapLink: (context, link) async {
      if (!territoryMapOn(context)) return chatToast('The Territory Map is disabled in Settings');
      if (readMapLink(link.url) case final view?) {
        countMapUse(mapChatCardFeature);
        return openMapView(context, view);
      }
      await chat.windows.openLink(link.url);
    },
    pickMapLink: (context) async {
      final link = await showMapLinkPicker(context);
      if (link != null) countMapUse(mapChatInsertFeature);
      return link;
    },
    factionMapBuilder: (context, factionId) {
      if (!territoryMapOn(context)) return null;
      return Semantics(
        key: const ValueKey('map'),
        button: true,
        label: 'Open the map',
        child: GestureDetector(
          onTap: () {
            countMapUse(mapChatFactionMinimapFeature);
            openMapFaction(context, factionId);
          },
          child: MapThumbnail(
            factionId: factionId,
            aspect: 2.5,
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
            radius: BorderRadius.circular(8),
          ),
        ),
      );
    },
    scriptLinkCardBuilder: (context, link, color) =>
        ChatScriptLink.of(link) != null ? ChatScriptCard(link: link, color: color) : null,
    listInstalledScripts: (context) {
      final app = chat.windows.navigatorKey?.currentContext;
      if (app == null) return const [];
      return [
        for (final script in Provider.of<UserScriptsProvider>(app, listen: false).userScriptList)
          if (script.url case final url? when url.startsWith('http')) (name: script.name, url: url),
      ];
    },
    listBrowserTabs: (context) async {
      final app = chat.windows.navigatorKey?.currentContext;
      if (app == null) return const [];
      final web = Provider.of<WebViewProvider>(app, listen: false);
      final open = [
        for (final (i, tab) in web.tabList.indexed)
          if (tab.currentUrl?.startsWith('http') ?? false)
            (
              i == web.currentTab ? 0 : 1,
              (tab.customName.isNotEmpty ? tab.customName : (tab.pageTitle ?? '')).trim(),
              tab.currentUrl!,
            ),
      ]..sort((a, b) => a.$1.compareTo(b.$1));
      final shown = [for (final (_, title, url) in open) (title: title.isEmpty ? url : title, url: url)];
      if (web.tabList.isNotEmpty) return shown;
      // Saved tabs until the browser opens
      final saved = <({String title, String url})>[];
      for (final json in [await Prefs().getWebViewMainTab(), await Prefs().getWebViewSecondaryTabs()]) {
        try {
          for (final tab in tabSaveModelFromJson(json).tabsSave ?? const <TabsSave>[]) {
            final url = tab.url;
            if (url == null || !url.startsWith('http')) continue;
            final title = (tab.customName.isNotEmpty ? tab.customName : tab.pageTitle ?? '').trim();
            saved.add((title: title.isEmpty ? url : title, url: url));
          }
        } catch (_) {}
      }
      return saved;
    },
    getAppPlayerNote: (id) => Get.isRegistered<PlayerNotesController>()
        ? Get.find<PlayerNotesController>().getNoteForPlayer('$id')?.note
        : null,
    onEditAppPlayerNote: (context, id, name) =>
        showPlayerNotesDialog(context: context, playerId: '$id', playerName: name),
    fetchFairFight: (context, id) async {
      final SettingsProvider settings;
      try {
        settings = Provider.of<SettingsProvider>(context, listen: false);
      } on ProviderNotFoundException {
        return null;
      }
      if (settings.ffScouterEnabledStatus != 1) return null;
      if (!Get.isRegistered<FFScouterCacheController>() || !Get.isRegistered<UserController>()) return null;
      final cache = Get.find<FFScouterCacheController>();
      final key = Get.find<UserController>().alternativeFFScouterKey;
      if (!cache.hasFresh(id) && !cache.keyNotRegistered && key.isNotEmpty) {
        await chat.previews.askFairFight(id, () => cache.ensureFresh([id]));
      }
      final ff = cache.get(id);
      if (ff == null) return null;
      return (
        text: '(FFS) ${ff.fairFight == null ? '' : 'FF ${ff.fairFight!.toStringAsFixed(2)} - '}~${ff.displayText}',
        color: ff.ffsColor(UserHelper.totalStats),
      );
    },
    playerFlagsOf: (context, id) {
      bool targeted;
      try {
        targeted = Provider.of<TargetsProvider>(context, listen: false).allTargets.any((t) => t.playerId == id);
      } on ProviderNotFoundException {
        targeted = false;
      }
      final watched =
          Get.isRegistered<StakeoutsController>() &&
          Get.find<StakeoutsController>().stakeouts.any((s) => s.id == '$id');
      return (targeted: targeted, watched: watched);
    },
    fetchOwnedItemQuantity: (context, itemId, itemType, wanted) async {
      final InventoryProvider stock;
      try {
        stock = Provider.of<InventoryProvider>(context, listen: false);
      } on ProviderNotFoundException {
        return null;
      }
      await stock.restored;
      final category = stock.categoryOf(itemType ?? '');
      if (category == null) return null;
      if (!stock.isFresh(category)) {
        await chat.previews.askInventory(category, () => stock.ensureFresh({category}), wanted);
      }
      return stock.quantity(itemId, category);
    },
    getOwnedPoints: (context) => Get.isRegistered<ProfileApiCallsController>()
        ? Get.find<ProfileApiCallsController>().miscModel?.money?.points
        : null,
    onOpenAppIconMenu: (context) =>
        () => Navigator.of(context).push(
          MaterialPageRoute(
            settings: const RouteSettings(name: 'app_icon_menu'),
            builder: (_) => const AppIconMenuPage(),
          ),
        ),
    exportAppIconMenu: () => Get.find<AppIconMenuController>().slots.value,
    onBackupApplied: (slots) {
      final menu = Get.find<AppIconMenuController>();
      return slots == null ? menu.publish() : menu.setSlots(slots);
    },
    onOpenAppAlerts: NativeChat.openAlerts,
    diagramBuilder: (context, scenes, {showCaption = false}) => FeatureDiagram(
      scenes: [for (final s in scenes) FeatureDiagramScene.values.byName(s)],
      showCaption: showCaption,
    ),
    playerActionChipsBuilder: (context, id) => [ChatWatchButton(id: id), ChatPlayerListToggles(id: id)],
    onOpenTargetsAndStakeouts: (context, id, name) => showWebviewDialog<void>(
      context: context,
      builder: (context) => ProfileCheckAddDialog(profileId: id, factionId: null, playerName: name),
    ),
    appFriendsTabLabel: 'Torn PDA',
    watchAppFriends: (context, {listen = true}) {
      final FriendsProvider provider;
      try {
        provider = Provider.of<FriendsProvider>(context, listen: listen);
      } on ProviderNotFoundException {
        return const [];
      }
      if (listen && !provider.initialized) {
        // initFriends adds again on each call
        if (!askedFriends) WidgetsBinding.instance.addPostFrameCallback((_) => provider.initFriends());
        askedFriends = true;
        return const [];
      }
      return [
        for (final f in provider.allFriends)
          if ((f.playerId, f.name) case (final int id, final String name))
            (
              ChatUser(id: id, name: name),
              ChatPresence.parse(f.lastAction?.status),
              (f.lastAction?.timestamp ?? 0) > 0
                  ? DateTime.fromMillisecondsSinceEpoch(f.lastAction!.timestamp! * 1000)
                  : null,
            ),
      ];
    },
  );
}
