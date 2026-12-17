import 'dart:async';
import 'dart:developer';
import 'dart:io';
import 'dart:math' show max;

import 'package:firebase_remote_config/firebase_remote_config.dart';
import 'package:get/get.dart';
import 'package:torn_pda/models/webview/hcpp_decision.dart';
import 'package:torn_pda/providers/api/api_v2_calls.dart';
import 'package:torn_pda/providers/chain_status_controller.dart';
import 'package:torn_pda/providers/ffscouter_cache_controller.dart';
import 'package:torn_pda/providers/ffscouter_hit_calling_controller.dart';
import 'package:torn_pda/providers/ffscouter_notes_controller.dart';
import 'package:torn_pda/providers/map_hosts_controller.dart';
import 'package:torn_pda/providers/settings_provider.dart';
import 'package:torn_pda/providers/userscripts_provider.dart';
import 'package:torn_pda/providers/webview_provider.dart';
import 'package:torn_pda/utils/appwidget/pda_widget_restocks.dart';
import 'package:torn_pda/utils/appwidget/widgets_last_open.dart';
import 'package:torn_pda/utils/http_overrides.dart';
import 'package:torn_pda/utils/js_snippets/remote_snippets.dart';
import 'package:torn_pda/utils/shared_prefs.dart';
import 'package:torn_pda/widgets/chat/native_chat.dart';

const remoteConfigDefaults = <String, dynamic>{
  // Published files, tried in order
  "map_hosts": "map.tornpda.com,map.manuito.com",

  // Foreign Stock and travel
  "foreign_stocks_show_pda": true,
  "foreign_stocks_pda_default": false,
  // Torn ids with both file switches on
  "foreign_stocks_tester_ids": "",
  // Worker file competes per country
  "foreign_stocks_player_data": true,
  // Stock files through the worker, else R2
  "foreign_stocks_pda_server": true,
  // Forecast history from the worker, else Firestore
  "foreign_stocks_new_history": false,
  // Sources left out of the mix
  "foreign_stocks_blocked_sources": "",
  "world_flights_enabled": true,
  "travel_report_enabled": false,
  "travel_basket_shop_enabled": true,
  "basket_ready_icon_enabled": false,
  "yata_upload_enabled": true,
  "prometheus_upload_enabled": true,

  // Home screen widgets
  // False: widgets never cut after 10 days without opening the app
  "widgets_pause_enabled": true,

  // Browser
  "use_browser_cache": "user", // user, on, off
  "webview_dialog_recovery_enabled_ios": false,
  "browser_center_editing_text_field_allowed": true,
  "browser_extend_height_for_keyboard_allowed": true,
  "browser_restore_webview_focus_allowed": true,
  "browser_engine_prewarm_allowed": true,
  "browser_engine_prewarm_unmount_after_load": false,
  "browser_webview_recovery_allowed": true,
  "browser_render_process_gone_allowed": true,
  "browser_recovery_overlay_allowed": true,
  "browser_park_background_tabs_allowed": true,
  "browser_park_background_tabs_default": false,
  "browser_tab_sleep_minutes_default": 720,
  "browser_max_live_tabs_default": 0,
  "browser_blank_detector_mode": 2, // 0 off, 1 measure, 2 fix
  "browser_webview_hardware_layer_mode": "default_on",
  "browser_torn_chat_cache_limit_mb": 0,
  "browser_localstorage_safety_mb": 3,
  "browser_split_browsers_allowed": true,
  "browser_hidden_tab_load_allowed": true,
  "browser_hidden_tab_rebuild_allowed": true,
  "browser_torn_page_refresh_allowed": true,
  "scripts_early_http_allowed": true,
  "hcpp_enabled": true,
  "hcpp_default_on": false, // Only if hcpp_mode is empty or unknown
  "hcpp_mode": "default_off", // forced_off, forced_on, default_on, default_off

  // Chat and chain
  "native_chat_enabled": true,
  "native_chat_reply_enabled": false,
  "native_chat_rooms": "",
  "chat_rooms_enabled": true, // Player rooms: invitations and explorer
  "chat_rooms_featured": "", // Room ids pinned on the explorer
  "native_chat_tab_grace_seconds": 30,
  "chat_test_players": "",
  "chain_web_live_enabled": true,
  "chain_mini_window_enabled": true,

  // Auth and network
  "auth_recovery_enabled": true,
  "network_strict_mode": true, // False lets invalid certificates through
  "pda_connectivity_check": false,
  // API v2 sections asked with legacy=
  "apiV2LegacyRequests": "",

  // Announcements and updates
  "pda_announcement": "",
  "pda_update_details": "", // New version dialog
  "dynamic_appIcon_enabled": false,
  "menu_header_animation_enabled": true,

  // Squawk
  "squawk_off": true,
  "badge_level": 0,
  "squawk_boards": false,

  // Third parties
  "ffscouter_enabled": true,
  "ffscouter_notes_enabled": true,
  "ffscouter_hitcalling_enabled": true,
  "ffscouter_bounties_enabled": true,
  "yata_stats_enabled": true,
  "tornexchange_enabled": true,
  "prefs_backup_enabled": true,
  "quick_items_inventory_check_enabled": true,
  "revive_wolverines": "1 million or 1 Xanax",
  "revive_midnight": "1.8 million or 2 Xanax",
  "revive_nuke": "1.8 million or 2 Xanax",
  "revive_uhc": "1.8 million or 2 Xanax",
  "revive_wtf": "1.8 million or 2 Xanax",
  "revive_combat_ready": "1.5 million or 2 Xanax",
  "revive_asclepius": "\$1M",
};

// Also before the fetch
void applyHcppRemoteConfig(FirebaseRemoteConfig remoteConfig, SettingsProvider settings) {
  settings.setHcppRemoteConfig(
    enabled: remoteConfig.getBool("hcpp_enabled"),
    mode: hcppModeFromRemote(
      remoteConfig.getString("hcpp_mode"),
      legacyDefaultOn: remoteConfig.getBool("hcpp_default_on"),
    ),
  );
}

void applyRemoteConfig(
  FirebaseRemoteConfig remoteConfig, {
  required SettingsProvider settings,
  required WebViewProvider webView,
  required UserScriptsProvider userScripts,
  required void Function(bool enabled) authRecovery,
}) {
  // Published files, tried in order
  final String mapHosts = remoteConfig.getString("map_hosts");
  if (Get.isRegistered<MapHostsController>()) {
    Get.find<MapHostsController>().setList(mapHosts);
  }
  if (Platform.isAndroid || Platform.isIOS) {
    unawaited(shareMapHosts(mapHosts));
  }

  // Foreign Stock and travel
  settings.foreignStocksTesterIdsRemoteConfig = remoteConfig.getString("foreign_stocks_tester_ids");
  settings.foreignStocksShowPdaRemoteConfig = remoteConfig.getBool("foreign_stocks_show_pda");
  settings.foreignStocksPdaDefaultRemoteConfig = remoteConfig.getBool("foreign_stocks_pda_default");
  settings.foreignStocksPlayerDataRemoteConfig = remoteConfig.getBool("foreign_stocks_player_data");
  settings.foreignStocksPdaServerRemoteConfig = remoteConfig.getBool("foreign_stocks_pda_server");
  settings.foreignStocksNewHistoryRemoteConfig = remoteConfig.getBool("foreign_stocks_new_history");
  final String blockedSources = remoteConfig.getString("foreign_stocks_blocked_sources");
  settings.foreignStocksBlockedSourcesRemoteConfig = blockedSources;
  if (Platform.isAndroid || Platform.isIOS) {
    unawaited(shareRestockHistorySwitch(settings.foreignStocksHistoryFromFile));
    unawaited(shareBlockedSources(blockedSources));
  }
  settings.worldFlightsEnabledRemoteConfig = remoteConfig.getBool("world_flights_enabled");
  settings.travelReportEnabledRemoteConfig = remoteConfig.getBool("travel_report_enabled");
  settings.travelBasketShopEnabledRemoteConfig = remoteConfig.getBool("travel_basket_shop_enabled");
  settings.basketReadyIconEnabledRemoteConfig = remoteConfig.getBool("basket_ready_icon_enabled");
  settings.yataUploadEnabledRemoteConfig = remoteConfig.getBool("yata_upload_enabled");
  settings.prometheusUploadEnabledRemoteConfig = remoteConfig.getBool("prometheus_upload_enabled");

  // Home screen widgets
  if (Platform.isAndroid || Platform.isIOS) {
    unawaited(applyWidgetsPauseSwitch(remoteConfig.getBool("widgets_pause_enabled")));
  }

  // Browser
  settings.webviewCacheEnabledRemoteConfig = remoteConfig.getString("use_browser_cache");
  webView.webviewDialogRecoveryEnabledIOS = remoteConfig.getBool("webview_dialog_recovery_enabled_ios");
  settings.browserCenterEditingTextFieldRemoteConfigAllowed = remoteConfig.getBool(
    "browser_center_editing_text_field_allowed",
  );
  settings.browserExtendHeightForKeyboardRemoteConfigAllowed = remoteConfig.getBool(
    "browser_extend_height_for_keyboard_allowed",
  );
  settings.browserRestoreWebViewFocusRemoteConfigAllowed = remoteConfig.getBool(
    "browser_restore_webview_focus_allowed",
  );
  settings.browserEnginePrewarmRemoteConfigAllowed = remoteConfig.getBool("browser_engine_prewarm_allowed");
  settings.browserEnginePrewarmUnmountAfterLoadRemoteConfigAllowed = remoteConfig.getBool(
    "browser_engine_prewarm_unmount_after_load",
  );
  settings.browserWebViewRecoveryRemoteConfigAllowed = remoteConfig.getBool("browser_webview_recovery_allowed");
  settings.browserRenderProcessGoneRemoteConfigAllowed = remoteConfig.getBool("browser_render_process_gone_allowed");
  settings.browserRecoveryOverlayRemoteConfigAllowed = remoteConfig.getBool("browser_recovery_overlay_allowed");
  webView.parkBackgroundTabsRemoteConfigAllowed = remoteConfig.getBool("browser_park_background_tabs_allowed");
  // Memory defaults, saved for next launch
  webView.parkBackgroundTabsDefaultRC = remoteConfig.getBool("browser_park_background_tabs_default");
  final int tabSleepMinutes = remoteConfig.getInt("browser_tab_sleep_minutes_default");
  if (tabSleepMinutes > 0) {
    webView.tabSleepMinutesDefaultRC = tabSleepMinutes;
  }
  final int maxLiveTabs = remoteConfig.getInt("browser_max_live_tabs_default");
  webView.maxLiveTabsDefaultRC = maxLiveTabs > 0 ? max(maxLiveTabs, 4) : 0;
  final int blankDetectorMode = remoteConfig.getInt("browser_blank_detector_mode");
  webView.blankDetectorModeRC = blankDetectorMode >= 0 && blankDetectorMode <= 2 ? blankDetectorMode : 2;
  webView.webViewHardwareLayerModeRC = remoteConfig.getString("browser_webview_hardware_layer_mode");
  webView.tornChatCacheLimitRC = remoteConfig.getInt("browser_torn_chat_cache_limit_mb");
  webView.localStorageSafetyMbRC = remoteConfig.getInt("browser_localstorage_safety_mb");
  webView.splitBrowsersAllowedRC = remoteConfig.getBool("browser_split_browsers_allowed");
  webView.hiddenTabLoadAllowedRC = remoteConfig.getBool("browser_hidden_tab_load_allowed");
  webView.hiddenTabRebuildAllowedRC = remoteConfig.getBool("browser_hidden_tab_rebuild_allowed");
  webView.tornPageRefreshRC = remoteConfig.getBool("browser_torn_page_refresh_allowed");
  userScripts.earlyHttpAllowedRC = remoteConfig.getBool("scripts_early_http_allowed");
  applyHcppRemoteConfig(remoteConfig, settings);

  // Chat and chain
  // Chat sessions also need native_jwt_weblogin
  pdaChat().session.setRemoteEnabled(remoteConfig.getBool("native_chat_enabled"));
  NativeChat.setReplyEnabled(remoteConfig.getBool("native_chat_reply_enabled"));
  pdaChat().prefs.setRemoteRooms(remoteConfig.getString("native_chat_rooms"));
  pdaChat().prefs.setPlayerRoomsOn(remoteConfig.getBool("chat_rooms_enabled"));
  pdaChat().prefs.setFeaturedRooms(remoteConfig.getString("chat_rooms_featured"));
  pdaChat().tornTab.setGrace(remoteConfig.getInt("native_chat_tab_grace_seconds"));
  pdaChat().prefs.setTesters(remoteConfig.getString("chat_test_players"));

  // Auth and network
  final bool authRecoveryEnabled = remoteConfig.getBool("auth_recovery_enabled");
  authRecovery(authRecoveryEnabled);
  Prefs().setAuthRecoveryEnabledRC(authRecoveryEnabled);
  final httpOverrides = HttpOverrides.current;
  if (httpOverrides is MyHttpOverrides) {
    httpOverrides.strictMode = remoteConfig.getBool("network_strict_mode");
  }
  // Applies on the next launch
  Prefs().setPdaConnectivityCheck(remoteConfig.getBool("pda_connectivity_check"));
  apiV2LegacyRequests = remoteConfig.getString("apiV2LegacyRequests");

  // Announcements and updates
  settings.pdaUpdateDetailsRC = remoteConfig.getString("pda_update_details");
  settings.dynamicAppIconEnabledRemoteConfig = remoteConfig.getBool("dynamic_appIcon_enabled");
  settings.menuHeaderAnimationRemoteConfig = remoteConfig.getBool("menu_header_animation_enabled");

  // Third parties
  settings.ffScouterEnabledStatusRemoteConfig = remoteConfig.getBool("ffscouter_enabled");
  settings.ffScouterBountiesEnabledRemoteConfig = remoteConfig.getBool("ffscouter_bounties_enabled");
  settings.yataStatsEnabledStatusRemoteConfig = remoteConfig.getBool("yata_stats_enabled");
  settings.tornExchangeEnabledStatusRemoteConfig = remoteConfig.getBool("tornexchange_enabled");
  settings.backupPrefsEnabledStatusRemoteConfig = remoteConfig.getBool("prefs_backup_enabled");
  settings.quickItemsInventoryCheckEnabled = remoteConfig.getBool("quick_items_inventory_check_enabled");
  settings.reviveWolverinesPrice = remoteConfig.getString("revive_wolverines");
  settings.reviveMidnightPrice = remoteConfig.getString("revive_midnight");
  settings.reviveNukePrice = remoteConfig.getString("revive_nuke");
  settings.reviveUhcPrice = remoteConfig.getString("revive_uhc");
  settings.reviveWtfPrice = remoteConfig.getString("revive_wtf");
  settings.reviveCombatReadyPrice = remoteConfig.getString("revive_combat_ready");
  settings.reviveAsclepiusPrice = remoteConfig.getString("revive_asclepius");

  // JS snippets: snippet_<id>_js + snippet_<id>_version
  for (final id in RemoteSnippets.ids) {
    RemoteSnippets.setOverride(
      id,
      remoteConfig.getString('snippet_${id}_version'),
      remoteConfig.getString('snippet_${id}_js'),
    );
  }

  // Controllers last, they may not be registered
  try {
    final bool chainWebLive = remoteConfig.getBool("chain_web_live_enabled");
    Get.find<ChainStatusController>()
      ..webLiveAllowed = chainWebLive
      ..setMiniRemote(mini: remoteConfig.getBool("chain_mini_window_enabled"), web: chainWebLive);
    Get.find<FFScouterCacheController>().remoteConfigEnabled = settings.ffScouterEnabledStatusRemoteConfig;
    Get.find<FFScouterNotesController>().remoteConfigEnabled = remoteConfig.getBool("ffscouter_notes_enabled");
    Get.find<FFScouterHitCallingController>().remoteConfigEnabled = remoteConfig.getBool(
      "ffscouter_hitcalling_enabled",
    );
  } catch (e) {
    log('Remote Config: controllers not ready: $e');
  }
}
