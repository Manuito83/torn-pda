// Dart imports:
import 'dart:async';
import 'dart:io';
import 'dart:math';

// Flutter imports:
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:provider/provider.dart';
import 'package:toastification/toastification.dart';
import 'package:torn_pda/main.dart';
import 'package:torn_pda/providers/settings_provider.dart';
import 'package:torn_pda/providers/theme_provider.dart';
import 'package:torn_pda/providers/user_controller.dart';
import 'package:torn_pda/providers/webview_provider.dart';
import 'package:torn_pda/widgets/diagrams/feature_diagrams.dart';
import 'package:torn_pda/widgets/webviews/webview_stackview.dart';

class ChangeLogItem {
  String version = "";
  String date = "";
  List<dynamic> features = [];
  List<String> hotfixes = [];
}

class ComplexFeature {
  final String text;
  final String? explanation;
  final int? secondsToShow;
  final bool closeButton;

  ComplexFeature(this.text, {this.explanation, this.secondsToShow, this.closeButton = false});
}

// Modern changelog model (v3.14.0+)

class _MImage {
  final String light;
  final String? dark;

  const _MImage(this.light, {this.dark});
}

class _MItem {
  final String text;
  final String? detail;
  final bool androidOnly;
  final bool iosOnly;
  final String? docUrl;
  // Public suggestion in feedback.tornpda.com
  final int? feedbackNumber;
  final List<FeatureDiagramScene> diagrams;
  final List<_MImage> images;
  final bool pinned;

  const _MItem(
    this.text, {
    this.detail,
    this.androidOnly = false,
    this.iosOnly = false,
    this.docUrl,
    this.feedbackNumber,
    this.diagrams = const [],
    this.images = const [],
    this.pinned = false,
  });

  bool get visibleOnThisPlatform => (!androidOnly || Platform.isAndroid) && (!iosOnly || Platform.isIOS);

  // Credits are tagged inline as "[Name]", same as the legacy changelog
  String get author => _creditTag.firstMatch(text)?.group(1)?.trim() ?? _defaultAuthor;
  String get description => text.replaceAll(_creditTag, '').trim();
}

class _MSection {
  final IconData icon;
  final String title;
  final Color color;
  final List<_MItem> items;

  const _MSection({required this.icon, required this.title, required this.color, required this.items});
}

class _MHotfix {
  final String version;
  final String date;
  final int build;
  final List<_MSection> sections;

  const _MHotfix({required this.version, required this.date, required this.build, required this.sections});

  _MVersion get asVersion => _MVersion(version: version, date: date, sections: sections);
}

class _MVersion {
  final String version;
  final String date;
  final int? build;
  final List<_MSection> sections;
  final List<String> notices;
  final List<_MHotfix> hotfixes;

  const _MVersion({
    required this.version,
    required this.date,
    required this.sections,
    this.build,
    this.notices = const [],
    this.hotfixes = const [],
  });

  bool onlyHotfixesFor(int? previousBuild) =>
      previousBuild != null && build != null && previousBuild >= build! && hotfixes.any((h) => h.build > previousBuild);

  // Hotfixes hidden if base was skipped
  List<_MVersion> cardsFor(int? previousBuild) {
    if (onlyHotfixesFor(previousBuild)) {
      return [for (final h in hotfixes) if (h.build > previousBuild!) h.asVersion];
    }
    final skippedBase = previousBuild != null && build != null && previousBuild < build!;
    if (skippedBase && hotfixes.isNotEmpty) {
      // Base notes under the installed version
      final latest = hotfixes.reduce((a, b) => a.build >= b.build ? a : b);
      return [
        _MVersion(version: latest.version, date: latest.date, sections: sections, build: build, notices: notices),
      ];
    }
    return [if (!skippedBase) for (final h in hotfixes) h.asVersion, this];
  }

  // Contributors ordered by items (only those visible on this platform)
  List<String> get contributors {
    final counts = <String, int>{};
    for (final section in sections) {
      for (final item in section.items) {
        if (!item.visibleOnThisPlatform) continue;
        counts.update(item.author, (n) => n + 1, ifAbsent: () => 1);
      }
    }
    return counts.keys.toList()..sort((a, b) {
      final byCount = counts[b]!.compareTo(counts[a]!);
      return byCount != 0 ? byCount : a.toLowerCase().compareTo(b.toLowerCase());
    });
  }
}

List<_MVersion> _modernChangelog() => [
  const _MVersion(
    version: 'v4.2.0',
    date: '15 January 2027',
    sections: [
      _MSection(
        icon: Icons.auto_awesome,
        title: 'New',
        color: Color(0xFF1565C0),
        items: [
          _MItem('Targets: find new targets with filters and FF estimates'),
          _MItem('Players: add targets, friends and stakeouts by name'),
          _MItem('Items: price history chart'),
          _MItem('Profile: faction ticker with urgent headlines'),
          _MItem('Alerts: urgent faction headlines'),
          _MItem('Chat: /forum command to search the forum'),
          _MItem("Chat: see a player's forum posts"),
          _MItem('Chat: faction headlines in the faction room'),
        ],
      ),
      _MSection(
        icon: Icons.trending_up,
        title: 'Improved',
        color: Color(0xFFE65100),
        items: [
          _MItem('Chat: 30-day price trend in item and price checks'),
          _MItem('Browser: safer file sharing from scripts [hexly]'),
        ],
      ),
      _MSection(
        icon: Icons.handyman,
        title: 'Fixed',
        color: Color(0xFF2E7D32),
        items: [
          _MItem('Browser: fixed a crash when changing some settings', iosOnly: true),
          _MItem('Alerts: fixed forum alerts not opening the thread'),
          _MItem('Profile: fixed overlapping labels in the stats chart'),
          _MItem('Chat: fixed some players being unable to reply to your private messages'),
        ],
      ),
    ],
  ),
  const _MVersion(
    version: 'v4.1.0',
    date: '18 December 2026',
    build: 734,
    hotfixes: [
      _MHotfix(
        version: 'v4.1.2',
        date: '20 December 2026',
        build: 737,
        sections: [
          _MSection(
            icon: Icons.trending_up,
            title: 'Improved',
            color: Color(0xFFE65100),
            items: [
              _MItem('Menu: option to keep the animated header still'),
              _MItem('Settings: clearer modern webview rendering status', androidOnly: true),
            ],
          ),
          _MSection(
            icon: Icons.handyman,
            title: 'Fixed',
            color: Color(0xFF2E7D32),
            items: [
              _MItem('Map: fixed crash when opening it on some Android phones', androidOnly: true),
              _MItem('Browser: fixed gaps in tab names in text mode'),
              _MItem('Feedback: fixed hidden Send button in light theme'),
            ],
          ),
        ],
      ),
      _MHotfix(
        version: 'v4.1.1',
        date: '19 December 2026',
        build: 736,
        sections: [
          _MSection(
            icon: Icons.handyman,
            title: 'Fixed',
            color: Color(0xFF2E7D32),
            items: [
              _MItem('Browser: fixed automatic login failing', androidOnly: true),
              _MItem('Map and foreign stocks: fixed panels that were hard to close'),
            ],
          ),
        ],
      ),
    ],
    sections: [
      _MSection(
        icon: Icons.auto_awesome,
        title: 'New',
        color: Color(0xFF1565C0),
        items: [
          _MItem(
            'Map: new Territory Map of Torn City',
            pinned: true,
            detail:
                'See who holds each territory and follow the wars as they happen. Switch to 3D, play back the '
                'territory history, or share the map as a picture or a video.\n\n'
                'Open it from City to see the City Finder items over the real streets. In the flights globe you '
                'can follow the faction members who choose to share their flights.\n\n'
                'In chat, map links show a preview, and the Territory map quick action shares any territory.',
            diagrams: [
              FeatureDiagramScene.mapTerritories,
              FeatureDiagramScene.map3d,
              FeatureDiagramScene.mapFlights,
              FeatureDiagramScene.mapHistory,
            ],
          ),
          _MItem(
            'Widgets: added cooldowns, statuses, travel, chain, events, messages, logs, stocks and foreign restocks',
            pinned: true,
            detail: 'Add them to your home screen. Tap a row in a list widget to open it in the app.',
            diagrams: [
              FeatureDiagramScene.widgetMain,
              FeatureDiagramScene.widgetLists,
              FeatureDiagramScene.widgetStocks,
            ],
          ),
          _MItem(
            'Foreign stocks: added shopping basket, highlighted in foreign shops',
            pinned: true,
            detail:
                'Add items to a basket in Foreign Stock to see the trip profit and capacity. The items are '
                'highlighted in the shop when you land.',
            diagrams: [FeatureDiagramScene.foreignBasket],
          ),
          _MItem('Chat: added chat rooms'),
          _MItem('Foreign stocks: added Torn PDA as provider, with mixed sources'),
          _MItem('Menu: added animated header'),
          _MItem('Browser: added option to hide the hospital timer in attacks'),
          _MItem("Chat: seller's bazaar status on offers"),
          _MItem('Chat: online status in chat list'),
          _MItem('Chat: faction online count'),
          _MItem('Chat: bubble goes back to the edge after use'),
          _MItem('Chat: format text from the selection menu'),
          _MItem('Chat: copy notes without title'),
          _MItem('Login: added option to stop the session expired window'),
          _MItem('Feedback: suggest ideas and report bugs'),
          _MItem('Alerts: events filter for received items', feedbackNumber: 139),
          _MItem('Scripts: list and cancel notifications by tag [bombel]'),
          _MItem('Scripts: show a Live Update with a countdown [bombel]', androidOnly: true),
        ],
      ),
      _MSection(
        icon: Icons.handyman,
        title: 'Fixed',
        color: Color(0xFF2E7D32),
        items: [
          _MItem('App: fixed preferences not persisting correctly for some users'),
          _MItem('Chat: fixed swapped names in lost attack summaries'),
          _MItem('Chat: fixed DM alerts arriving with DM notifications off'),
          _MItem('Login: fixed captcha reopening in a loop'),
          _MItem('Login: fixed session expired window while still logged in to Torn'),
          _MItem('Chat: fixed errors with broken links'),
          _MItem('Chat: fixed market price check errors'),
          _MItem('Scripts: fixed freeze with very large scripts'),
          _MItem('Widget: fixed reported home screen widget issues'),
          _MItem('Browser: fixed full lock letting some sections through'),
          _MItem('Browser: fixed broken advert images in Messaging Inc', androidOnly: true),
          _MItem('Foreign stocks: fixed restock alerts that could not be turned off'),
          _MItem('Foreign stocks: fixed list not loading with some Torn items'),
          _MItem('Foreign stocks: faster loading when sources can\'t be reached'),
          _MItem('Browser: fixed new windows opening the wrong page', androidOnly: true),
          _MItem('Scripts: turned off smart quotes and dashes in the editor [hexly]', iosOnly: true),
          _MItem('War: fixed slowdowns when updating all members [bombel]'),
          _MItem('App: fixed slow scrolling after using the browser [bombel]', androidOnly: true),
        ],
      ),
    ],
  ),

  const _MVersion(
    version: 'v4.0.1',
    date: '20 November 2026',
    sections: [
      _MSection(
        icon: Icons.auto_awesome,
        title: 'New',
        color: Color(0xFF1565C0),
        items: [
          _MItem("Chat: added Torn's notepad, with folders, pins, search, sorting, tasks and images"),
          _MItem('Chat: add a chat message to a note'),
          _MItem('Chat: read forum threads without leaving the chat'),
          _MItem('Chat: added slash (/) commands to open quick actions and the notepad'),
          _MItem('Chat: Giphy and Tenor links now show as GIFs'),
          _MItem('Chat: play YouTube videos inside the chat'),
          _MItem('Chat: faction links open a faction card'),
          _MItem('Chat: place a bounty from the player card'),
          _MItem('Chat: tap the bubble again to close the chat window'),
          _MItem('Chat: change a refused image upload key right from the error'),
          _MItem('Browser: option to fold faction descriptions with large or animated images'),
        ],
      ),
      _MSection(
        icon: Icons.handyman,
        title: 'Fixed',
        color: Color(0xFF2E7D32),
        items: [
          _MItem('Chat: bank requests and paid confirmations accept "all" or "max"'),
          _MItem('Chat: you can now tap the messages to close the keyboard'),
          _MItem('Chat: fixed an error with split screens and keyboard'),
          _MItem('Chat: fixed missing icons in the browser when using chat'),
          _MItem('City shops: fixed count for purchases made close together'),
          _MItem('Profile: fixed missing Misc section'),
          _MItem('Items: fixed display case'),
          _MItem('Chat: fixed player cards and bazaar prices'),
          _MItem("Fixed iOS version detection which turned on unsupported features", iosOnly: true),
        ],
      ),
    ],
  ),

  const _MVersion(
    version: 'v4.0.0',
    date: '14 November 2026',
    sections: [
      _MSection(
        icon: Icons.auto_awesome,
        title: 'New',
        color: Color(0xFF1565C0),
        items: [
          _MItem(
            "Chat: Torn's chat is now built into Torn PDA",
            pinned: true,
            detail:
                'Chat without leaving the game. The chat floats over the browser in a window you can move, resize or '
                'shrink to a bubble, and any conversation can pop out on its own.\n\n'
                'Names open a player card with their status and quick actions, links open in a preview, and sell and '
                'buy offers in Trade and Global show the market value. Each chat has its own alerts, and rooms can '
                'alert you only when you are mentioned. With the app closed, only private messages notify you: '
                'faction, company and other rooms alert while Torn PDA is open or just left.\n\n'
                'Everything else is in Tips > Chat.',
            diagrams: [
              FeatureDiagramScene.chatBubble,
              FeatureDiagramScene.chatDrawer,
              FeatureDiagramScene.chatMenuBar,
              FeatureDiagramScene.chatWindow,
              FeatureDiagramScene.chatLinkPreview,
              FeatureDiagramScene.chatPlayerCard,
            ],
          ),
          _MItem(
            'Browser: added support for two groups of tabs side by side',
            detail:
                'On wide screens with split screen enabled in Settings, press and hold a tab and drag it onto the app '
                'or the other panel to move it there, or double-tap it and use the "open in split panel" icon. '
                'Dragging the main tab opens a copy of it. Locked tabs stay in their group while tab lock warnings '
                'are enabled.\n\nPress and hold the divider, then drag it, to resize the panels. You can also choose '
                'where links tapped in the app open, in Settings next to Split screen. Dev Tools open in the other panel, '
                'next to the page.\n\nMore details in the Tips section.',
            diagrams: [
              FeatureDiagramScene.dragToApp,
              FeatureDiagramScene.dragToOtherPanel,
              FeatureDiagramScene.copyMainTab,
              FeatureDiagramScene.linkCurrentTab,
            ],
            pinned: true,
          ),
          _MItem(
            'Home screen widget for iOS',
            iosOnly: true,
            pinned: true,
            detail:
                'Add Torn PDA to your home screen in small, medium or large size, or to the lock screen. It shows your '
                'status, bars, cooldowns, chain, messages, events, money and shortcuts, and tapping any of them opens '
                'the right page.\n\n'
                'Note: bars and timers keep moving on their own between updates. iOS decides how often widgets refresh, '
                'usually every 15 to 30 minutes, but leaving Torn PDA or tapping the refresh icon updates it right '
                'away. Press and hold the widget and choose Edit Widget to show or hide shortcuts and money.\n\n'
                'Your shortcuts can also be added to Control Center (iOS 18 or later). Requires iOS 17 or later.',
            images: [
              _MImage(
                'images/changelog/widget_ios/large_light.png',
                dark: 'images/changelog/widget_ios/large_dark.png',
              ),
              _MImage(
                'images/changelog/widget_ios/medium_light.png',
                dark: 'images/changelog/widget_ios/medium_dark.png',
              ),
              _MImage(
                'images/changelog/widget_ios/small_light.png',
                dark: 'images/changelog/widget_ios/small_dark.png',
              ),
              _MImage('images/changelog/widget_ios/lockscreen.png'),
            ],
          ),
          _MItem(
            'Floating window: keep watching the chain or up to 4 players over other apps',
            androidOnly: true,
            pinned: true,
            detail:
                'The app shrinks into a small window that stays on top of other apps. Tap the window icon in the chain '
                'widget to watch the chain (counter, chain watcher colors, blinking border and, in panic mode, a '
                'Panic attack button), '
                'choose "Watch players" in the options of Targets, War or Retaliation (or the window icon in Attacks '
                'and FFScouter) and tap up to 4 player cards (hospital or jail countdown, green when their status '
                'changes), or in Stakeouts to watch all of them at once.\n\n'
                'While a floating window is open, '
                'stakeout alerts appear as a banner and as a phone notification. Settings let you turn it on or off '
                'for each place, and optionally open the chain window when you leave the app. Closing it with the '
                'system X is like leaving the app: the chain watcher stops alerting.\n\nMore details in the Tips '
                'section.',
            diagrams: [FeatureDiagramScene.pipChain, FeatureDiagramScene.pipPlayer],
          ),
          _MItem(
            'Quick items: support for items loaned by your faction',
            detail:
                'Loaned medical items, drugs, energy drinks, alcohol, candy and boosters can be added to quick items '
                'as their own entry, marked with the faction shield. Using one spends the loaned item instead of your own.',
          ),
          _MItem(
            'Browser: option to allow remote debugging',
            detail:
                'Found in Advanced browser settings, under Maintenance. Lets you inspect the browser '
                'from a computer: chrome://inspect on Android, Safari Web Inspector on iOS. '
                'While enabled, Google sign-in inside the browser may not work. Restart the app to apply.',
          ),
          _MItem(
            'Scripts: create your own modes besides war mode',
            detail:
                'Create modes such as "Casino" or "Trader" from the options menu of the scripts section. While a mode '
                'is on, the switches in the list choose which scripts run in it, and scripts marked as always active '
                'run in every mode. The war mode shortcuts now let you pick the mode.',
          ),
          _MItem(
            'Browser: tab counter on the new tab button',
            detail:
                'From 10 open tabs, the + button shows how many there are. Tabs can also show their own number '
                '(Advanced browser settings, Tabs).',
          ),
          _MItem(
            'Browser: close all tabs at once',
            detail:
                'New button in Advanced browser settings, Maintenance. It keeps the main tab, the cache and your '
                'Torn session.',
          ),
          _MItem(
            'Browser: limit how many tabs stay loaded',
            detail:
                'Maximum loaded tabs, in Advanced browser settings, Memory. Tabs above the limit go to sleep and '
                'load again when you tap them, which avoids blank pages with many tabs open.',
          ),
          _MItem(
            'Notifications: discreet notifications on a schedule',
            detail:
                'In Settings, under Discreet local notifications, turn on Schedule and pick the hours. '
                'Notifications created by Torn PDA and its server alerts are discreet between those hours. '
                'Torn private messages on iOS are not covered.',
          ),
          _MItem(
            'Chaining: live chain from the Torn page you are viewing',
            detail:
                'While a Torn page is on screen in the browser, the chain widget and the chain in the faction chat '
                'update with every hit. The chain icon turns live while it lasts, and the API takes over when you '
                'leave the page.',
          ),
          _MItem(
            'App icon menu: pick its shortcuts, chats included',
            detail:
                'In Settings, Shortcuts, App icon menu. Each of the four slots can be a Torn page or one of your '
                'chats, shown when you long press the Torn PDA icon.',
          ),
          _MItem("Chaining / Chat: browse your faction's past chain reports"),
          _MItem('Travel: warning when your OC is ready before a round trip is back, with the destinations that fit'),
        ],
      ),
      _MSection(
        icon: Icons.trending_up,
        title: 'Improved',
        color: Color(0xFFE65100),
        items: [
          _MItem(
            'Browser: blank pages are now redrawn automatically',
            androidOnly: true,
            detail:
                'With many tabs open, the page you were looking at could stop drawing. Torn PDA now detects it, puts '
                'the other tabs to sleep and redraws it.',
          ),
          _MItem(
            'Browser: zoom is now adjusted live with a slider, from the Zoom button in the URL options',
            androidOnly: true,
          ),
          _MItem('Browser: soft cache reset in the URL options, avoids logging you out or clearing scripts storage'),
          _MItem('Chat: hit calls can count down until the target is out'),
          _MItem('Chat: bazaars of other players only show open or closed, following Torn API changes'),
          _MItem('Items / Chat: market prices show how old they are, Torn now updates them hourly'),
          _MItem('Chaining: swipe a target, war or retaliation card to open the profile'),
          _MItem('Local backups: private backups now need a key of at least 8 characters'),
          _MItem('Local backups: stronger encryption, backups made with 4.0.0 cannot be opened by older versions'),
          _MItem('Local backups: shareable backups and backups from another player import userscripts disabled'),
          _MItem('Stock market alerts: option to hide stocks where you already own a benefit block [Juoku]'),
          _MItem('Browser: improved page load speed [xentac]'),
          _MItem(
            'Scripts: faster and more reliable injection and PDA_http requests [xentac]',
            detail:
                'Scripts start sooner after a page loads, and PDA_http requests can go out before the page has '
                'finished loading, as in Tampermonkey.\n\n'
                'For script developers: a script that runs at document-start and changes the page with the '
                'response should wait for the elements it needs. The developer guide is linked below.',
            docUrl: 'https://github.com/Manuito83/torn-pda/blob/master/docs/webview/http-handlers.md',
          ),
        ],
      ),
      _MSection(
        icon: Icons.handyman,
        title: 'Fixed',
        color: Color(0xFF2E7D32),
        items: [
          _MItem('Fixed alerts not loading or saving after the app recovers its session'),
          _MItem('Fixed automatic alerts stopping after a few days until a Soft Reset'),
          _MItem('Browser: rotating or resizing the screen no longer reloads your tabs'),
          _MItem('Browser: fixed a tab being duplicated when split screen turns off'),
          _MItem('Browser: find in page arrows are visible in chaining mode'),
          _MItem('Calendar: fixed event dates'),
          _MItem('Faction assistance: a request that cannot reach the server now shows an error'),
          _MItem('API key: re-entering it restores your alerts'),
          _MItem('Network fixes [bombel]'),
          _MItem('Faction assistance: explains why a request failed, including when your key hits the Torn rate limit'),
          _MItem('Scripts: @match now follows Tampermonkey rules (http*, any port, pages with #) [xentac]'),
          _MItem('Scripts: a script no longer runs on the previous page after going back [xentac]'),
          _MItem('Quick items: item icons no longer go missing after closing the picker [xentac]'),
          _MItem('Fixed quick items page detection'),
          _MItem('Profile: the race start notification icon now shows when it is set'),
          _MItem('Profile: manual hospital and jail notifications now follow changes in your release time'),
          _MItem('Travel: flight times now include travel time reduction perks'),
          _MItem('Fixed unread messages count in the home screen widget', androidOnly: true),
          _MItem('Fixed crashes when a web page shows an alert while another dialog is open', iosOnly: true),
          _MItem('Fixed crashes when a page asks for the camera or microphone', iosOnly: true),
          _MItem('Fixed occasional crashes when Live Activities update', iosOnly: true),
        ],
      ),
    ],
  ),

  // TODO: confirm the release date
  const _MVersion(
    version: 'v3.17.0',
    date: '01 October 2026',
    sections: [
      _MSection(
        icon: Icons.auto_awesome,
        title: 'New',
        color: Color(0xFF1565C0),
        items: [
          _MItem(
            'Alerts: get notified when city shop items restock',
            detail:
                'Choose the items you want to follow in Alerts, under City Shops. Items whose restock can be '
                'predicted warn you a few minutes in advance; the rest notify you as soon as the restock is seen. '
                'You can also ask to be notified only once the item is confirmed in stock.',
          ),
          _MItem(
            'Foreign stocks: restock alerts can now wait until you have landed',
            detail:
                'The option that limits restock alerts to your current country has a new setting under it. Turn '
                'off "alert while still flying" and you will only hear about a restock once you have landed and '
                'can actually buy, instead of while you are in the air.',
          ),
          _MItem(
            'Foreign stocks: get alerted when an item sells out',
            detail:
                'A new option in the foreign stocks alerts sends you a notification when one of the items you '
                'are subscribed to runs out, which helps to know when the next restock is due.',
          ),
          _MItem(
            'Travel: the landing notification can list what is in stock at your destination',
            detail:
                'Enable it under the travel alert options. The notification will tell you which of the items you '
                'have restock alerts for are in stock in the country you are landing in.',
          ),
          _MItem(
            'Scripts: added war mode',
            detail:
                'Keep only the scripts you need during a war or a chain. Enter it from the options menu of the '
                'scripts section, from the browser three-dotted icon or from a FAB button, then use the switches in the '
                'list to choose what runs in war mode. Your normal setup is kept untouched, so leaving it changes '
                'nothing else.',
          ),
          _MItem(
            'Alerts: set a target for your work stats',
            detail:
                'A new alert lets you choose a value for your manual labor, intelligence and endurance, and '
                'notifies you as soon as you reach it.',
          ),
          _MItem(
            'Items and foreign stocks: inventory quantities are back',
            detail:
                'Torn removed inventory from API v1 in 2023 and it is now available again in API v2, one call per '
                'item category. To keep API usage under your control, inventory is only loaded when you tap the new '
                'box icon in Items or Foreign stocks (or pick an inventory filter or sort). Items then shows how many '
                'of each item you own (display case included) and their total value. If you would rather have it '
                'loaded on entering those sections, enable "Load inventory automatically" in Settings, under API '
                'call rate. Torn caches inventory for an hour, so recent purchases can take up to an hour to show.',
          ),
          _MItem(
            'FFScouter: shared notes',
            detail:
                'The notes dialog of any player now has an FFScouter tab with the notes stored in FFScouter: your '
                'personal ones, the ones written by your faction and those from the FFScouter team. You can write '
                'new personal or faction notes there, and copy notes between FFScouter and your Torn PDA note.\n\n'
                'War, target and profile cards show how many FFScouter notes a player has: tap the counter to open '
                'them, or the notebook icon for your Torn PDA note. Notes are stored by FFScouter, so they follow you '
                'to any device and to the FFScouter scripts. In Settings, under FFScouter, you can choose which note '
                'the cards show when there are both, or turn them off.',
          ),
          _MItem(
            'FFScouter: hit calling in the war section',
            detail:
                'If you have FFScouter premium, tap the hand icon of a war card to call that target for your faction. '
                'Everyone in your faction using Torn PDA or the FFScouter scripts sees who called what, and calls '
                'expire on their own after a while. It can be disabled in the FFScouter premium features.',
          ),
          _MItem(
            'FFScouter: new Bounty Board tab',
            detail:
                'The FFScouter section in Chaining has a Bounty Board tab next to the Target '
                'Finder. It lists the players with bounties placed through FFScouter and what each hit pays: attack '
                'one from there, hospitalize them and claim the hit, and FFScouter checks your attack log and pays '
                'you. You can also place your own bounties, paid with Xanax, and follow them from the same tab.\n\n'
                'The first time you open it you are asked to accept the Bounty Board rules and data policy, and the '
                'tab can be hidden from Settings if you are not interested.',
          ),
        ],
      ),
      _MSection(
        icon: Icons.trending_up,
        title: 'Improved',
        color: Color(0xFFE65100),
        items: [
          _MItem(
            'FFScouter: stats dialog shows every estimate with its date, spies when available and a history chart',
          ),
          _MItem('FFScouter: travel timers for all the players in a list are now loaded in a single call'),
          _MItem('Foreign stocks: item details now include the average time an item takes to sell out'),
          _MItem(
            'Browser: option to keep locked tabs loaded',
            detail:
                'When "only load tabs when used" is active, you can now exempt locked tabs. They load with the browser and '
                'are never put to sleep or rested while you are away (except for memory pressure request from the OS).',
          ),
          _MItem(
            'Scripts: the list can now be searched and sorted',
            detail:
                'Search by name (or inside the code, if you enable it in the options menu) and sort the list '
                'alphabetically or by install date. You can also keep the scripts with a pending update at the top.',
          ),
          _MItem(
            'Profile: choose which stats are shown in the Torn Stats chart',
            detail:
                'Tap the legend under the chart to open a dialog where you can hide any of strength, defense, '
                'speed and dexterity.',
          ),
          _MItem(
            'Profile: tap your ID in the header to open your own profile in the browser',
            detail: 'Tapping your name still shows your online status, and a long press still copies your ID.',
          ),
          _MItem(
            'Browser: added hospital timer on the attack page',
            detail:
                'The "This person is currently in hospital and cannot be attacked" message is replaced with a '
                'countdown of their remaining hospital time. The page automatically updates to "Start fight" when '
                'they are released.',
          ),
          _MItem('Browser: new option to limit the size of Torn\'s chat cache'),
          _MItem(
            'Browser: option to turn off the page graphics layer',
            detail:
                'Found in Advanced browser settings, under Memory. Pages are drawn into an extra graphics layer '
                'before being shown; turning it off uses less graphics memory, which might help if black or empty '
                'boxes appear over pages.',
            androidOnly: true,
          ),
        ],
      ),
      _MSection(
        icon: Icons.handyman,
        title: 'Fixed',
        color: Color(0xFF2E7D32),
        items: [
          _MItem('Profile: fixed spacing in stats chart when there is data missing'),
          _MItem('Travel: expenditure warnings are no longer shown when you are abroad or traveling'),
          _MItem('Alerts: foreign restock notifications now redirect correctly when tapped abroad'),
          _MItem('Fixed issue with back button not correctly closing some dialogs', androidOnly: true),
          _MItem('Fixed issues with company addiction refresh in Profile'),
          _MItem('Shortcuts: custom border color is now kept after restarting the app'),
          _MItem('Browser: custom tab names are no longer split in the middle of a word'),
          _MItem('Scripts: import overwrite mode no longer deletes other scripts'),
        ],
      ),
    ],
  ),

  const _MVersion(
    version: 'v3.16.0',
    date: '28 August 2026',
    sections: [
      _MSection(
        icon: Icons.auto_awesome,
        title: 'New',
        color: Color(0xFF1565C0),
        items: [
          _MItem(
            'Userscripts: install TornTools scripts from inside the app',
            detail:
                'The user scripts page now has a TornTools section listing the features that the TornTools team '
                'publishes as standalone scripts, sorted by category and searchable.\n\n'
                'Install the ones you want with a single tap and they will be kept up to date like any other script.\n\n'
                'These scripts are made and maintained by the TornTools team, not by Torn PDA, so please report '
                'any problem with them through their own channels, which are linked in the section.',
          ),
          _MItem('Userscripts: added documentation section'),
          _MItem(
            'Userscripts: update all your scripts at once',
            detail:
                'When script updates are available, a banner in the user scripts page opens a review screen '
                'with all of them: pick the ones you want and update them in a single tap, keeping their '
                'on/off state and custom API keys.\n\n'
                'Updates that request new permissions are flagged, and you need to expand '
                'them to review their code before they can be selected.',
          ),
        ],
      ),
      _MSection(
        icon: Icons.trending_up,
        title: 'Improved',
        color: Color(0xFFE65100),
        items: [
          _MItem('Userscripts: storage capacity warnings are now only shown when debug messages are enabled'),
          _MItem('Userscripts: faster injection when loading pages'),
          _MItem('Travel live updates: icons now show the direction of travel [bombel]', androidOnly: true),
          _MItem('Profile section now uses about half the API calls'),
          _MItem('Developer tools: storage entries can be deleted in bulk'),
        ],
      ),
      _MSection(
        icon: Icons.handyman,
        title: 'Fixed',
        color: Color(0xFF2E7D32),
        items: [
          _MItem('Events: HTML tags no longer show up in the timeline text'),
          _MItem('Chaining: tapping a target in the war or retaliation lists no longer fails to start the attack'),
          _MItem(
            'Alarms can now be set for waits longer than 24 hours',
            detail:
                'Alarms requested from a user script are not included and still stop at 24 hours, but a script '
                'can schedule a notification for any date.',
          ),
          _MItem('Fixed startup crashes on some devices'),
          _MItem('Browser: a page or script opening a window without an address no longer leaves a broken tab'),
        ],
      ),
    ],
  ),

  // TODO (App release): confirm the release date before publishing
  const _MVersion(
    version: 'v3.15.0',
    date: '08 August 2026',
    sections: [
      _MSection(
        icon: Icons.auto_awesome,
        title: 'New',
        color: Color(0xFF1565C0),
        items: [
          _MItem(
            'Quick items: added an option to hide loadouts',
            detail:
                'Hide the loadout chips from the quick items bar without removing them, so you can keep '
                'them out of the way when not at war and bring them back with their names and order intact.\n\n'
                'You will find the toggle in the quick items options menu.',
          ),
          _MItem(
            'Browser: you can now choose when unused tabs go to sleep',
            detail:
                'Tabs you have not opened for a while are put to sleep to keep Torn PDA light, and they '
                'load again next time you tap them.\n\n'
                'You can now pick how long that takes, or leave it on the recommended setting, in the new '
                'Memory section at the bottom of the advanced browser settings.',
          ),
          _MItem(
            'Browser: tabs can now rest while you are away',
            androidOnly: true,
            detail:
                'When you leave Torn PDA, the tabs you are not using can let go of their content '
                'so that the browser stays light while you are away. Tap one and it comes '
                'straight back to the same page.\n\n'
                'This helps to reduce crashes or unexpected reloads, which happens '
                'more often on phones with less memory. You can turn it on in the new Memory section at '
                'the bottom of the advanced browser settings.',
          ),
          _MItem(
            'Userscripts: share and install scripts as .user.js files',
            detail:
                'You can now export your scripts as standard .user.js files and import a .user.js file back, '
                'so it is easy to move scripts between Torn PDA and a desktop userscript manager such as '
                'Tampermonkey or Violentmonkey.\n\n'
                'Use the export and import options in the top menu of the User scripts page.',
          ),
          _MItem(
            'Userscripts: new native storage for script developers',
            detail:
                'Some scripts save a lot of data, and until now they had to squeeze it into the small space the '
                'browser shares between Torn and every script, so heavy ones would run out of room and start '
                'misbehaving.\n\n'
                'Scripts can now store their data with Torn PDA instead: much more space, its own room per script, '
                'and it survives clearing the browser cache. A green storage icon on the user scripts page marks the '
                'scripts that use it, and you can tap it to see how much they store and give them more room if they '
                'need it.\n\n'
                'This is opt-in for script developers, so if a script you love keeps hitting its limits, let its '
                'author know the option is there. The developer guide is linked below.',
            docUrl: 'https://github.com/Manuito83/torn-pda/blob/master/userscripts/TornPDA_Storage.md',
          ),
          _MItem(
            'Added Asclepius as a new revive provider',
            detail:
                'Asclepius is an independent revive faction offering affordable revives, paid directly to the '
                'reviver.\n\n'
                'You can enable it (and any other provider) in the reviving services section of the settings.',
          ),
        ],
      ),
      _MSection(
        icon: Icons.trending_up,
        title: 'Improved',
        color: Color(0xFFE65100),
        items: [
          _MItem('Faster and more reliable browser startup', androidOnly: true),
          _MItem('Idle browser tabs now release memory to keep the app light', androidOnly: true),
          _MItem('The browser now auto-recovers if a tab fails to load on startup', androidOnly: true),
          _MItem('Tabs now return to the same spot after the browser recovers a page', androidOnly: true),
          _MItem(
            'Browser: the reload button is easier to tap and shows its progress right away [bombel]',
            detail:
                'The reload icon now reacts the moment you tap it, turning into a spinner while the page '
                'loads, and it got a bigger touch area. Tapping it again still forces a fresh reload if a '
                'page gets stuck.',
          ),
          _MItem('Reinforced push notifications token persistence'),
        ],
      ),
      _MSection(
        icon: Icons.handyman,
        title: 'Fixed',
        color: Color(0xFF2E7D32),
        items: [
          _MItem('Fixed the browser occasionally loading blank on some devices', androidOnly: true),
          _MItem(
            'The app no longer closes if the system kills the browser page, including tabs in the background',
            androidOnly: true,
          ),
          _MItem(
            'Travel live updates: fixed plane direction and duplicate arrival notifications [bombel]',
            androidOnly: true,
          ),
          _MItem('Fixed travel live updates return flight recognition', androidOnly: true),
          _MItem('Fixed duplicated travel and racing live update cards', androidOnly: true),
          _MItem(
            'Fixed a possible error in injected scripts when reading element classes',
            detail:
                'Certain page elements report their classes in a format the scripts did not expect. '
                'Besides reading them correctly now, a script that hits an unexpected error while '
                'waiting for the page gives up instead of retrying forever.',
          ),
          _MItem(
            'Fixed userscripts losing access to GM helpers on pages where storage is not available [xentac]',
            detail:
                'On pages where the browser blocks storage, the GM helpers were not created at all, so every '
                'userscript on that page failed. They now keep working, and only the saved values are unavailable.',
          ),
          _MItem(
            'Fixed GM_setValue saving values that could not be read back [xentac]',
            detail:
                'Saving an empty value wrote something the scripts could not read again, and it stayed there '
                'taking up script storage space. Those values are now removed instead.',
          ),
          _MItem('Fixed userscripts not running again after the browser recovered a page [xentac]'),
          _MItem('Fixed a repeating error logged by the chat highlight feature [xentac]'),
          _MItem('Fixed travel max buy buttons not working for certain screen widths'),
          _MItem('Fixed abroad stay reminders opening an invalid page when tapped'),
          _MItem(
            'Fixed browser DevTools Storage list refreshing when tapping input fields and crashing on large stored values',
          ),
          _MItem('Fixed notifications that could stop arriving after the device notification token changed'),
          _MItem('Fixed the war targets list turning grey when sorting by hospital time'),
          _MItem('Fixed foreign stocks destination filter clashing with the saved country one'),
          _MItem('Fixed incoherent bazaar prices causing the Profile section to crash'),
        ],
      ),
    ],
  ),

  // NOTE! Android only
  if (Platform.isAndroid)
    const _MVersion(
      version: 'v3.14.3',
      date: '06 July 2026',
      notices: ["Android hotfix"],
      sections: [
        _MSection(
          icon: Icons.handyman,
          title: 'Fixed',
          color: Color(0xFF2E7D32),
          items: [_MItem('Fix for browser not initializing correctly on some devices')],
        ),
      ],
    ),

  const _MVersion(
    version: 'v3.14.2',
    date: '05 July 2026',
    sections: [
      _MSection(
        icon: Icons.handyman,
        title: 'Fixed',
        color: Color(0xFF2E7D32),
        items: [
          _MItem('Fixed incorrect plane icon showing in travel live updates'),
          _MItem('Fixed userscripts occasionally not running when opening a new tab'),
          _MItem('Fixed userscripts losing access to GM/PDA helpers after closing the browser'),
        ],
      ),
    ],
  ),

  const _MVersion(
    version: 'v3.14.1',
    date: '30 June 2026',
    sections: [
      _MSection(
        icon: Icons.trending_up,
        title: 'Improved',
        color: Color(0xFFE65100),
        items: [_MItem('FFScouter: the enemy activity panel now respects the War faction filter')],
      ),
      _MSection(
        icon: Icons.handyman,
        title: 'Fixed',
        color: Color(0xFF2E7D32),
        items: [
          _MItem('Fixed shops buy-max buttons style and behaviour'),
          _MItem('Fixed issues preventing scrolling to the bottom of some pages'),
          _MItem('Fixed userscripts occasionally not running on a cold start'),
          _MItem('Fixed userscripts not properly detecting PDA API handlers'),
        ],
      ),
    ],
  ),

  _MVersion(
    version: 'v3.14.0',
    date: '28 June 2026',
    sections: [
      const _MSection(
        icon: Icons.auto_awesome,
        title: 'New',
        color: Color(0xFF1565C0),
        items: [
          _MItem(
            'Alerts: added abroad stay reminders',
            detail:
                'Set notifications to remind you while you are sitting in a foreign country, '
                "so you don't forget you are abroad.\n\n"
                'Enable it in the Alerts section and pick the intervals you want (5 min, 15 min, 30 min, '
                '1 h, 6 h, 12 h, 24 h) measured from the moment you land.\n\n'
                'There is also an option to keep firing reminders while you are hospitalised abroad, '
                'off by default, so hospital stays pause the reminders and resume them once you are out.',
          ),
          _MItem('Added Buy 100 helper to city shops [DarXide]'),
          _MItem('Added awards comparison to profile checks and the training comparison dialog [DarXide]'),
          _MItem(
            'FFScouter Premium: stat distribution, travel timers and activity tracking',
            detail:
                'If your FFScouter key has an active premium subscription, you can use three new tools.\n\n'
                'Toggle them in Settings > FFScouter.\n\n'
                "Stat distribution: a target's stats breakdown in the FFScouter tab of the stats dialog.\n\n"
                'Travel and landing timers: the predicted landing time (TCT countdown) shown next to the travel '
                'icon on targets that are flying, in war and target cards and in profile checks. Tap it for the '
                'arrival window and route.\n\n'
                "Activity tracker: a 'likely online now' icon on each member (tap for their typical daily pattern "
                "in TCT), plus an 'Enemy activity' panel on the War page with a 24h heatmap per faction and the "
                'most-active members, flagging the strong ones who are online now.',
          ),
          _MItem(
            'Added a virus coding timer to Profile',
            detail:
                'When you are programming a virus, the remaining time now shows up '
                'automatically in the MISC section of your Profile.\n\n'
                'You can also enable a dedicated entry in the COOLDOWNS section '
                '(Settings / Profile options / Show virus coding) to schedule a manual '
                'notification, alarm or timer for when the virus is done.',
          ),
          _MItem(
            'Foreign stocks: auto-filter by destination while traveling or abroad',
            detail:
                'When you open the Foreign Stock section while you are flying to a country '
                'or already staying there, the list now shows only that country\'s stocks by default.\n\n'
                'A banner at the top makes it obvious why the view is filtered.\n\n'
                "If you prefer the old behavior, turn off 'Auto-filter by destination' in the "
                'Foreign Stock options dialog (gear icon, top right). Enabled by default.',
          ),
          _MItem(
            'Userscripts: added a permissions warning dialog before saving or loading scripts that declare @grant entries [DarXide]',
          ),
          _MItem(
            'Userscripts: added GM bulk value methods [Kwack]',
            detail:
                'Third-party scripts can now read, write and delete several stored values in a '
                'single call, using GM.getValues / GM_getValues, GM.setValues / GM_setValues and '
                'GM_deleteValues, matching modern scripting behavior.\n\n'
                'GM injection is also more robust, with safer value reads and style insertion '
                'before the page is fully ready.\n\n'
                'See the GM compatibility documentation (docs/userscripts/gm-compatibility.md) for '
                'the full list of supported APIs.',
          ),
        ],
      ),
      const _MSection(
        icon: Icons.trending_up,
        title: 'Improved',
        color: Color(0xFFE65100),
        items: [
          _MItem('Foreign stocks: improved chart time spacing and restock highlighting [DarXide]'),
          _MItem('Foreign stocks: departure notifications can now also be scheduled ahead of calculated time'),
          _MItem('Userscripts: refreshed GM compatibility documentation and added test coverage [DarXide]'),
        ],
      ),
      _MSection(
        icon: Icons.handyman,
        title: 'Fixed',
        color: const Color(0xFF2E7D32),
        items: [
          const _MItem('Userscripts: fixed GM handlers duplication in child tabs'),
          const _MItem('Fixed City Finder widget and airplane removal when traveling'),
          _MItem('Fixed live travel updates', androidOnly: !Platform.isIOS),
          const _MItem('Fixed browser focus events not firing until tap'),
          const _MItem('Fixed API usage in Loot'),
          const _MItem('Fixed travel indicator in several sections'),
        ],
      ),
    ],
  ),
];

const _defaultAuthor = 'Manuito';
final _creditTag = RegExp(r'\s*\[([^\]]+)\]');

const _contributorXids = <String, String>{
  'Manuito': '2225097',
  'Kwack': '2190604',
  'DarXide': '4059250',
  'bombel': '2362436',
  'xentac': '3354782',
  'Juoku': '2545301',
};

const _contributorColors = <Color>[
  Color(0xFF42A5F5),
  Color(0xFFEF5350),
  Color(0xFF66BB6A),
  Color(0xFFAB47BC),
  Color(0xFFFFA726),
  Color(0xFF26C6DA),
  Color(0xFFEC407A),
];

Color _colorFor(String name, List<String> ordered) {
  final i = ordered.indexOf(name);
  return _contributorColors[(i < 0 ? 0 : i) % _contributorColors.length];
}

Color _sectionAccent(Color base, bool isDark) {
  if (!isDark) return base;
  final hsl = HSLColor.fromColor(base);
  return hsl.withLightness((hsl.lightness + 0.32).clamp(0.0, 0.80)).toColor();
}

class ChangeLog extends StatefulWidget {
  final bool autoTriggered;
  final int? previousBuild;

  const ChangeLog({super.key, this.autoTriggered = true, this.previousBuild});

  @override
  ChangeLogState createState() => ChangeLogState();
}

class ChangeLogState extends State<ChangeLog> {
  final _changeLogItems = <ChangeLogItem, List<dynamic>>{};
  final _scrollController = ScrollController();

  bool _showAllChanges = false;
  static const int _initialItemsToShow = 3;

  late List<_MVersion> _modernVersions;

  bool _isCloseButtonEnabled = false;
  int _countdownSeconds = 3;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _initializeItems();

    if (widget.autoTriggered) {
      _startCountdown();
    } else {
      _isCloseButtonEnabled = true;
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    _timer?.cancel();
    super.dispose();
  }

  @override
  void reassemble() {
    super.reassemble();
    _initializeItems();
  }

  void _startCountdown() {
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_countdownSeconds > 0) {
        setState(() {
          _countdownSeconds--;
        });
      } else {
        setState(() {
          _isCloseButtonEnabled = true;
        });
        _timer?.cancel();
      }
    });
  }

  void _initializeItems() {
    _changeLogItems.clear();
    _modernVersions = _modernChangelog();
    _createItems();
  }

  void _createItems() {
    final itemList = <ChangeLogItem>[];

    // Modern versions live in _modernChangelog()

    // v3.13.4 - Build 650 - built 05/04/2026
    itemList.add(
      ChangeLogItem()
        ..version = 'Torn PDA v3.13.4'
        ..date = '12 MAY 2026'
        ..features = [
          ComplexFeature(
            "Drawer sections can now be reordered, hidden and customized",
            explanation:
                "Go to Settings / Drawer sections to configure.\n\n"
                "You can now change the order of all sections in the app's main drawer menu, "
                "as well as hide those you don't use. Settings and About are always visible.\n\n"
                "Two dividers are also available and can be freely positioned within the list.\n\n"
                "Previously scattered visibility options (Ranked Wars, Stock Market, Travel and Wiki) "
                "have been consolidated into this new menu.",
          ),
          "Added item blacklist to foreign stocks [DarXide]",
          "Added 'sort by rarity' option to foreign stocks [DarXide]",
          "Userscripts: added PUT and DELETE HTTP request handlers [DarXide]",
          "Userscripts: fixed @match pattern handling [DarXide]",
          "Userscripts: implemented additional GM compatibility features [DarXide]",
          "Several performance, code and documentation improvements [DarXide]",
          "Profile: floating action button can now be hidden",
          "Profile: work stats now show a total in the expanded view",
          "Added confirmation dialog for deleting target with an attached note [DarXide]",
          "Browser: restore scroll position on reload is now optional",
          "Fixed issue with stock alerts not accepting decimal values [DarXide]",
          "Fixed time calculation for delayed travel departure [DarXide]",
          "Fixed foreign restock estimates [DarXide]",
          if (Platform.isAndroid) "Fixed several Live Updates issues [bombel]",
          "Fixed alarm icon not turning green when active in some devices",
          "Fixed travel return button not working in some cases",
          "Fixed userscripts toggle persistence",
          if (Platform.isIOS) "Fixed app icon not updating correctly",
        ],
    );

    // v3.13.3 - Build 643 - built 16/04/2026
    itemList.add(
      ChangeLogItem()
        ..version = 'Torn PDA v3.13.3'
        ..date = '20 APR 2026'
        ..features = [
          "Player profile widget now shows active bounties",
          "Shortcuts can now be customized with different icons, color overlays, and border colors",
          "Added grid carousel display mode for shortcuts in Profile [shahiutsav]",
          "Drug and booster cooldown travel warnings now support a configurable time threshold",
          "Dev: new architecture overview docs [DarXide]",
          "Several code fixes to prevent memory leaks [DarXide]",
          "Fixed URL redirects [Kwack]",
          "Fixed bazaar Fill Max button [Kwack]",
          "Fixed user script detection logic from browser",
        ],
    );

    // v3.13.2 - Build 639 - built 30/03/2026
    itemList.add(
      ChangeLogItem()
        ..version = 'Torn PDA v3.13.2'
        ..date = '05 APR 2026'
        ..features = ["Fixed YATA Awards section [Kwack]"],
    );

    // v3.13.1 - Build 638 - built 22/03/2026
    itemList.add(
      ChangeLogItem()
        ..version = 'Torn PDA v3.13.1'
        ..date = '25 MAR 2026'
        ..hotfixes = ['Hotfix for notifications not working in some devices']
        ..features = [
          "Added Racing Live Updates",
          "Trades: added TornW3B sync support",
          "Added fair fight calculation from FFScouter in war targets cards",
          "Added FFScouter data to War stats sharing",
          "Added Combat Ready as a new revive provider",
          "Added option to close browser in floating action button",
          "Local backups can now be exported in a shareable mode without API keys or auth data",
          ComplexFeature(
            "Added fast keyboard option for the browser",
            explanation:
                "Disabled by default.\n\n"
                "Go to Settings / Advanced Browser Settings and scroll down to the Maintenance section.\n\n"
                "When enabled, the browser will no longer resize when the keyboard appears, "
                "which might have a positive impact on keyboard animation speed (this is highly "
                "dependent on the device and keyboard used).\n\n"
                "IMPORTANT: the keyboard will overlay the bottom of the page (tab bar).",
          ),
          "Improved spacing between links in quick item response messages",
          "Added option to copy required cash in Foreign Stocks",
          "Travel notifications and live updates can now open Foreign Stocks instead of the browser",
          "Fixed Quick Items response box using personal items for faction links",
          "Fixed Torn Stats error message toast",
        ],
    );

    // v3.12.2 - Build 630 - built 21/02/2026
    itemList.add(
      ChangeLogItem()
        ..version = 'Torn PDA v3.12.2'
        ..date = '25 FEB 2026'
        ..features = [
          if (Platform.isAndroid) "Added racing icon to home screen widget",
          "Fixed several reported issues with Quick Items",
          "Fixed several general issues and memory leaks [bombel]",
          "Fixed typos in delayed flight notifications [HangingLow]",
          "Added config templates and build documentation for developers [OneMind]",
        ],
    );

    // v3.12.1 - Build 629 - built 13/02/2026
    itemList.add(
      ChangeLogItem()
        ..version = 'Torn PDA v3.12.1'
        ..date = '♡ 14 FEB 2026 ♡'
        ..features = [
          if (Platform.isAndroid) "Travel Live Updates: improvements and fixes [bombel]",
          "FFScouter: added API key creation, check and registration process",
          "Quick Items: added option to disable inventory quantities",
          "Quick Items: added option to replace the add button (+) with a long-press gesture anywhere on the widget",
          "The double-tap on Torn's header bar to exit full screen can now be disabled",
          "Added manual input option for war target stats filters",
          "Added option to disable the update dialog",
          "Fixed travel expenditure showing repeatedly",
        ],
    );

    // v3.12.0 - Build 624 - built 08/02/2026
    itemList.add(
      ChangeLogItem()
        ..version = 'Torn PDA v3.12.0'
        ..date = '11 FEB 2026'
        ..features = [
          ComplexFeature(
            "Added FFScouter integration for battle score estimates",
            explanation:
                "FFScouter is an external service that estimates battle scores for Torn players.\n\n"
                "Two new options are available in Settings (Stats & Player Notes):\n\n"
                "1. Prefer FFScouter battle score: replaces the vague estimated stats range "
                "(e.g. '2M - 25M') with FFScouter's battle score estimate on war cards, retal cards "
                "and profile checks. Also used for sorting, filters and SmartScore calculations. "
                "Data is cached locally for 24 hours.\n\n"
                "2. Override old spies (1-12 months): when enabled, if a spy is older than the "
                "configured threshold, FFScouter's estimate will be shown instead. "
                "A clock icon indicates when this override is active.\n\n"
                "FFScouter data is also available in the Faction Assistance dialog, so faction "
                "members can receive battle score and fair fight estimates in assist notifications.\n\n"
                "An FFScouter section with detailed tips has been added to the Tips page.\n\n"
                "You need an FFScouter API key (free at ffscouter.com) to use these features. "
                "Set it up in Chaining > FFScouter tab > API Key.",
          ),
          if (Platform.isAndroid) "Travel Live Updates: improvements and fixes [bombel]",
          "Improved Quick Items selection interface",
          "Quick Items can now be disabled (personal and faction separately)",
          "Improved faction attack assistance notification settings",
          "Added seconds to targets cards red-status countdown",
          "Added education information to Profile's cooldowns section",
          "Added option to open deep links in a new tab",
          "Removed obsolete providers",
          "Updated Wiki entries",
          "Fixed travel expenditure warning not showing in some cases",
          "Fixed travel wallet money warning quantity persistence",
          "Fixed app update dialog",
        ],
    );

    // v3.11.0 - Build 611 - built 26/01/2026
    itemList.add(
      ChangeLogItem()
        ..version = 'Torn PDA v3.11.0'
        ..date = '01 FEB 2026'
        ..features = [
          if (Platform.isAndroid)
            ComplexFeature(
              "Travel Live Updates are now available on Android [bombel]",
              explanation:
                  "Use the switch below to enable them.\n\n"
                  "When enabling, you'll be prompted to review battery optimization "
                  "settings to keep updates running in the background.\n\n"
                  "You can change this setting in the Alerts section later on.\n\n"
                  "Credits for the implementation go to bombel [2362436]",
            ),
          if (Platform.isAndroid)
            Consumer<SettingsProvider>(
              builder: (context, settings, child) {
                return Padding(
                  padding: const EdgeInsets.only(left: 45.0, right: 0),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Flexible(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              "Travel Live Update",
                              style: TextStyle(fontStyle: FontStyle.italic, fontWeight: FontWeight.bold),
                            ),
                            Text("(disabled by default)", style: TextStyle(fontStyle: FontStyle.italic)),
                          ],
                        ),
                      ),
                      Switch(
                        value: settings.androidLiveActivityTravelEnabled,
                        onChanged: (bool value) async {
                          settings.androidLiveActivityTravelEnabled = value;

                          if (value) {
                            await _checkAndroidBatteryOptimization();
                          }
                        },
                        activeThumbColor: Theme.of(context).colorScheme.primary,
                      ),
                    ],
                  ),
                );
              },
            ),
          ComplexFeature(
            "Overhauled Quick Items selection and categories (wiped existing ones)",
            explanation:
                "Quick Items have been redesigned to that they can be selected from TORN's item list.\n\n"
                "This also allows new categories of quick items (e.g. weapons, armor, etc.) to be selected.\n\n"
                "Faction quick items remain unchanged.\n\n",
          ),
          "War: fixed war targets sorting by stats",
          "War: improved API limits management when updating many war targets",
          "Added new target sorting sheet",
          "Added on time option for local notifications, alarms, and timers where applicable",
          ComplexFeature(
            "Dev: added 'tab state' webview handler (see details)",
            explanation:
                "Adds a handler and event so user scripts can read tab state (UUID, active tab flag,"
                " and browser visibility) and stay in sync across tab switches.\n\n"
                "Please visit the ./docs section in Github for more information.",
          ),
          "Added sorting to Dev Tools tabs and size data for storage items",
          "Added option to avoid keyboard overlapping the browser in certain devices (disabled by default)",
          "Improved user auth recovery process",
          "Fixed events timeline text formatting in Profile",
          "Fixed foreign stocks data submission to YATA and Prometheus",
          "Fixed scroll behavior in Foreign Stocks page",
          "Fixed TORN targets import erasing existing targets",
          if (Platform.isIOS) "Fixed browser dialogs closing rapidly on certain devices",
        ],
    );

    // v3.10.1 - Build 604 - 30/12/2025
    itemList.add(
      ChangeLogItem()
        ..version = 'Torn PDA v3.10.1'
        ..date = '06 JAN 2026'
        ..features = [
          "Chaining: TORN targets can now be imported to the targets list",
          "Loot: added customizable lead time options for automatic notifications (alerts)",
          if (Platform.isIOS)
            ComplexFeature(
              "Alarms can now be used in addition to notifications (iOS 26+)",
              explanation:
                  "All Profile, Loot, Travel Boarding, and browser notifications can now "
                  "be activated as alarms instead.\n\n"
                  "Under the hood, they use native iOS AlarmKit which is only supported on iOS 26 and later\n\n"
                  "Current pending alarms can be seen (and cancelled) in Settings > Active Alarms",
            ),
          "Scripts: added option to temporarily disable all user scripts",
          "Dev Tools: added Scripts tab to manage active userscripts for the current page",
          "Fixed max buy buttons for bazaars",
          "Fixed new version update dialog persistence",
          "Fixed foreign stocks data submission to YATA and Prometheus",
        ],
    );

    // v3.10.0 - Build 601 - 21/12/2025
    itemList.add(
      ChangeLogItem()
        ..version = 'Torn PDA v3.10.0'
        ..date = '26 DEC 2025'
        ..features = [
          "Overhauled war target sorting: added smart score weighting, filters and improved hospital time handling",
          "Foreign Stocks: added option to set a market selling fee for profit calculation",
          "Foreign Stocks: added filter for OC items",
          "Friends: added option to import an entire faction",
          "Improved Torn Stats chart cache data handling",
          ComplexFeature(
            "Added browser handler to share files from user scripts (see details)",
            explanation:
                "The new handler allows web content / user scripts to share files "
                "(like CSVs or images) generated within the browser to the native side of the app, "
                "triggering the system share sheet.\n\n"
                "Please visit the ./docs section in Github for more information.",
          ),
          "Added option to prevent keyboard from opening when tapping basket icon abroad (enabled by default)",
          "Updated images for new items",
          "Fixed Foreign Stocks data submission to YATA and Prometheus",
          "Fixed max buy buttons abroad",
          "Fixed axis margin for foreign stocks charts",
        ],
    );

    // v3.9.6 - Build 598 - 13/12/2025
    itemList.add(
      ChangeLogItem()
        ..version = 'Torn PDA v3.9.6'
        ..date = '16 DEC 2025'
        ..features = [
          "Profile widget can now be hidden when attacking (shown by default)",
          "Added more time range filtering options for Torn Stats chart",
          "Added colored time range and error messages for TS stats chart",
          "Fixed Foreign Stocks data submission to YATA and Prometheus",
          "Fixed option to option to hide foreign items info",
          "Fixed quick travel return button",
          "Fixed max buy buttons abroad",
          "Fixed browser history navigation issues",
        ],
    );

    // v3.9.5 - Build 594 - 09/12/2025
    itemList.add(
      ChangeLogItem()
        ..version = 'Torn PDA v3.9.5'
        ..date = '10 DEC 2025'
        ..hotfixes = ['Resolved issues with TS chart and jobless warning']
        ..features = [
          "User scripts can now be exported and imported in a JSON file",
          "Profile: added Arson crime",
          "Profile: added edit icon to shortcuts list (can be disabled)",
          "Profile: added jobless warning with links to Hire Haven and newspaper (can be disabled)",
          "Profile: added option to show both TS stats charts and to select time range",
          "Added direct browser access from Foreign Stocks section",
          "Optimized API call rate when bringing app to foreground",
          "Added automatic local backup for scripts to help mitigate database issues",
          "Locked tabs navigation exceptions now accept wildcards (*) and can be edited",
          "Elimination messages can now be excluded from chat notifications",
          "Fixed persistence for locked tabs navigation exceptions",
          "Fixed Calendar not taking user-selected event start time into account",
          "Fixed issues with empty loadout names in quick items",
          "Fixed issues with locked tabs and navigation",
          "Fixed spies dialog search not working in some devices",
          "Fixed issues with player notes dialog getting covered by keyboard",
          "Fixed browser history not updating correctly in some cases",
          "Fixed dialogs impeding touch interaction in some devices",
          "Fixed Torn Stats chart export dialog closing unexpectedly",
          "Fixed issues when sharing user scripts with cloud backup",
          "Fixed browser losing state when rotating in some devices",
        ],
    );

    // v3.9.3 - Build 587 - 17/10/2025
    itemList.add(
      ChangeLogItem()
        ..version = 'Torn PDA v3.9.3'
        ..date = '20 OCT 2025'
        ..features = [
          "Player notes now support color-only entries",
          "Improved player notes dialog interface",
          "Improved tab icons handling",
          "Added The Wolverines revive services",
          "Improved spies dialog with search and better performance",
          ComplexFeature(
            "Added option to display all rented out properties in the Misc card",
            explanation:
                "Disabled by default"
                "\n\nIf active, you will see all the properties you rent out to other players in the "
                "Rented Properties section in the Miscellaneous card. If inactive, you will only "
                "see the properties you rent (the ones you pay rent for)\n\n"
                "You can toggle this option via the Profile Page options menu (gear icon in the Profile Page)",
          ),
          "Added local backup reminders",
          "Fixed bank expiry time calculation",
          "Fixed size limit for user scripts' cloud backup",
          "Fixed notifications getting cleared when opening the app even if disabled",
          "Fixed war widget time zone settings",
          "Fixed shortcuts to market items not loading the correct URL",
          "Fixed missing items icons",
          "Fixed several other reported issues",
          "Migrated app settings to new local database",
        ],
    );

    // v3.9.2 - Build 581 - 19/09/2025
    itemList.add(
      ChangeLogItem()
        ..version = 'Torn PDA v3.9.2'
        ..date = '20 SEP 2025'
        ..hotfixes = ['Resolved issues with foreign stocks filtering']
        ..features = [
          ComplexFeature(
            "Player notes system overhauled",
            explanation:
                "The player notes system has been completely redesigned so that all notes "
                "are now shared between targets, war targets, stakeouts, friends and profile pages.\n\n"
                "For this last item, a new widget can be enabled in the player profile page to show or allow to take "
                "notes directly in the browser (see Settings / Advanced Browser Settings / Player Profiles)\n\n"
                "Notes can be accessed and edited from any of these sections, and will be reflected "
                "in all other sections.\n\n"
                "Please note that existing notes have been migrated to the new system, but you may "
                "want to review them to ensure they are still relevant.\n\n"
                "You can access all notes from the Settings / Stats and Player Notes section.",
          ),
          "Added cache for foreign stock data as a fallback when providers are unreachable",
          "Fixed capacity calculation for max buy buttons abroad [Kwack]",
          "Fixed war widget colors in dark mode",
          "Fixed locked navigation toast location",
          "Updated app engine",
        ],
    );

    // v3.9.0 - Build 576 - 07/09/2025
    itemList.add(
      ChangeLogItem()
        ..version = 'Torn PDA v3.9.0'
        ..date = '08 SEP 2025'
        ..features = [
          if (Platform.isAndroid) "Added home screen widget with War information",
          if (Platform.isIOS) "[iOS 17+] Added home screen widget with War information",
          "Added double-tap on Torn's header bar to exit full screen mode",
          "Added option to hide foreign items info (details and large picture) when abroad",
          Consumer<SettingsProvider>(
            builder: (context, settings, child) {
              return Padding(
                padding: const EdgeInsets.only(left: 45.0, right: 5),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Flexible(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [Text("(disabled by default)")],
                      ),
                    ),
                    Switch(
                      value: settings.removeForeignItemsDetails,
                      onChanged: (bool value) {
                        settings.removeForeignItemsDetails = value;
                      },
                      activeThumbColor: Theme.of(context).colorScheme.primary,
                    ),
                  ],
                ),
              );
            },
          ),
          "Fixed duplicated fill-max buttons whilst abroad [Kwack]",
          "Fixed bazaar fill-max buttons [Kwack]",
          "Fixed chain watcher notifications",
        ],
    );

    // v3.8.4 - Build 572 - 20/08/2025
    itemList.add(
      ChangeLogItem()
        ..version = 'Torn PDA v3.8.4'
        ..date = '25 AUG 2025'
        ..hotfixes = [
          Platform.isIOS
              ? "Minimum supported OS version will be updated to iOS 15 soon"
              : "Minimum supported OS version will be updated to Android 7 (Nougat) soon",
        ]
        ..features = [
          "User scripts can now be accessed from the browser URL dialog",
          if (Platform.isAndroid) "Discreet notification setting now also applies to alarms and timers",
          ComplexFeature(
            "Added high refresh rate control",
            explanation:
                "Settings > Screen Configuration (disabled by default)\n\n"
                "Enables the highest available refresh rate on supported devices "
                "(e.g., 90Hz, 120Hz) for smoother animations.\n\n"
                "May increase battery consumption and device heat but provides smoother animations.",
          ),
          "Fixed issues when sorting targets",
          "Fixed rented properties information in Profile (Misc card)",
          "Fixed browser reset when rotating screen",
          "Fixed regression in GET requests from GM_xmlhttpRequest [tiksan]",
          "Fixed Dev Tools console issues",
        ],
    );

    // v3.8.3 - Build 567 - 02/08/2025
    itemList.add(
      ChangeLogItem()
        ..version = 'Torn PDA v3.8.3'
        ..date = '05 AUG 2025'
        ..features = [
          if (Platform.isAndroid) "Added native Google login (Settings)",
          if (Platform.isIOS) "Added native Apple and Google login (Settings)",
          ComplexFeature(
            "Added Developer Tools for advanced users",
            explanation:
                "You can now access additional developer tools directly within the app\n\n"
                "To open them, tap the browser's title bar to open the URL Menu (or long-press the 'CLOSE' button in dialog mode) and select 'Open Dev Tools'.\n\n"
                "This new screen provides three essential utilities for inspecting the WebView:\n\n"
                "1. Terminal: another place to access the terminal, and execute JavaScript commands. Includes command history.\n\n"
                "2. Network: list of all network resources (scripts, images, APIs) loaded by the current page, including their type and load time.\n\n"
                "3. Storage: inspect and manage Cookies, Local Storage, and Session Storage. You can view, edit, and delete individual items.\n\n"
                "A special 'hide' timer is also included (see the appbar icon), allowing you to temporarily close the Dev Tools to interact with the underlying WebView and then automatically reopen them to see the results.",
          ),
          "Added Torn's ToS table in Settings when adding a new API key [TheProgrammer]",
          if (Platform.isIOS) "Fixed incorrect live activity activations",
          "Updated UserScript API [Kwack]",
          "Fixed chat notifications resetting after switching faction or company",
          "Fixed missing Print Store shortcut",
          "Fixed Wiki references",
          "Fixed user scrips persistence",
          "Fixed sliding up panel layout in split screen mode",
          "Fixed wrong OC v2 activation when not migrated",
        ],
    );

    // v3.8.2 - Build 550 - 15/06/2025
    itemList.add(
      ChangeLogItem()
        ..version = 'Torn PDA v3.8.2'
        ..date = '20 JUN 2025'
        ..features = [
          if (Platform.isIOS && kSdkIos >= 17.2)
            "Travel live activities will now start automatically with app closed or in the foreground",
          if (Platform.isIOS && kSdkIos >= 16.2) "Travel live activities are now enabled by default",
          if (Platform.isIOS && kSdkIos >= 16.2)
            Consumer<SettingsProvider>(
              builder: (context, settings, child) {
                return Padding(
                  padding: const EdgeInsets.only(left: 45.0, right: 0),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Flexible(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              "Travel Live Activities",
                              style: TextStyle(fontStyle: FontStyle.italic, fontWeight: FontWeight.bold),
                            ),
                            Text("(enabled by default)", style: TextStyle(fontStyle: FontStyle.italic)),
                          ],
                        ),
                      ),
                      Switch(
                        value: settings.iosLiveActivityTravelEnabled,
                        onChanged: (bool value) {
                          settings.iosLiveActivityTravelEnabled = value;
                        },
                        activeThumbColor: Theme.of(context).colorScheme.primary,
                      ),
                    ],
                  ),
                );
              },
            ),
          "Added accessibility (talkback) improvements in the Profile section",
          ComplexFeature(
            "Added browser handler to open other device applications (see details)",
            explanation:
                "The new handler allows web content / user scripts to launch external applications "
                "(like Discord) by passing a URL from JavaScript to the native side of the app\n\n"
                "Please visit the ./docs section in Github for more information.",
          ),
          "Fixed issues with API key in YATA stats dialog",
          "Fixed status color counter widget not updating properly",
          "Fixed hospital notifications for war targets not working in some devices",
        ],
    );

    // v3.8.1 - Build 542 - 07/06/2025
    itemList.add(
      ChangeLogItem()
        ..version = 'Torn PDA v3.8.1'
        ..date = '10 JUN 2025'
        ..features = [
          if (Platform.isIOS)
            ComplexFeature(
              "Added live activity support for traveling",
              explanation:
                  "Only available for iOS 16.2 and above\n\n"
                  "See Alerts / Live Activities\n\n"
                  "This feature allows you to track your travel in real-time, "
                  "providing updates on your journey directly on your device's lock screen or dynamic island.\n\n"
                  "IMPORTANT: for the time being, live activities will only activate if travel starts or takes place "
                  "at some point while with Torn PDA in the foreground.\n\n"
                  "Please note that this is a beta feature and may not work as expected in all cases (any feedback is appreciated).",
            ),
          "Userscripts now support individual custom API keys",
          "Global ranked war list is now searchable and can be sorted",
          "Added war date to the war widget in Profile",
          if (Platform.isAndroid) "Fixed Google login issues",
          "Fixed OC information not showing in Profile",
          "Fixed chat notifications showing when disabled",
          "Moved settings search functionality to appbar",
          "Fixed new browser tab request from user scripts",
        ],
    );

    // v3.8.0 - Build 531 - 09/05/2025
    itemList.add(
      ChangeLogItem()
        ..version = 'Torn PDA v3.8.0'
        ..date = '12 MAY 2025'
        ..features = [
          "Main settings section is now searchable",
          "All Torn PDA settings can now be exported and imported locally",
          ComplexFeature(
            "Added share attack information functionality for war targets",
            explanation:
                "You can now share (copy or send to your faction chat) the attack information "
                "of any of your war targets.\n\n"
                "This includes the target's name, stats (estimated but also spied and TSC when available), "
                "together with the attack URL\n\n"
                "Look for the share icon in the target's card, bottom right corner",
          ),
          "Browser should now center fields correctly when the keyboard is shown",
          ComplexFeature(
            "Added memory usage widget to main drawer menu and browser appbar",
            explanation:
                "Enable it in Settings, under the Troubleshooting section.\n\n"
                "This widget is intended to help you understand how different configurations (e.g.: "
                "browser tabs, scripts, etc.) affect Torn PDA's memory usage.\n\n"
                "Be aware that memory usage information might not be accurate in some devices.",
          ),
          ComplexFeature(
            "Added API error log for troubleshooting",
            explanation:
                "Torn PDA will record the latest 30 API errors for each session.\n\n"
                "This is useful for troubleshooting issues with the API, normally upon request "
                "from Torn PDA developers.\n\n"
                "It can be found in Settings, under the Troubleshooting section.",
          ),
          "Split discreet notifications toggle into local (Settings section) and Alerts",
          "Improved app memory handling",
          "Fixed Torn Exchange profit calculation",
          "Fixed quick items response text in faction armory",
        ],
    );

    // v3.7.4 - Build 511 - 12/04/2025
    itemList.add(
      ChangeLogItem()
        ..version = 'Torn PDA v3.7.4'
        ..date = '15 APR 2025'
        ..hotfixes = ["Fixed issue with AWH pricing"]
        ..features = [
          "Alerts: company messages can now be filtered out in chat notifications",
          "Added Wiki to the main drawer menu",
          ComplexFeature(
            "Added accesible text color option",
            explanation:
                "See Settings / Theme.\n\n"
                "Activate this option to replace all colored texts with the default text color (white or black). "
                "\n\nThis can improve readability for users with color vision deficiencies, but might make "
                "it harder to identify the performance of some indicators."
                "\n\nNote: this option only applies to the app and not to the web, "
                "and is not yet available in all sections. You can contact us to offer further suggestions.",
          ),
          ComplexFeature(
            "Added notes to player profile widgets",
            explanation:
                "Enabled by default. See Settings / Advanced Browser Settings / Player Profiles\n\n"
                "If enabled, this will show a notes widget in the profile page "
                "for those players that you have added notes to (as friends, stakeouts or targets)"
                "\n\nThe notes icon is actionable (tap to change notes)",
          ),
          "Notes are now properly shared between targets, war target, stakeouts and friends",
          "Added new webview handlers to show a native toast and force a page reload from native code",
          "Flower and Plushie sets are now properly identified in Torn Exchange trades",
          "Fixed trade page not updating automatically when the other user updates the contents",
          "Fixed issues with HTML spacing in forums",
          "Fixed issues when hiding chat",
          if (Platform.isAndroid) "Fixed home screen widget sizing and update frequency issues",
        ],
    );

    // v3.7.2 - Build 505 - 22/03/2025
    itemList.add(
      ChangeLogItem()
        ..version = 'Torn PDA v3.7.2'
        ..date = '01 APR 2025'
        ..features = [
          "Improved information provided for OC 2",
          ComplexFeature(
            "User scripts: added handlers to schedule notifications from JS code (see details)",
            explanation:
                "You can trigger native notifications from your user scripts using the "
                "new handlers available. This also includes alarms and timers for Android.\n\n"
                "Please refer to the disclaimer in the user scripts section, or visit Torn PDA's wiki or "
                "./docs section in Github for more information.\n\n"
                "A test website has also been created to help you understand the different features available.",
          ),
          ComplexFeature(
            "Browser: improved developer terminal (see details)",
            explanation:
                "The terminal can now be resized, shared and its text is selectable.\n\n"
                "You can also expand the terminal in a dialog covering the whole screen, which includes the capacity "
                "to enter text and execute commands.\n\n"
                "Terminals are now independent for each tab, and you can also clear them individually.",
          ),
          "Chaining: targets can now be sorted by time added",
          "Alerts: added events notification filter for market sales",
          if (Platform.isAndroid)
            "Fixed app widget not resizing properly to one row in certain devices (requires re-adding)",
          "Fixed browser opening images several times in a row",
          "Fixed airplane removal setting while traveling",
          "Fixed API key not working when pasted in certain devices",
        ],
    );

    // v3.7.1 - Build 497 - 20/02/2025
    itemList.add(
      ChangeLogItem()
        ..version = 'Torn PDA v3.7.1'
        ..date = '25 FEB 2025'
        ..features = [
          "Alerts: faction messages can now be filtered out in chat notifications",
          ComplexFeature(
            "Added navigation arrows to the browser (see details)",
            explanation:
                "Forward and backward navigation arrows can now be shown in the browser "
                "when using the default browser style.\n\n"
                "The default configuration is to show them only in wide-screen mode, but you can "
                "force them to always be visible, even on narrower screens. In this case, please note that Torn PDA "
                "will do its best to accommodate the icons, but they may not always be displayed "
                "(e.g., when other icons need to be shown, such as when chaining).\n\n"
                "You can change this configuration in Settings / Advanced Browser Settings / Show Navigation Arrows",
          ),
          "Fixed chat notifications",
          "Fixed deep links issues",
          "Fixed deactivation of money on hand travel warning from dialog",
        ],
    );

    // v3.7.0 - Build 492 - 08/02/2025
    itemList.add(
      ChangeLogItem()
        ..version = 'Torn PDA v3.7.0'
        ..date = '14 FEB 2025'
        ..features = [
          ComplexFeature(
            "Alerts: added notification for subscribed forum threads",
            explanation:
                "Disabled by default: you can enable it in Alerts"
                "\n\nNOTE: in order to reduce API load, checks will be performed "
                "every 15 minutes, so the notification may not be immediate "
                "after a new post is made",
          ),
          ComplexFeature(
            "Profile: added OC v2 information to the misc card",
            explanation:
                "Torn PDA will try to assess whether your faction has already switched to OC v2 "
                "every couple of days (in order to save API calls). Hoever, you can manually set the OC version in "
                "Settings / Organized Crime\n\n"
                "Should you wish to return to OC v1 (if you join a faction that hasn't changed yet), remember "
                "to revert the OC version in Settings",
          ),
          ComplexFeature(
            "Clock now highlights active events and competitions",
            explanation:
                "Enabled by default (can be disabled in Settings > Time).\n\n"
                "Tapping the clock will now display a toast notification when an event or competition is active, showing "
                "details and the remaining time until it ends.",
          ),
          "Added full-screen browser as default app launch option",
          "Added minimum money on hand to the travel warning dialog",
          if (Platform.isIOS) "Added additional app icons",
          "Scripts and UI fixes [Kwack]",
        ],
    );

    // v3.6.8 - Build 483 - 22/01/2025
    itemList.add(
      ChangeLogItem()
        ..version = 'Torn PDA v3.6.8'
        ..date = '26 JAN 2025'
        ..features = [
          "Enhanced browser floating action button with additional customization options for buttons and actions",
          "Fixed player profile widget",
          "Fixed estimated stats calculation",
          "Fixed player level calculation for recent attacks [Tenren]",
          "Fixed relative time calculation for events in the past",
          "Fixed margin issues when browser is started in full screen mode with hidden tabs",
        ],
    );

    // v3.6.7 - Build 480 - 28/12/2024
    itemList.add(
      ChangeLogItem()
        ..version = 'Torn PDA v3.6.7'
        ..date = '30 DEC 2024'
        ..hotfixes = ["Resolved issues with the travel widget and graphic display problems on certain devices"]
        ..features = [
          "Profile: added user's market items details",
          ComplexFeature(
            "Browser: added Floating Action Button (see Tips!)",
            explanation:
                "Disabled by default: you can enable it in Settings / Advanced Browser Settings"
                "\n\nIt is HIGHLY recommended that you visit the Tips section to understand "
                "how to properly use this feature to its full potential"
                "\n\nThe Floating Action Button is a feature that allows you to perform "
                "indirect actions on your tabs as well as some direct navigation actions. "
                "It has several functions that are important to know to get the most out of it.\n\n"
                "This can have many uses and help in a multitude of situations. It can also "
                "prevent involuntarily activating voice commands or assistants when double- "
                "or triple-tapping the bottom edge in some devices.",
          ),
          "Trades: added button to copy Torn Exchange receipt URL",
          "Fixed an issue preventing some web interactions in certain devices",
        ],
    );

    // v3.6.4 - Build 471 - 14/12/2024
    itemList.add(
      ChangeLogItem()
        ..version = 'Torn PDA v3.6.4'
        ..date = '15 DEC 2024'
        ..hotfixes = ['Resolved incorrect estimated stats calculation in the War section']
        ..features = ["Fixed player profile widget", "Fixed chat notifications in split screen"],
    );

    // v3.6.2 - Build 467 - 07/11/2024
    itemList.add(
      ChangeLogItem()
        ..version = 'Torn PDA v3.6.2'
        ..date = '09 DEC 2024'
        ..hotfixes = ['Resolved an issue affecting the reordering of tabs']
        ..features = [
          "Added channel info to chat notifications",
          "Fixed notifications for own chat messages",
          "Fixed cooldown calculations for traveling",
          "Fixed deep links issues",
          "Fixed revive icon in Profile",
          "Fixed browser search",
        ],
    );

    // v3.6.0 - Build 463 - 01/11/2024
    itemList.add(
      ChangeLogItem()
        ..version = 'Torn PDA v3.6.0'
        ..date = '05 DEC 2024'
        ..features = [
          ComplexFeature(
            "Added chat notifications (disabled by default)",
            explanation: "You can toggle them in the Alerts section!",
          ),
          "Added browser links to the Events timeline in Profile",
          ComplexFeature(
            "Added option to remove unused tabs",
            explanation:
                "Manual trigger: use the triple-dotted icon in the browser's tab bar, "
                "then tab the red bin icon to see more options.\n\n"
                "Automatic task: activate a periodic removal in Settings / Advanced Browser Settings / Tabs",
          ),
          "War: added option to sort by travel distance",
          ComplexFeature(
            "Adapted auto-price script for new market [Kwack]",
            explanation:
                "With the introduction of the new market system, "
                "the old bazaar auto-price script has been adapted to work with "
                "this new market.\n\nIf you had the official script installed, "
                "you will receive a notification to update; if you installed "
                "it manually, you will need to update the code manually "
                "or restore the example scripts.",
          ),
          "Improved error handling for TSC [Mavri]",
          if (Platform.isIOS) "Added option to manually override themed app icon",
          if (Platform.isAndroid)
            ComplexFeature(
              "Added battery optimization checks for home widget",
              explanation:
                  "A battery optimization check has been added to Tips and the app widget "
                  "installation process to warn the user about battery settings (since "
                  "they might restrict the widget's funcionality).\n\n"
                  "If you already have a home widget installed, this will cause "
                  "the original dialog to be launched the next time you open Torn PDA.",
            ),
          "Chaining browser can now be opened in full-screen mode (disabled by default)",
          ComplexFeature(
            "Added option to remove quick return button when traveling",
            explanation:
                "You can find this in Settings / Advanced Browser Settings / Travel\n\n"
                "Defaults to disabled (return button will show)",
          ),
          "Added app upgrade dialog",
          if (Platform.isAndroid) "Fixed high screen refresh support",
          "Fixed market information in the Items section",
          "Fixed targets backup import dialog",
          "Fixed multiple max buy buttons abroad",
          "Fixed Torn Stats pie chart representation",
        ],
    );

    // v3.5.2 - Build 450 - 13/10/2024
    itemList.add(
      ChangeLogItem()
        ..version = 'Torn PDA v3.5.2'
        ..date = '20 OCT 2024'
        ..features = [
          ComplexFeature(
            "Added option to reverse swipe navigation direction in browser title",
            explanation: "Go to Settings / Advanced Browser Settings\n\nLook for 'Gestures'",
          ),
          ComplexFeature(
            "Added option to open new tabs in the background",
            explanation:
                "Go to Settings / Advanced Browser Settings\n\nLook for 'Tabs'\n\n"
                "By default, when you open a new tab via the 'open in new tab' option, when long-pressing "
                "a link, the browser will change to the newly created tab. If you disable this, the new tab "
                "will be created but you will remain in the current one",
          ),
          ComplexFeature(
            "Added option to open background tab from tabs with a full lock",
            explanation:
                "Go to Settings / Advanced Browser Settings\n\nLook for 'Tab Locks'\n\n"
                'If enabled, a navigation attempt from a tab with a full lock will open a new tab in the background '
                '(the tab will be added but the browser will not switch to it automatically)\n\n'
                "(disabled by default)",
          ),
          if (Platform.isAndroid)
            ComplexFeature(
              "Improved home screen widget functionality",
              explanation:
                  "Go to Settings / Home Screen Widget\n\n"
                  "An additional short layout with not shortcuts has been added\n\n"
                  "You can now choose the behavior when tapping on cooldowns and whether to browse to your own "
                  "items or to your faction's armoury",
            ),
          ComplexFeature(
            "Increased time selection for manual loot notifications",
            explanation:
                "Go to Loot / Time icon (top right)\n\n"
                '8 & 10 minutes options have been added',
          ),
          "Improved backwards navigation in certain sections",
          "Fixed initial load of tabs with a full lock",
          "Fixed energy and nerve bars double click redirects",
        ],
    );

    // v3.5.1 - Build 447 - 28/09/2024
    itemList.add(
      ChangeLogItem()
        ..version = 'Torn PDA v3.5.1'
        ..date = '01 OCT 2024'
        ..features = [
          "Added configurable tap actions for cooldown alerts",
          "Added support for basic HTTP authentication",
          if (Platform.isIOS) "Added icon theme support on iOS 18",
          "Fixed networth and wallet money in Profile [Kwack]",
          "Fixed missing pickpocketing information when sharing scores",
          if (Platform.isIOS) "Fixed status bar theme on iOS",
          "Fixed energy travel expenditure warning triggering when disabled",
          "Improved mouse compatibility",
          "Updated platform and packages",
        ],
    );

    // v3.5.0 - Build 444 - 07/09/2024
    itemList.add(
      ChangeLogItem()
        ..version = 'Torn PDA v3.5.0'
        ..date = '12 SEP 2024'
        ..features = [
          "Browser tabs can now be locked (see Tips)",
          "Browser tabs can now be given a custom name (see Tips)",
          "War targets' stats can now be shared (top gear icon)",
          "Added Scamming crime to Misc tab in Profile",
          "Added faction applications to alerts events filters",
          "Added min/max range to the travel expenditure warning (reset to default)",
          "Increased time selection for manual hospital release notifications",
          "Improved troubleshooting steps for issues with Alerts",
          "Improved browser reload capability when frozen",
          "Fixed browser not returning to full screen after web search",
          "Fixed other reported issues",
        ],
    );

    // v3.4.4 - Build 435 - 20/07/2024
    itemList.add(
      ChangeLogItem()
        ..version = 'Torn PDA v3.4.4'
        ..date = '01 AUG 2024'
        ..features = [
          "Added Travel Agency expenditure warning for bars and cooldowns (can be disabled)",
          "Fixed browser text search in full screen mode",
          "Fixed faction link to medical items for life notification",
        ],
    );

    // v3.4.3 - Build 432 - 03/07/2024
    itemList.add(
      ChangeLogItem()
        ..version = 'Torn PDA v3.4.3'
        ..date = '10 JUL 2024'
        ..features = [
          "Added new automatic alert for full life bar",
          "Foreign stock alerts can now be enabled for the current country only",
          "Added approximate restock time to depleted foreign stocks",
          "Added manual notification for race start (Profile Misc)",
          "Targets can now be sorted by time to hospital release",
          "Added YATA stats estimates to stats dialog",
          "Added bounty claims and referrals to alerts events filters",
          "Added clarification dialog for Torn forum bug posts created from Torn PDA [Kwack]",
          "Fixed downloads for blob files [Kwack]",
          "Fixed retaliation notifications not opening browser when the app is in the background",
          "Fixed delays in foreign stocks uploads to providers",
        ],
    );

    // v3.4.2 - Build 426 - 31/05/2024
    itemList.add(
      ChangeLogItem()
        ..version = 'Torn PDA v3.4.2'
        ..date = '04 JUN 2024'
        ..features = [
          "Added traveling filter in War",
          "Added highlight for user's own OC [Kwack]",
          "Added user's age in words in profiles [Kwack]",
          "Added option to manually report and update Torn Stats' chart",
          "Fixed issues with TSC model",
          "Fixed status color widget margins",
          "Fixed issues when restoring settings from cloud save [Kwack]",
        ],
    );

    // v3.4.1 - Build 415 - 05/05/2024
    itemList.add(
      ChangeLogItem()
        ..version = 'Torn PDA v3.4.1'
        ..date = '15 MAY 2024'
        ..features = [
          "War: added red status filter and notifications for jail and hospital release",
          "Fixed some erroneous values and profits shown in Foreign Stocks",
          "Fixed default launch section dropdown menu",
          "Fixed share dialog in certain devices",
        ],
    );

    // v3.4.0 - Build 412 - 21/04/2024
    itemList.add(
      ChangeLogItem()
        ..version = 'Torn PDA v3.4.0'
        ..date = '26 APR 2024'
        ..features = [
          "Added player status color counter widget in PDA icon and browser (can be disabled)",
          "Added Prometheus as a Foreign Stocks provider with automatic failover",
          "Fixed user backup share with other players",
          "Fixed issues with chat highlight [Kwack]",
          "Fixed issue with pinned war targets",
          if (Platform.isAndroid) "Fixed home widget manual reload button",
          "Fixed theme issues",
        ],
    );

    // v3.3.2 - Build 402 - 06/04/2024
    itemList.add(
      ChangeLogItem()
        ..version = 'Torn PDA v3.3.2'
        ..date = '15 APR 2024'
        ..features = [
          "Added bounty information to targets cards in Chaining (target update is required)",
          "Added colored shadow to status card (can be disabled)",
          "Stock market section: added pull to refresh",
          "Added new tab option when quickly accessing vaults from trades",
          "Fixed Items section filters (item types)",
          "Fixed Company Activity example user script",
          "Fixed mini-profiles not opening in new tab when enabled",
          "Fixed total spied stats count",
          "Fixed other reported issues",
        ],
    );

    // v3.3.1 - Build 394 - 01/04/2024
    itemList.add(
      ChangeLogItem()
        ..version = 'Torn PDA v3.3.1'
        ..date = '04 APR 2024'
        ..features = [
          "Added Torn Exchange sync in the trades widget",
          "Added Forgery crime to Misc tab in Profile",
          "Fixed chat highlight and added custom word list [Kwack]",
          "Added device theme sync (disabled by default)",
          "Adjusted foreign stocks charts timeframe based on number of recent restocks",
          if (Platform.isAndroid) "Browser font size can now be adjusted (Advanced Browser Settings)",
          "Added headers parameters to PDA_httpGet handler [tiksan]",
          "Fixed issues with time calculation",
          "Fixed spies update times",
          "Other several fixes",
        ],
    );

    // v3.3.0 - Build 382 - 18/02/2024
    itemList.add(
      ChangeLogItem()
        ..version = 'Torn PDA v3.3.0'
        ..date = '25 FEB 2024'
        ..features = [
          "Improved user script manager: includes remote fetching, auto update, auto JS file import and fixes [Kwack]",
          "Added private cloud backup and share functionality for specific Torn PDA settings",
          "Added Torn Spies Central information and merged stats dialogs into one",
          "Spies: added option to allow mixed sources, fixed persistence and other issues",
          "War cards can now be pinned (right swipe)",
          "Added option to delay API calls before hitting the API limit (disabled by default)",
          "Downloaded files trigger a share request automatically by default (see Tips for more info)",
          "Added option to enable or disable browser cache (enabled by default)",
          "Added pie option for Torn Stats chart",
          "Added API permission donor option for retaliation alerts",
          "Added Midnight X reviving services",
          "Fixed Awards images",
          "Fixed RW widget update in Profile",
          "Fixed other reported issues",
        ],
    );

    // v3.2.5 - Build 374 - 04/01/2024
    itemList.add(
      ChangeLogItem()
        ..version = 'Torn PDA v3.2.5'
        ..date = '08 JAN 2024'
        ..features = [
          "Improved browser performance and stability",
          "Fixed Company Stock Order example userscript [Kwack]",
          "Fixed energy stacking warning in certain devices",
        ],
    );

    // VERSION 3.2.4
    final v3_2_4 = ChangeLogItem();
    v3_2_4.version = 'Torn PDA v3.2.4';
    v3_2_4.date = '28 DEC 2023';
    const String feat3_2_4_1 = "Added Cracking to Basic Info card in Profile";
    const String feat3_2_4_2 = "Fixed browser crashes in certain devices";
    v3_2_4.features.add(feat3_2_4_1);
    v3_2_4.features.add(feat3_2_4_2);

    // VERSION 3.2.3
    final v3_2_3 = ChangeLogItem();
    v3_2_3.version = 'Torn PDA v3.2.3';
    v3_2_3.date = '20 DEC 2023';
    const String feat3_2_3_1 = "Added deep links and default app explanation in Tips";
    const String feat3_2_3_2 = "Fixed browser download issues on iOS";
    const String feat3_2_3_3 = "Fixed audio channels mixing in Chain Watcher";
    const String feat3_2_3_4 = "Fixed timezone references";
    const String feat3_2_3_5 = "Fixed issues with API model";
    const String feat3_2_3_6 = "Fixed random logouts";
    v3_2_3.features.add(feat3_2_3_1);
    if (Platform.isIOS) v3_2_3.features.add(feat3_2_3_2);
    v3_2_3.features.add(feat3_2_3_3);
    v3_2_3.features.add(feat3_2_3_4);
    v3_2_3.features.add(feat3_2_3_5);
    v3_2_3.features.add(feat3_2_3_6);

    // VERSION 3.2.2
    final v3_2_2 = ChangeLogItem();
    v3_2_2.version = 'Torn PDA v3.2.2';
    v3_2_2.date = '08 DEC 2023';
    String feat3_2_2_1 = Platform.isAndroid
        ? "Improved deep links native support (added info dialog if external browser is used)"
        : "Improved deep links native support";
    const String feat3_2_2_2 = "Adjusted material theme colors";
    const String feat3_2_2_3 = "Fixed NNB widget activation";
    const String feat3_2_2_4 = "Fixed localStorage not resetting when browser cache was cleared";
    const String feat3_2_2_5 = "Fixed random browser crashes reported on iOS";
    v3_2_2.features.add(feat3_2_2_1);
    v3_2_2.features.add(feat3_2_2_2);
    v3_2_2.features.add(feat3_2_2_3);
    v3_2_2.features.add(feat3_2_2_4);
    v3_2_2.features.add(feat3_2_2_5);

    // VERSION 3.2.1
    final v3_2_1 = ChangeLogItem();
    v3_2_1.version = 'Torn PDA v3.2.1';
    v3_2_1.date = '01 DEC 2023';
    const String feat3_2_1_1 =
        "Added Grease Monkey handlers to userscripts (read Disclaimer in userscripts section) - by Kwack";
    const String feat3_2_1_2 = "Added file download support to browser";
    const String feat3_2_1_3 = "Added Material theme support (disabled by default)";
    const String feat3_2_1_4 = "Tapping player name in mini-profiles opens new tab (disabled by default)";
    const String feat3_2_1_5 = "Increased to 10 the max. number of red/blue targets to be skipped while chaining";
    const String feat3_2_1_6 = "Added chain control buttons to main browser tab (single/double tap) while chaining";
    const String feat3_2_1_7 = "Added missing crimes to Basic Info card";
    const String feat3_2_1_8 = "Added additional information to Loot Rangers attack status in certain conditions";
    const String feat3_2_1_9 = "Added local time to War widget in Profile and fixed issue with alarms";
    const String feat3_2_1_10 = "Fixed stakeouts update when more than 10 targets are configured";
    const String feat3_2_1_11 = "Fixed issue when opening the spied stats dialog";
    const String feat3_2_1_12 = "Fixed issue updating new/former faction members in War";
    const String feat3_2_1_13 = "Fixed some shortcuts URLs (need to re-add)";
    const String feat3_2_1_14 = "Fixed time format (12/24h) setting in several sections";
    const String feat3_2_1_15 = "Fixed persistence of setting to only load tabs when used";
    const String feat3_2_1_16 = "Removed unusable inventory filter in Items";
    v3_2_1.features.add(feat3_2_1_1);
    v3_2_1.features.add(feat3_2_1_2);
    v3_2_1.features.add(feat3_2_1_3);
    v3_2_1.features.add(feat3_2_1_4);
    v3_2_1.features.add(feat3_2_1_5);
    v3_2_1.features.add(feat3_2_1_6);
    v3_2_1.features.add(feat3_2_1_7);
    v3_2_1.features.add(feat3_2_1_8);
    v3_2_1.features.add(feat3_2_1_9);
    v3_2_1.features.add(feat3_2_1_10);
    v3_2_1.features.add(feat3_2_1_11);
    v3_2_1.features.add(feat3_2_1_12);
    v3_2_1.features.add(feat3_2_1_13);
    v3_2_1.features.add(feat3_2_1_14);
    v3_2_1.features.add(feat3_2_1_15);
    v3_2_1.features.add(feat3_2_1_16);

    // VERSION 3.2.0
    final v3_2_0 = ChangeLogItem();
    v3_2_0.version = 'Torn PDA v3.2.0';
    v3_2_0.date = '15 NOV 2023';
    const String feat3_2_0_1 =
        "Reconfigured how spies are retrieved (now manually) to speed up loading times of the "
        "Profile Widget, as well as the War and Retalation sections. Make sure to check Tips and Settings for further information.";
    const String feat3_2_0_2 = "Added Chain Watcher alert if API fails under watch";
    const String feat3_2_0_3 = "Fixed chat hide feature";
    const String feat3_2_0_4 = "Fixed chat highlight feature";
    const String feat3_2_0_5 = "Fixed several issues caused by lack of inventory details";
    v3_2_0.features.add(feat3_2_0_1);
    v3_2_0.features.add(feat3_2_0_2);
    v3_2_0.features.add(feat3_2_0_3);
    v3_2_0.features.add(feat3_2_0_4);
    v3_2_0.features.add(feat3_2_0_5);

    // VERSION 3.1.9
    final v3_1_9 = ChangeLogItem();
    v3_1_9.version = 'Torn PDA v3.1.9';
    v3_1_9.date = '30 OCT 2023';
    const String feat3_1_9_1 = "Fixed sections affected by API changes in inventory";
    const String feat3_1_9_2 = "Fixed property vault widget assignments";
    const String feat3_1_9_3 = "Fixed long tap menu in quick profiles";
    const String feat3_1_9_4 = "Fixed War options menu and reviving providers";
    const String feat3_1_9_5 = "Fixed jail widget max score dialog";
    v3_1_9.features.add(feat3_1_9_1);
    v3_1_9.features.add(feat3_1_9_2);
    v3_1_9.features.add(feat3_1_9_3);
    v3_1_9.features.add(feat3_1_9_4);
    v3_1_9.features.add(feat3_1_9_5);

    // VERSION 3.1.8
    final v3_1_8 = ChangeLogItem();
    v3_1_8.version = 'Torn PDA v3.1.8';
    v3_1_8.date = '18 OCT 2023';
    const String feat3_1_8_1 = "Added crimes to Basic Info card in Profile";
    const String feat3_1_8_2 = "Browser tabs can be now positioned below the navigation bar in bottom-bar styles";
    const String feat3_1_8_3 = "Fixed Tips section";
    const String feat3_1_8_4 = "Fixed stock market price dialog";
    const String feat3_1_8_5 = "Fixed stats chart rounding";
    v3_1_8.features.add(feat3_1_8_1);
    v3_1_8.features.add(feat3_1_8_2);
    v3_1_8.features.add(feat3_1_8_3);
    v3_1_8.features.add(feat3_1_8_4);
    v3_1_8.features.add(feat3_1_8_5);

    // VERSION 3.1.7
    final v3_1_7 = ChangeLogItem();
    v3_1_7.version = 'Torn PDA v3.1.7';
    v3_1_7.date = '16 SEP 2023';
    const String feat3_1_7_1 = "Fixed city finder widget";
    const String feat3_1_7_2 = "Fixed recent attacks (incorrectly classified)";
    v3_1_7.features.add(feat3_1_7_1);
    v3_1_7.features.add(feat3_1_7_2);

    // VERSION 3.1.5 + HOTFIX (3.1.6)
    final v3_1_6 = ChangeLogItem();
    v3_1_6.version = 'Torn PDA v3.1.6';
    v3_1_6.date = '15 SEP 2023';
    v3_1_6.hotfixes = ['Blank screen issues'];
    const String feat3_1_6_1 = "Added split screen mode between browser and app";
    const String feat3_1_6_2 = "Browser: long press in title opens shortcuts (default style)";
    const String feat3_1_6_3 = "Browser: the terminal can now be cleared";
    const String feat3_1_6_4 = "Jail widget: added option to disable filters";
    const String feat3_1_6_5 = "Added support for longer Torn Stats API keys";
    const String feat3_1_6_6 = "Fixed double tap in energy and nerve bars";
    const String feat3_1_6_7 = "Fixed issues when adding or updating targets and friends";
    const String feat3_1_6_8 = "Fixed retalation alerts (re-enable if still not working)";
    const String feat3_1_6_9 = "Fixed show oneself and score dialog settings in jail widget";
    const String feat3_1_6_10 = "Fixed JS handlers (get, post, inject) for scripts";
    const String feat3_1_6_11 = "Update packages";
    v3_1_6.features.add(feat3_1_6_1);
    v3_1_6.features.add(feat3_1_6_2);
    v3_1_6.features.add(feat3_1_6_3);
    v3_1_6.features.add(feat3_1_6_4);
    v3_1_6.features.add(feat3_1_6_5);
    v3_1_6.features.add(feat3_1_6_6);
    v3_1_6.features.add(feat3_1_6_7);
    v3_1_6.features.add(feat3_1_6_8);
    v3_1_6.features.add(feat3_1_6_9);
    v3_1_6.features.add(feat3_1_6_10);
    v3_1_6.features.add(feat3_1_6_11);

    // VERSION 3.1.4
    final v3_1_4 = ChangeLogItem();
    v3_1_4.version = 'Torn PDA v3.1.4';
    v3_1_4.date = '28 JUN 2023';
    const String feat3_1_4_1 = "Browser full screen: added gear icon to '...' vertical menu to access further options";
    const String feat3_1_4_2 =
        "Browser full screen: added two extra tabs to exit and reload the "
        "browser directly (both disabled by default)";
    const String feat3_1_4_3 = "Fixed stock market alerts page for users with no shares";
    const String feat3_1_4_4 = "Fixed profile check widget in named URLs";
    const String feat3_1_4_5 = "Fixed widgets and chats not correctly hiding in full screen browser";
    const String feat3_1_4_6 = "Fixed other reported issues";
    v3_1_4.features.add(feat3_1_4_1);
    v3_1_4.features.add(feat3_1_4_2);
    v3_1_4.features.add(feat3_1_4_3);
    v3_1_4.features.add(feat3_1_4_4);
    v3_1_4.features.add(feat3_1_4_5);
    v3_1_4.features.add(feat3_1_4_6);

    // VERSION 3.1.3
    final v3_1_3 = ChangeLogItem();
    v3_1_3.version = 'Torn PDA v3.1.3';
    v3_1_3.date = '22 JUN 2023';
    const String feat3_1_3_1 = "Fixed events duplication in Profile";
    v3_1_3.features.add(feat3_1_3_1);

    // VERSION 3.1.2
    final v3_1_2 = ChangeLogItem();
    v3_1_2.version = 'Torn PDA v3.1.2';
    v3_1_2.date = '20 JUN 2023';
    const String feat3_1_2_1 = "Added triple tap gesture to instantly close a browser tab";
    const String feat3_1_2_2 = "Fixed travel button browser redirection";
    const String feat3_1_2_3 = "Fixed profile pages redirection";
    const String feat3_1_2_4 = "Fixed section routing with back button press";
    v3_1_2.features.add(feat3_1_2_1);
    v3_1_2.features.add(feat3_1_2_2);
    v3_1_2.features.add(feat3_1_2_3);
    v3_1_2.features.add(feat3_1_2_4);

    // VERSION 3.1.1
    final v3_1_1 = ChangeLogItem();
    v3_1_1.version = 'Torn PDA v3.1.1';
    v3_1_1.date = '15 JUN 2023';
    const String feat3_1_1_1 = "Added browser styles (including the former quick browser appearance)";
    const String feat3_1_1_2 =
        "Changed gesture settings in the ellipsis (...) browser button to allow a "
        "faster access to shortcuts (please see Tips)";
    const String feat3_1_1_3 = "Added wallet money to home screen widget (optional)";
    const String feat3_1_1_4 = "Fixed some reported problems with unresponsive browser";
    const String feat3_1_1_5 = "Fixed redirection links in Profile and Loot";
    const String feat3_1_1_6 = "Fixed iOS 14 crashes";
    v3_1_1.features.add(feat3_1_1_1);
    v3_1_1.features.add(feat3_1_1_2);
    if (Platform.isAndroid) v3_1_1.features.add(feat3_1_1_3);
    v3_1_1.features.add(feat3_1_1_4);
    v3_1_1.features.add(feat3_1_1_5);
    if (Platform.isIOS) v3_1_1.features.add(feat3_1_1_6);

    // VERSION 3.1.0
    final v3_1_0 = ChangeLogItem();
    v3_1_0.version = 'Torn PDA v3.1.0';
    v3_1_0.date = '12 JUN 2023';
    const String feat3_1_0_1 = "Added home screen widget (see Tips)";
    const String feat3_1_0_2 = "Browser: complete workflow restructure (faster access and loading)";
    const String feat3_1_0_3 = "Browser: quick browser removed, full screen mode and vertical menus added";
    const String feat3_1_0_4 = "Browser: long-press menu now also adds a shortcut to the target link";
    const String feat3_1_0_5 = "Browser can now be chosen as the default app's launch section";
    const String feat3_1_0_6 = "Added Ranked War information and notifications to Profile page";
    const String feat3_1_0_7 = "Shortcuts page and all related options have been moved to Settings";
    const String feat3_1_0_8 = "Added dual score slider and option to ignore oneself to the Jail widget";
    const String feat3_1_0_9 = "Added company addiction to Profile";
    const String feat3_1_0_10 = "Added API call rate bar widget and warning";
    const String feat3_1_0_11 = "Full member update in War is now faster";
    const String feat3_1_0_12 = "Added competition information to targets and friends details";
    const String feat3_1_0_13 = "Added WTF Revive";
    const String feat3_1_0_14 = "Added other minor requested features and improvements";
    const String feat3_1_0_15 = "Fixed Loot Rangers loot order in certain conditions";
    const String feat3_1_0_16 = "Fixed issues redirecting to attack pages in certain conditions";
    const String feat3_1_0_17 = "Fixed issues when launching the app from a notification";
    const String feat3_1_0_18 = "Fixed pull-to-refresh in short pages";
    if (Platform.isAndroid) v3_1_0.features.add(feat3_1_0_1);
    v3_1_0.features.add(feat3_1_0_2);
    v3_1_0.features.add(feat3_1_0_3);
    v3_1_0.features.add(feat3_1_0_4);
    v3_1_0.features.add(feat3_1_0_5);
    v3_1_0.features.add(feat3_1_0_6);
    v3_1_0.features.add(feat3_1_0_7);
    v3_1_0.features.add(feat3_1_0_8);
    v3_1_0.features.add(feat3_1_0_9);
    v3_1_0.features.add(feat3_1_0_10);
    v3_1_0.features.add(feat3_1_0_11);
    v3_1_0.features.add(feat3_1_0_12);
    v3_1_0.features.add(feat3_1_0_13);
    v3_1_0.features.add(feat3_1_0_14);
    v3_1_0.features.add(feat3_1_0_15);
    v3_1_0.features.add(feat3_1_0_16);
    v3_1_0.features.add(feat3_1_0_17);
    v3_1_0.features.add(feat3_1_0_18);

    // VERSION 3.0.2
    final v3_0_2 = ChangeLogItem();
    v3_0_2.version = 'Torn PDA v3.0.2';
    v3_0_2.date = '25 APR 2023';
    const String feat3_0_2_1 = "Added option to disallow lateral overscroll issues with iOS 16 (see Settings)";
    const String feat3_0_2_2 = "Double tap energy and nerve bars in Torn to access gym and crimes";
    const String feat3_0_2_3 = "Trades can now be filtered out of events alerts";
    const String feat3_0_2_4 = "Updated missing Torn icons";
    const String feat3_0_2_5 = "Fixed issues when requesting spied stats";
    const String feat3_0_2_6 = "Fixed NNB layout margins";
    const String feat3_0_2_7 = "Fixed issues with several dialogs in the browser";
    const String feat3_0_2_8 = "Fixed information shown in Ranked Wars cards";
    const String feat3_0_2_9 = "Fixed rendering issues when sorting items";
    if (Platform.isIOS) v3_0_2.features.add(feat3_0_2_1);
    v3_0_2.features.add(feat3_0_2_2);
    v3_0_2.features.add(feat3_0_2_3);
    v3_0_2.features.add(feat3_0_2_4);
    v3_0_2.features.add(feat3_0_2_5);
    v3_0_2.features.add(feat3_0_2_6);
    v3_0_2.features.add(feat3_0_2_7);
    v3_0_2.features.add(feat3_0_2_8);
    v3_0_2.features.add(feat3_0_2_9);

    // VERSION 3.0.1
    final v3_0_1 = ChangeLogItem();
    v3_0_1.version = 'Torn PDA v3.0.1';
    v3_0_1.date = '01 APR 2023';
    v3_0_1.hotfixes = ["Issues with hidden foreign stocks and stakeouts"];
    const String feat3_0_1_1 = "Added stakeouts section";
    const String feat3_0_1_2 = "Added native Torn authentication (see Settings)";
    const String feat3_0_1_3 = "Added alerts for medical and booster cooldowns";
    const String feat3_0_1_4 = "Added Loot Rangers attack information, alerts and notifications";
    const String feat3_0_1_5 = "Added quick favorites menu in the browser tab bar";
    const String feat3_0_1_6 = "Added natural nerve information to OC planning";
    const String feat3_0_1_7 = "Foreign stocks can now be hidden (right swipe)";
    const String feat3_0_1_8 = "Players can now be added to several lists from their profile widget";
    const String feat3_0_1_9 = "Ranked Wars sorting and own faction identification has been improved";
    const String feat3_0_1_10 = "Targets can now be sorted by note";
    const String feat3_0_1_11 = "Moved reviving services to Settings and added HeLa Revive";
    const String feat3_0_1_12 = "Simplified the 'max' button behavior when buying items abroad";
    const String feat3_0_1_13 = "Fixed dark theme sync with Torn";
    const String feat3_0_1_14 = "Fixed target level calculation in recent attacks";
    const String feat3_0_1_15 = "Fixed other reported issues";
    v3_0_1.features.add(feat3_0_1_1);
    v3_0_1.features.add(feat3_0_1_2);
    v3_0_1.features.add(feat3_0_1_3);
    v3_0_1.features.add(feat3_0_1_4);
    v3_0_1.features.add(feat3_0_1_5);
    v3_0_1.features.add(feat3_0_1_6);
    v3_0_1.features.add(feat3_0_1_7);
    v3_0_1.features.add(feat3_0_1_8);
    v3_0_1.features.add(feat3_0_1_9);
    v3_0_1.features.add(feat3_0_1_10);
    v3_0_1.features.add(feat3_0_1_11);
    v3_0_1.features.add(feat3_0_1_11);
    v3_0_1.features.add(feat3_0_1_12);
    v3_0_1.features.add(feat3_0_1_13);
    v3_0_1.features.add(feat3_0_1_14);
    v3_0_1.features.add(feat3_0_1_15);

    // VERSION 2.9.6
    final v2_9_6 = ChangeLogItem();
    v2_9_6.version = 'Torn PDA v2.9.6';
    v2_9_6.date = '20 FEB 2023';
    const String feat2_9_6_1 = "Fixed bounties filter";
    const String feat2_9_6_2 = "Improved Trades widget activation";
    const String feat2_9_6_3 = "Added deep links compatibility for Chrome href links (see Tips)";
    v2_9_6.features.add(feat2_9_6_1);
    v2_9_6.features.add(feat2_9_6_2);
    v2_9_6.features.add(feat2_9_6_3);

    // VERSION 2.9.5
    final v2_9_5 = ChangeLogItem();
    v2_9_5.version = 'Torn PDA v2.9.5';
    v2_9_5.date = '01 FEB 2023';
    v2_9_5.hotfixes = ["Crashes in some iOS devices when launching the browser"];
    const String feat2_9_5_1 = "Added theme synchronization between app and web (can be disabled)";
    const String feat2_9_5_2 =
        "User scripts' injection time can now be selected. NOTE: this might be "
        "a breaking change for some scripts, that will require to be adapted. It is also recommended to restore "
        "the default script examples. Please read the documentation (in the user scripts section) for more information.";
    const String feat2_9_5_3 = "Added option to open tab in external browser (URL options dialog)";
    String feat2_9_5_4 = "";
    if (Platform.isAndroid) feat2_9_5_4 = "Fixed website Google login";
    if (Platform.isIOS) feat2_9_5_4 = "Fixed alternative website login";
    const String feat2_9_5_5 = "Fixed discreet notifications option (Settings) missing on iOS";
    const String feat2_9_5_6 = "Fixed log copy to clipboard";
    const String feat2_9_5_7 = "Fixed issue with missing shortcuts";
    const String feat2_9_5_8 = "Increased timeout with YATA to improve communication";
    const String feat2_9_5_9 = "Removed Torn Trader (service discontinued)";
    v2_9_5.features.add(feat2_9_5_1);
    v2_9_5.features.add(feat2_9_5_2);
    v2_9_5.features.add(feat2_9_5_3);
    v2_9_5.features.add(feat2_9_5_4);
    if (Platform.isIOS) v2_9_5.features.add(feat2_9_5_5);
    v2_9_5.features.add(feat2_9_5_6);
    v2_9_5.features.add(feat2_9_5_7);
    v2_9_5.features.add(feat2_9_5_8);
    v2_9_5.features.add(feat2_9_5_9);

    // VERSION 2.9.3
    final v2_9_3 = ChangeLogItem();
    v2_9_3.version = 'Torn PDA v2.9.3';
    v2_9_3.date = '15 NOV 2022';
    const String feat2_9_3_1 = "Targets can now be sorted by fair fight and last online timestamp";
    const String feat2_9_3_2 = "Fixed targets colors and sorting after importing from YATA";
    const String feat2_9_3_3 = "Fixed crashes when closing the quick browser in some devices";
    const String feat2_9_3_4 = "Fixed persistence issue when disabling user scripts";
    const String feat2_9_3_5 = "Fixed missing honor images";
    const String feat2_9_3_6 = "Fixed incorrect medical cooldown icon";
    const String feat2_9_3_7 = "Fixed other reported issues";
    v2_9_3.features.add(feat2_9_3_1);
    v2_9_3.features.add(feat2_9_3_2);
    v2_9_3.features.add(feat2_9_3_3);
    v2_9_3.features.add(feat2_9_3_4);
    v2_9_3.features.add(feat2_9_3_5);
    v2_9_3.features.add(feat2_9_3_6);
    v2_9_3.features.add(feat2_9_3_7);

    // VERSION 2.9.2
    final v2_9_2 = ChangeLogItem();
    v2_9_2.version = 'Torn PDA v2.9.2';
    v2_9_2.date = '05 NOV 2022';
    const String feat2_9_2_1 = "Added discreet option for alerts and notifications";
    const String feat2_9_2_2 = "War: added option to filter out traveling targets";
    const String feat2_9_2_3 = "Fixed browser refresh rate";
    const String feat2_9_2_4 = "Fixed some API parsing issues";
    const String feat2_9_2_5 = "Fixed incorrect header icons";
    const String feat2_9_2_6 = "Fixed profile details widget";
    const String feat2_9_2_7 = "Fixed retals section issues in landscape orientation";
    const String feat2_9_2_8 = "Fixed bazaar widget";
    v2_9_2.features.add(feat2_9_2_1);
    v2_9_2.features.add(feat2_9_2_2);
    v2_9_2.features.add(feat2_9_2_3);
    v2_9_2.features.add(feat2_9_2_4);
    v2_9_2.features.add(feat2_9_2_5);
    v2_9_2.features.add(feat2_9_2_6);
    v2_9_2.features.add(feat2_9_2_7);
    v2_9_2.features.add(feat2_9_2_8);

    // VERSION 2.9.1
    final v2_9_1 = ChangeLogItem();
    v2_9_1.version = 'Torn PDA v2.9.1';
    v2_9_1.date = '20 OCT 2022';
    const String feat2_9_1_1 = "Fixed steadfast widget";
    const String feat2_9_1_2 = "Fixed recent attacks sorting";
    const String feat2_9_1_3 = "Fixed issues reported with tabs";
    const String feat2_9_1_4 = "Fixed frame rate issues in certain devices";
    v2_9_1.features.add(feat2_9_1_1);
    v2_9_1.features.add(feat2_9_1_2);
    v2_9_1.features.add(feat2_9_1_3);
    v2_9_1.features.add(feat2_9_1_4);

    // VERSION 2.9.0
    final v2_9_0 = ChangeLogItem();
    v2_9_0.version = 'Torn PDA v2.9.0';
    v2_9_0.date = '04 OCT 2022';
    const String feat2_9_0_1 = "Alerts: added retaliation alerts";
    const String feat2_9_0_2 = "Chaining: added retaliation section";
    const String feat2_9_0_3 = "Fixed several reported issues";
    v2_9_0.features.add(feat2_9_0_1);
    v2_9_0.features.add(feat2_9_0_2);
    v2_9_0.features.add(feat2_9_0_3);

    // VERSION 2.8.9
    final v2_8_9 = ChangeLogItem();
    v2_8_9.version = 'Torn PDA v2.8.9';
    v2_8_9.date = '07 AUG 2022';
    const String feat2_8_9_1 =
        "Browser tabs now only initialise on first use (performance improvement, can be disabled)";
    const String feat2_8_9_2 = "Improved browser stability when using tabs in some devices";
    const String feat2_8_9_3 = "Added Hospital Filters example userscripts (by Kwack_Kwack)";
    const String feat2_8_9_4 = "Fixed targets export to YATA when using an alternative API key";
    v2_8_9.features.add(feat2_8_9_1);
    v2_8_9.features.add(feat2_8_9_2);
    v2_8_9.features.add(feat2_8_9_3);
    v2_8_9.features.add(feat2_8_9_4);

    // VERSION 2.8.8
    final v2_8_8 = ChangeLogItem();
    v2_8_8.version = 'Torn PDA v2.8.8';
    v2_8_8.date = '10 JUL 2022';
    const String feat2_8_8_1 = "Items: fixed section loading";
    const String feat2_8_8_2 = "Items: correctly accounts for items in the display cabinet";
    const String feat2_8_8_3 = "Browser: fixed external browser option in web contextual menu";
    const String feat2_8_8_4 = "Browser: fixed occasional freezes in some devices";
    v2_8_8.features.add(feat2_8_8_1);
    v2_8_8.features.add(feat2_8_8_2);
    v2_8_8.features.add(feat2_8_8_3);
    v2_8_8.features.add(feat2_8_8_4);

    // VERSION 2.8.7 (over 2.8.6)
    final v2_8_7 = ChangeLogItem();
    v2_8_7.version = 'Torn PDA v2.8.7';
    v2_8_7.date = '03 JUL 2022';
    v2_8_7.hotfixes = ["Hotfix 2 for jail widget issues in some devices"];
    const String feat2_8_7_1 = "Fixed user stale check and alerts persistence";
    v2_8_7.features.add(feat2_8_7_1);

    // VERSION 2.8.4 (over 2.8.3)
    final v2_8_4 = ChangeLogItem();
    v2_8_4.version = 'Torn PDA v2.8.4';
    v2_8_4.date = '18 JUN 2022';
    v2_8_4.hotfixes = ["User scripts not loading at start"];
    const String feat2_8_4_1 = "Items: fixed owned items filtering";
    const String feat2_8_4_2 = "Browser: improved stability issues in some devices";
    v2_8_4.features.add(feat2_8_4_1);
    v2_8_4.features.add(feat2_8_4_2);

    // VERSION 2.8.2 (over v2.8.1)
    final v2_8_2 = ChangeLogItem();
    v2_8_2.version = 'Torn PDA v2.8.2';
    v2_8_2.date = '06 JUN 2022';
    v2_8_2.hotfixes = ["War targets' data persistence"];
    const String feat2_8_2_1 = "Browser: added Bounties filter widget";
    const String feat2_8_2_2 = "War: targets in a different country can now be filtered out";
    const String feat2_8_2_3 = "War: red (not-okay) targets can now be filtered out";
    const String feat2_8_2_4 = "War: factions can now be added from the Ranked Wars list";
    const String feat2_8_2_5 = "War: added persistence to filters";
    const String feat2_8_2_6 = "Fixed targets hospitalized in another country not showing as abroad";
    const String feat2_8_2_7 = "Fixed issue when sorting war targets by life";
    v2_8_2.features.add(feat2_8_2_1);
    v2_8_2.features.add(feat2_8_2_2);
    v2_8_2.features.add(feat2_8_2_3);
    v2_8_2.features.add(feat2_8_2_4);
    v2_8_2.features.add(feat2_8_2_5);
    v2_8_2.features.add(feat2_8_2_6);
    v2_8_2.features.add(feat2_8_2_7);

    // VERSION 2.8.0
    final v2_8_0 = ChangeLogItem();
    v2_8_0.version = 'Torn PDA v2.8.0';
    v2_8_0.date = '22 MAY 2022';
    const String feat2_8_0_1 = "Added NPC Loot automatic alerts";
    const String feat2_8_0_2 = "Quick items: divided faction refills in energy and nerve (need to be re-added)";
    const String feat2_8_0_3 =
        "Browser: Player Profile now includes Bazaar information (if net worth checks are enabled)";
    const String feat2_8_0_4 =
        "Userscripts: added handler to evaluate javascript code passed to the app "
        "(advanced - more details in the userscripts section)";
    const String feat2_8_0_5 = "Removed TornCAT Player Filter from default userscripts (discontinued by its developer)";
    v2_8_0.features.add(feat2_8_0_1);
    v2_8_0.features.add(feat2_8_0_2);
    v2_8_0.features.add(feat2_8_0_3);
    v2_8_0.features.add(feat2_8_0_4);
    v2_8_0.features.add(feat2_8_0_5);

    // VERSION 2.7.0 && 2.7.1 && 2.7.2 due to hotfix
    final v2_7_0 = ChangeLogItem();
    if (Platform.isAndroid) v2_7_0.hotfixes = ["Hotfix 2 for stability issues still reported after release of v2.7.1"];
    v2_7_0.version = 'Torn PDA v2.7.2';
    v2_7_0.date = '25 APR 2022';
    const String feat2_7_0_1 = "Browser: added quick items widget in faction armoury";
    const String feat2_7_0_2 = "Chaining: the browser now opens as a tab and incorporates all widgets";
    const String feat2_7_0_3 = "Chaining: fallen and fedded players are now hidden";
    const String feat2_7_0_4 = "War: added quick target filter for online status";
    const String feat2_7_0_5 = "Profile: added TornStats chart in the Basic Info card (can be disabled)";
    const String feat2_7_0_6 = "Alerts: increased time options for refills";
    const String feat2_7_0_7 = "Travel: foreign stock cards now include bars and cooldown analysis";
    const String feat2_7_0_8 = "Travel: added -/+ buttons to items capacity for easier selection";
    const String feat2_7_0_9 = "Added seconds to TCT clock (can be disabled)";
    const String feat2_7_0_10 = "Items can now also be filtered by owned/not owned";
    const String feat2_7_0_11 = "Trades: fixed connection with Torn Trader";
    const String feat2_7_0_12 = "Fixed white flash when using browser with dark themes";
    const String feat2_7_0_13 = "Fixed issues with war targets cards and total stats calculation";
    const String feat2_7_0_14 = "Fixed several other minor reported issues";
    v2_7_0.features.add(feat2_7_0_1);
    v2_7_0.features.add(feat2_7_0_2);
    v2_7_0.features.add(feat2_7_0_3);
    v2_7_0.features.add(feat2_7_0_4);
    v2_7_0.features.add(feat2_7_0_5);
    v2_7_0.features.add(feat2_7_0_6);
    v2_7_0.features.add(feat2_7_0_7);
    v2_7_0.features.add(feat2_7_0_8);
    v2_7_0.features.add(feat2_7_0_9);
    v2_7_0.features.add(feat2_7_0_10);
    v2_7_0.features.add(feat2_7_0_11);
    v2_7_0.features.add(feat2_7_0_12);
    v2_7_0.features.add(feat2_7_0_13);
    v2_7_0.features.add(feat2_7_0_14);

    // VERSION 2.6.7
    final v2_6_7 = ChangeLogItem();
    v2_6_7.version = 'Torn PDA v2.6.7';
    v2_6_7.date = '12 MAR 2022';
    const String feat2_6_7_1 = "Added points' market value in the networth card";
    const String feat2_6_7_2 = "Browser scale can now be changed (browser bar options)";
    const String feat2_6_7_3 = "Browser now accepts pinch gestures for zoom (disabled by default)";
    const String feat2_6_7_4 = "Fixed donator status in the misc card";
    const String feat2_6_7_5 = "Fixed webview background transparency";
    v2_6_7.features.add(feat2_6_7_1);
    if (Platform.isAndroid) v2_6_7.features.add(feat2_6_7_2);
    if (Platform.isIOS) v2_6_7.features.add(feat2_6_7_3);
    v2_6_7.features.add(feat2_6_7_4);
    v2_6_7.features.add(feat2_6_7_5);

    // VERSION 2.6.6
    final v2_6_6 = ChangeLogItem();
    v2_6_6.version = 'Torn PDA v2.6.6';
    v2_6_6.date = '28 FEB 2022';
    const String feat2_6_6_1 = "Added a darker and spookier theme";
    const String feat2_6_6_2 = "War targets can now be sorted by last online time";
    const String feat2_6_6_3 = "Added icons and misc info for donator and subscriber status";
    const String feat2_6_6_4 = "Fixed energy cans comparison with targets";
    const String feat2_6_6_5 = "Fixed the Sports Shop shortcut";
    v2_6_6.features.add(feat2_6_6_1);
    v2_6_6.features.add(feat2_6_6_2);
    v2_6_6.features.add(feat2_6_6_3);
    v2_6_6.features.add(feat2_6_6_4);
    v2_6_6.features.add(feat2_6_6_5);

    // VERSION 2.6.5
    final v2_6_5 = ChangeLogItem();
    v2_6_5.version = 'Torn PDA v2.6.5';
    v2_6_5.date = '❤ 14 FEB 2022 ❤';
    const String feat2_6_5_1 = "Loadouts can now be activated from the quick items widget";
    const String feat2_6_5_2 = "Settings: added support for alternative API keys for YATA and Torn Stats";
    const String feat2_6_5_3 = "Chaining: targets can now be added or removed from user profiles in Torn";
    const String feat2_6_5_4 = "Items: total owned value is now shown and sortable";
    const String feat2_6_5_5 = "Shortcuts: increased allowable name length (helpful if using a small font)";
    const String feat2_6_5_6 = "War: fixed hidden targets' dialog scroll";
    const String feat2_6_5_7 = "Bazaar: fixed auto price script";
    const String feat2_6_5_8 = "Browser: fixed browsing to custom URLs with mixed letter case";
    const String feat2_6_5_9 = "Browser: saving an image to the library should no longer crash the app";
    v2_6_5.features.add(feat2_6_5_1);
    v2_6_5.features.add(feat2_6_5_2);
    v2_6_5.features.add(feat2_6_5_3);
    v2_6_5.features.add(feat2_6_5_4);
    v2_6_5.features.add(feat2_6_5_5);
    v2_6_5.features.add(feat2_6_5_6);
    v2_6_5.features.add(feat2_6_5_7);
    v2_6_5.features.add(feat2_6_5_8);
    if (Platform.isIOS) v2_6_5.features.add(feat2_6_5_9);

    // VERSION 2.6.4
    final v2_6_4 = ChangeLogItem();
    v2_6_4.version = 'Torn PDA v2.6.4';
    v2_6_4.date = '16 JAN 2022';
    const String feat2_6_4_1 = "Stock market: added direct access to the stock market in Torn";
    const String feat2_6_4_2 = "Shortcuts: updated Bookies link (needs to be readded)";
    const String feat2_6_4_3 = "Userscripts: added JavaScript API to allow cross-origin http requests [by Knoxby]";
    const String feat2_6_4_4 = "War: reviving services are now accessible in the War page (Settings)";
    const String feat2_6_4_5 = "Items: fixed owned items not correctly filtering on launch";
    const String feat2_6_4_6 = "Quick items: fixed incorrect inventory quantities on launch";
    const String feat2_6_4_7 = "Spies: fixed some Torn Stats spied stats not showing for some players";
    const String feat2_6_4_8 = "Browser: fixed custom URL browsing";
    v2_6_4.features.add(feat2_6_4_1);
    v2_6_4.features.add(feat2_6_4_2);
    v2_6_4.features.add(feat2_6_4_3);
    v2_6_4.features.add(feat2_6_4_4);
    v2_6_4.features.add(feat2_6_4_5);
    v2_6_4.features.add(feat2_6_4_6);
    v2_6_4.features.add(feat2_6_4_7);
    v2_6_4.features.add(feat2_6_4_8);

    // VERSION 2.6.3
    final v2_6_3 = ChangeLogItem();
    v2_6_3.version = 'Torn PDA v2.6.3';
    v2_6_3.date = '01 JAN 2022';
    const String feat2_6_3_1 = "Added Ranked Wars section (Chaining - Wars)";
    const String feat2_6_3_2 = "Added steadfast information to the gym";
    const String feat2_6_3_3 = "Added status icons for banks, vault and loan (filter icons in Profile options)";
    const String feat2_6_3_4 =
        "You can now switch between YATA and Torn Stats as your source of spied stats (Settings)";
    const String feat2_6_3_5 = "Quick items and crimes can now also be configured from the quick browser";
    const String feat2_6_3_6 = "Fixed several reported issues";
    v2_6_3.features.add(feat2_6_3_1);
    v2_6_3.features.add(feat2_6_3_2);
    v2_6_3.features.add(feat2_6_3_3);
    v2_6_3.features.add(feat2_6_3_4);
    v2_6_3.features.add(feat2_6_3_5);
    v2_6_3.features.add(feat2_6_3_6);

    // VERSION 2.6.2
    final v2_6_2 = ChangeLogItem();
    v2_6_2.version = 'Torn PDA v2.6.2';
    v2_6_2.date = '25 DEC 2021';
    const String feat2_6_2_1 = "New section: Items";
    const String feat2_6_2_2 = "Added cans to estimated stats (needs war targets update)";
    v2_6_2.features.add(feat2_6_2_1);
    v2_6_2.features.add(feat2_6_2_2);

    // VERSION 2.6.1
    final v2_6_1 = ChangeLogItem();
    v2_6_1.version = 'Torn PDA v2.6.1';
    v2_6_1.date = '04 DEC 2021';
    const String feat2_6_1_1 =
        "Estimated stats now include xanax, refill, enhancer and SSL details (profiles and war targets)";
    const String feat2_6_1_2 =
        "Chaining: you can now optionally show empty notes (color reminder) when attacking a target "
        "(disabled by default)";
    const String feat2_6_1_3 = "Chaining: the faction assist requests now also sends extended information and stats";
    const String feat2_6_1_4 = "Browser: long-pressing a link in Torn will open a contextual menu with options";
    const String feat2_6_1_5 =
        "Browser: long-pressing a link in Torn will open a contextual menu with options (interferes "
        "with link preview, consider disabling it)";
    const String feat2_6_1_6 =
        "Browser: restore the previous browsing session, including browser type and active tab, "
        "by long-pressing the T menu floating icon in the Profile section";
    const String feat2_6_1_7 = "Browser: you can now choose the color of the tabs hide bar";
    const String feat2_6_1_8 = "Profile: properly separated jail from hospital manual notifications";
    const String feat2_6_1_9 = "Fixed incorrect spied stats total and dexterity comparison";
    const String feat2_6_1_10 = "Fixed life sorting for war targets";
    const String feat2_6_1_11 = "Fixed city items being incorrectly identified";
    const String feat2_6_1_12 = "Fixed mini profiles not properly redirecting in some devices";
    const String feat2_6_1_13 = "Fixed links in images not working properly";
    const String feat2_6_1_14 = "Fixed employee activity script";
    const String feat2_6_1_15 = "Fixed other UI issues";
    v2_6_1.features.add(feat2_6_1_1);
    v2_6_1.features.add(feat2_6_1_2);
    v2_6_1.features.add(feat2_6_1_3);
    if (Platform.isAndroid) v2_6_1.features.add(feat2_6_1_4);
    if (Platform.isIOS) v2_6_1.features.add(feat2_6_1_5);
    v2_6_1.features.add(feat2_6_1_6);
    v2_6_1.features.add(feat2_6_1_7);
    v2_6_1.features.add(feat2_6_1_8);
    v2_6_1.features.add(feat2_6_1_9);
    v2_6_1.features.add(feat2_6_1_10);
    v2_6_1.features.add(feat2_6_1_11);
    v2_6_1.features.add(feat2_6_1_12);
    v2_6_1.features.add(feat2_6_1_13);
    v2_6_1.features.add(feat2_6_1_14);
    v2_6_1.features.add(feat2_6_1_15);

    // VERSION 2.6.0
    final v2_6_0 = ChangeLogItem();
    v2_6_0.version = 'Torn PDA v2.6.0';
    v2_6_0.date = '08 NOV 2021';
    const String feat2_6_0_1 = "Chaining: added War section";
    const String feat2_6_0_2 =
        "Chaining: you can now send attack assistance notifications to your faction mates using "
        "Torn PDA (see Tips section - Faction Communication)";
    const String feat2_6_0_3 = "Chaining: you can now sort targets by life";
    const String feat2_6_0_4 = "Chaining: added option to skip first target as well (disabled by default)";
    const String feat2_6_0_5 =
        "Chaining: the tap area in cards to start an attack has been reduced to the gun sight icon "
        "and target name, to avoid conflicts with other icons";
    const String feat2_6_0_6 = "Chain widget: added Panic Mode";
    const String feat2_6_0_7 = "Chain widget: you can now choose the alert activation triggers";
    const String feat2_6_0_8 = "Alerts (refills): you can now choose the notification time";
    const String feat2_6_0_9 = "Alerts (stock market): added overall value and profit information";
    const String feat2_6_0_10 = "Alerts (stock market): alerts can now be based on gain/loss percentages";
    const String feat2_6_0_11 = "Friendly factions can now also be added using members' IDs";
    const String feat2_6_0_12 = "Fixed respect and fair fight not being properly recorded in some cases";
    const String feat2_6_0_13 = "Fixed chaining cooldown counter";
    v2_6_0.features.add(feat2_6_0_1);
    v2_6_0.features.add(feat2_6_0_2);
    v2_6_0.features.add(feat2_6_0_3);
    v2_6_0.features.add(feat2_6_0_4);
    v2_6_0.features.add(feat2_6_0_5);
    v2_6_0.features.add(feat2_6_0_6);
    v2_6_0.features.add(feat2_6_0_7);
    v2_6_0.features.add(feat2_6_0_8);
    v2_6_0.features.add(feat2_6_0_9);
    v2_6_0.features.add(feat2_6_0_10);
    v2_6_0.features.add(feat2_6_0_11);
    v2_6_0.features.add(feat2_6_0_12);
    v2_6_0.features.add(feat2_6_0_13);

    // VERSION 2.5.3
    final v2_5_3 = ChangeLogItem();
    v2_5_3.version = 'Torn PDA v2.5.3';
    v2_5_3.date = '01 OCT 2021';
    const String feat2_5_3_1 = "Fixed travel max-buy button";
    const String feat2_5_3_2 = "Fixed UI issues";
    v2_5_3.features.add(feat2_5_3_1);
    v2_5_3.features.add(feat2_5_3_2);

    // VERSION 2.5.2
    final v2_5_2 = ChangeLogItem();
    v2_5_2.version = 'Torn PDA v2.5.2';
    v2_5_2.date = '19 SEP 2021';
    const String feat2_5_2_1 = "Added jail widget with quick bail/bust and filters";
    const String feat2_5_2_2 = "Added app deep links (see Tips section)";
    const String feat2_5_2_3 = "Added Reading Book icon";
    const String feat2_5_2_4 = "Added return time information when traveling";
    const String feat2_5_2_5 = "Added showcase on first tab use";
    const String feat2_5_2_6 = "Added energy alerts for hunting";
    const String feat2_5_2_7 = "Fixed some quick crimes (please remove/add the crime again if you were affected)";
    const String feat2_5_2_8 = "Fixed forum history navigation";
    const String feat2_5_2_9 = "Fixed user profile widget";
    const String feat2_5_2_10 = "Fixed reported issues with tabs";
    const String feat2_5_2_11 = "Fixed reported UI issues";
    v2_5_2.features.add(feat2_5_2_1);
    v2_5_2.features.add(feat2_5_2_2);
    v2_5_2.features.add(feat2_5_2_3);
    v2_5_2.features.add(feat2_5_2_4);
    v2_5_2.features.add(feat2_5_2_5);
    v2_5_2.features.add(feat2_5_2_6);
    v2_5_2.features.add(feat2_5_2_7);
    if (Platform.isIOS) v2_5_2.features.add(feat2_5_2_8);
    if (Platform.isIOS) v2_5_2.features.add(feat2_5_2_9);
    v2_5_2.features.add(feat2_5_2_10);
    v2_5_2.features.add(feat2_5_2_11);

    // VERSION 2.5.1
    final v2_5_1 = ChangeLogItem();
    v2_5_1.version = 'Torn PDA v2.5.1';
    v2_5_1.date = '25 AUG 2021';
    const String feat2_5_1_1 = "Fixed some browsing issues when not using tabs in the quick browser";
    const String feat2_5_1_2 = "Fixed browsing history not working properly after visiting certain pages";
    v2_5_1.features.add(feat2_5_1_1);
    v2_5_1.features.add(feat2_5_1_2);

    // VERSION 2.5.0
    final v2_5_0 = ChangeLogItem();
    v2_5_0.version = 'Torn PDA v2.5.0';
    v2_5_0.date = '20 AUG 2021';
    const String feat2_5_0_1 = "Browser: added tabs (visit the Tips section for more information)";
    const String feat2_5_0_2 = "Browser: added pull to refresh to the main browser (disabled by default)";
    const String feat2_5_0_3 = "Profile: added section header with main icons and wallet information";
    const String feat2_5_0_4 = "Profile: added pull to refresh in the Profile section";
    const String feat2_5_0_5 = "Profile: added more detail to bazaar information";
    const String feat2_5_0_6 = "Scripts: added Company Activity and fixed Racing Presets";
    const String feat2_5_0_7 = "Chaining: removed Torn Attack Central (service discontinued)";
    const String feat2_5_0_8 = "Fixed some userscripts with wildcards not correctly activating";
    const String feat2_5_0_9 = "Fixed vault widget's loading time";
    const String feat2_5_0_10 = "Fixed UI issues reported";
    v2_5_0.features.add(feat2_5_0_1);
    v2_5_0.features.add(feat2_5_0_2);
    v2_5_0.features.add(feat2_5_0_3);
    v2_5_0.features.add(feat2_5_0_4);
    v2_5_0.features.add(feat2_5_0_5);
    v2_5_0.features.add(feat2_5_0_6);
    v2_5_0.features.add(feat2_5_0_7);
    v2_5_0.features.add(feat2_5_0_8);
    v2_5_0.features.add(feat2_5_0_9);
    v2_5_0.features.add(feat2_5_0_10);

    // VERSION 2.4.3
    final v2_4_3 = ChangeLogItem();
    v2_4_3.version = 'Torn PDA v2.4.3';
    v2_4_3.date = '05 AUG 2021';
    const String feat2_4_3_1 =
        "You can now optionally access the Stock Market section from the main menu (disabled by default)";
    const String feat2_4_3_2 = "Added display cabinet items to the inventory count shown in the foreign stocks page";
    const String feat2_4_3_3 =
        "Unedited example user scripts will now update automatically as necessary with each app update";
    const String feat2_4_3_4 = "Fixed disabled user scripts reactivating when app is launched";
    const String feat2_4_3_5 = "Fixed total bazaar value shown in the Profile section";
    const String feat2_4_3_6 = "Fixed other reported UI issues";
    v2_4_3.features.add(feat2_4_3_1);
    v2_4_3.features.add(feat2_4_3_2);
    v2_4_3.features.add(feat2_4_3_3);
    v2_4_3.features.add(feat2_4_3_4);
    v2_4_3.features.add(feat2_4_3_5);
    v2_4_3.features.add(feat2_4_3_6);

    // VERSION 2.4.2
    final v2_4_2 = ChangeLogItem();
    v2_4_2.version = 'Torn PDA v2.4.2';
    v2_4_2.date = '28 JUL 2021';
    const String feat2_4_2_1 = "Profile: added total bazaar value information";
    const String feat2_4_2_2 = "Travel: you can now filter foreign stocks by inventory quantity";
    const String feat2_4_2_3 = "Travel: MAX buy button can now also be used to buy additional items above the limit";
    const String feat2_4_2_4 = "Travel: added custom (seat belt) sound for travel notifications";
    const String feat2_4_2_5 = "Travel: added depletion rate information to foreign stocks";
    const String feat2_4_2_6 =
        "Browser: you can now set the energy threshold to trigger the stacking warning when visiting the gym";
    const String feat2_4_2_7 = "Browser: added terminal window for developers";
    const String feat2_4_2_8 = "Fixed an issue preventing some userscripts from working if using wildcards in the URL";
    const String feat2_4_2_9 = "Fixed other reported UI issues";
    const String feat2_4_2_10 =
        "Note: TAC is now deactivated by default and will be removed soon, save any pending target!";
    v2_4_2.features.add(feat2_4_2_1);
    v2_4_2.features.add(feat2_4_2_2);
    v2_4_2.features.add(feat2_4_2_3);
    v2_4_2.features.add(feat2_4_2_4);
    v2_4_2.features.add(feat2_4_2_5);
    v2_4_2.features.add(feat2_4_2_6);
    v2_4_2.features.add(feat2_4_2_7);
    v2_4_2.features.add(feat2_4_2_8);
    v2_4_2.features.add(feat2_4_2_9);
    v2_4_2.features.add(feat2_4_2_10);

    // VERSION 2.4.1
    final v2_4_1 = ChangeLogItem();
    v2_4_1.version = 'Torn PDA v2.4.1';
    v2_4_1.date = '10 JUL 2021';
    const String feat2_4_1_1 = "Fixed chat hiding and highlighting";
    v2_4_1.features.add(feat2_4_1_1);

    // VERSION 2.4.0
    final v2_4_0 = ChangeLogItem();
    v2_4_0.version = 'Torn PDA v2.4.0';
    v2_4_0.date = '05 JUL 2021';
    const String feat2_4_0_1 = "Added alerts for stock exchange price gain/loss";
    const String feat2_4_0_2 = "Added Arson Warehouse support in the Trade Calculator";
    const String feat2_4_0_3 = "Loot: added Tiny";
    const String feat2_4_0_4 = "Loot: click the NPC's portrait to visit the profile";
    const String feat2_4_0_5 = "Profile: you can now choose which section to visit when tapping the life bar";
    const String feat2_4_0_6 = "Profile: you can now edit active shortcuts (left swipe)";
    const String feat2_4_0_7 = "Profile: added caution message if visiting the gym while stacking";
    const String feat2_4_0_8 =
        "Chaining: chain watcher can now be seen anywhere in the app, also added improvements in timings and local notifications";
    const String feat2_4_0_9 = "Chaining: you can now check targets' status after fetching them from TAC";
    const String feat2_4_0_10 = "Chaining: added options (URL copy, navigation, shortcuts) to chaining browser";
    const String feat2_4_0_11 = "Chaining: you can now tap anywhere in a target's card to trigger the attack browser";
    const String feat2_4_0_12 = "Browser: added MAX buttons when buying from the bazaar";
    const String feat2_4_0_13 = "Browser: you can now disable the native link preview windows when long-pressing";
    const String feat2_4_0_14 = "Browser: TornCAT Player Filter script updated to include API comment";
    const String feat2_4_0_15 = "Fixed issue with screen turning off when chain watcher is in use";
    const String feat2_4_0_16 = "Fixed connectivity with some bluetooth devices";
    const String feat2_4_0_17 = "Fixed foreign stock items identification and uploads";
    const String feat2_4_0_18 = "Fixed issues caused by targets with life over max";
    const String feat2_4_0_19 = "Fixed recent attacks cards errors in certain conditions";
    const String feat2_4_0_20 = "Fixed other UI related issues reported by users";
    v2_4_0.features.add(feat2_4_0_1);
    v2_4_0.features.add(feat2_4_0_2);
    v2_4_0.features.add(feat2_4_0_3);
    v2_4_0.features.add(feat2_4_0_4);
    v2_4_0.features.add(feat2_4_0_5);
    v2_4_0.features.add(feat2_4_0_6);
    v2_4_0.features.add(feat2_4_0_7);
    v2_4_0.features.add(feat2_4_0_8);
    v2_4_0.features.add(feat2_4_0_9);
    v2_4_0.features.add(feat2_4_0_10);
    v2_4_0.features.add(feat2_4_0_11);
    v2_4_0.features.add(feat2_4_0_12);
    if (Platform.isIOS) v2_4_0.features.add(feat2_4_0_13);
    v2_4_0.features.add(feat2_4_0_14);
    v2_4_0.features.add(feat2_4_0_15);
    v2_4_0.features.add(feat2_4_0_16);
    v2_4_0.features.add(feat2_4_0_17);
    v2_4_0.features.add(feat2_4_0_18);
    v2_4_0.features.add(feat2_4_0_19);
    v2_4_0.features.add(feat2_4_0_20);

    // VERSION 2.3.5
    final v2_3_5 = ChangeLogItem();
    v2_3_5.version = 'Torn PDA v2.3.5';
    v2_3_5.date = '30 MAY 2021';
    const String feat2_3_5_1 = "Browser: added vault share widget";
    const String feat2_3_5_2 = "Settings: added auto rotation option";
    const String feat2_3_5_3 = "Profile: added shortcuts below error message when Torn API is down";
    const String feat2_3_5_4 = "Fixed duplicated notifications in some devices with the app on the foreground";
    const String feat2_3_5_5 = "Fixed error when using Awards for the first time in a while";
    const String feat2_3_5_6 = "Fixed chats hide option and name highlights";
    const String feat2_3_5_7 = "Fixed other user interface issues";
    v2_3_5.features.add(feat2_3_5_1);
    v2_3_5.features.add(feat2_3_5_2);
    v2_3_5.features.add(feat2_3_5_3);
    v2_3_5.features.add(feat2_3_5_4);
    v2_3_5.features.add(feat2_3_5_5);
    v2_3_5.features.add(feat2_3_5_6);
    v2_3_5.features.add(feat2_3_5_7);

    // VERSION 2.3.4
    final v2_3_4 = ChangeLogItem();
    v2_3_4.version = 'Torn PDA v2.3.4';
    v2_3_4.date = '04 MAY 2021';
    const String feat2_3_4_1 = "Alerts: added refills (energy, nerve, casino tokens).";
    const String feat2_3_4_2 =
        "Browser: added search functionality (tap the title or long-press the quick browser bottom bar).";
    const String feat2_3_4_3 =
        "Profile: added organized crimes calculation from events (if faction API access is unavailable).";
    const String feat2_3_4_4 = "Profile: added bazaar status and dialog with details to the status card.";
    const String feat2_3_4_5 = "Profile: you can now copy or share the information in the Basic Info card.";
    const String feat2_3_4_6 = "Loot: added pull to refresh functionality.";
    const String feat2_3_4_7 = "Browser: fixed issue preventing the Trade Calculator widget from activating.";
    const String feat2_3_4_8 = "Scripts: updated TornCAT example and the repository with new scripts.";
    v2_3_4.features.add(feat2_3_4_1);
    v2_3_4.features.add(feat2_3_4_2);
    v2_3_4.features.add(feat2_3_4_3);
    v2_3_4.features.add(feat2_3_4_4);
    v2_3_4.features.add(feat2_3_4_5);
    v2_3_4.features.add(feat2_3_4_6);
    v2_3_4.features.add(feat2_3_4_7);
    v2_3_4.features.add(feat2_3_4_8);

    // VERSION 2.3.3
    final v2_3_3 = ChangeLogItem();
    v2_3_3.version = 'Torn PDA v2.3.3';
    v2_3_3.date = '22 APR 2021';
    const String feat2_3_3_1 = "Added a 5 minutes option for manual Loot notifications.";
    const String feat2_3_3_2 = "Added networth information to players' profiles (disabled by default).";
    const String feat2_3_3_3 = "Adapted quick items result box to work with dark mode.";
    const String feat2_3_3_4 = "Fixed an issue preventing Torn Trader from authenticating users.";
    v2_3_3.features.add(feat2_3_3_1);
    v2_3_3.features.add(feat2_3_3_2);
    v2_3_3.features.add(feat2_3_3_3);
    v2_3_3.features.add(feat2_3_3_4);

    // VERSION 2.3.2
    final v2_3_2 = ChangeLogItem();
    v2_3_2.version = 'Torn PDA v2.3.2';
    v2_3_2.date = '15 APR 2021';
    const String feat2_3_2_1 =
        "Browser: added stats from YATA's spies database to players' profiles. You can now also optionally hide estimated stats (much less accurate) in Settings.";
    const String feat2_3_2_2 =
        "Userscripts: added another few example scripts and corrected issues with the existing ones (you can import the new ones from the userscripts settings).";
    const String feat2_3_2_3 =
        "Userscripts: created a list of tested scripts in the GitHub repository, also added a reference in Torn PDA and in the official forums.";
    const String feat2_3_2_4 =
        "Userscripts: script execution is now isolated and no interference should occur between them.";
    const String feat2_3_2_5 = "Loot: NPCs can now be filtered out.";
    const String feat2_3_2_6 = "Shortcuts: Stock Market URL has been corrected and Portfolio has been removed.";
    const String feat2_3_2_7 = "Profile: added racing, reviving and hunting skills to the basic info card.";
    const String feat2_3_2_8 = "Travel: flag filters can now be sorted alphabetically and by flight time.";
    const String feat2_3_2_9 =
        "Travel: the quick return icon now needs to be pressed twice to avoid erroneous activations.";
    const String feat2_3_2_10 = "Travel: increased width of the capacity slider to make selection easier.";
    const String feat2_3_2_11 =
        "Travel: the custom text notification dialog has been moved to the travel notification options page.";
    const String feat2_3_2_12 = "Awards: added button to enable or disable all filters at once.";
    const String feat2_3_2_13 = "Alerts: improved travel alerts reliability, even if the API goes down temporarily.";
    const String feat2_3_2_14 =
        "Alerts: added troubleshooting dialog to reset user and notification channels if something isn't working correctly.";
    const String feat2_3_2_15 = "Fixed URL copying issues in certain devices.";
    const String feat2_3_2_16 = "Fixed Trade widget not activating in certain devices.";
    const String feat2_3_2_17 = "Fixed crash when clearing browser cache in certain devices.";
    const String feat2_3_2_18 =
        "Fixed scrolling issues causing the browser to freeze in certain sections of the website.";
    v2_3_2.features.add(feat2_3_2_1);
    v2_3_2.features.add(feat2_3_2_2);
    v2_3_2.features.add(feat2_3_2_3);
    v2_3_2.features.add(feat2_3_2_4);
    v2_3_2.features.add(feat2_3_2_5);
    v2_3_2.features.add(feat2_3_2_6);
    v2_3_2.features.add(feat2_3_2_7);
    v2_3_2.features.add(feat2_3_2_8);
    v2_3_2.features.add(feat2_3_2_9);
    v2_3_2.features.add(feat2_3_2_10);
    v2_3_2.features.add(feat2_3_2_11);
    v2_3_2.features.add(feat2_3_2_12);
    v2_3_2.features.add(feat2_3_2_13);
    v2_3_2.features.add(feat2_3_2_14);
    v2_3_2.features.add(feat2_3_2_15);
    v2_3_2.features.add(feat2_3_2_16);
    v2_3_2.features.add(feat2_3_2_17);
    v2_3_2.features.add(feat2_3_2_18);

    // VERSION 2.3.1
    final v2_3_1 = ChangeLogItem();
    v2_3_1.version = 'Torn PDA v2.3.1';
    v2_3_1.date = '02 APR 2021';
    const String feat2_3_1_1 = "Added Easter Bunny (NPC).";
    const String feat2_3_1_2 =
        "Browser: the pull to refresh feature has been temporarily deactivated due to unexpected behaviors.";
    const String feat2_3_1_3 = "Events alerts reliability has been improved.";
    const String feat2_3_1_4 = "Fixed user scripts page opening a blank menu.";
    const String feat2_3_1_5 = "Fixed reported typos in the Profile section.";
    v2_3_1.features.add(feat2_3_1_1);
    v2_3_1.features.add(feat2_3_1_2);
    v2_3_1.features.add(feat2_3_1_3);
    v2_3_1.features.add(feat2_3_1_4);
    v2_3_1.features.add(feat2_3_1_5);

    // VERSION 2.2.0
    final v2_3_0 = ChangeLogItem();
    v2_3_0.version = 'Torn PDA v2.3.0';
    v2_3_0.date = '01 APR 2021';
    const String feat2_3_0_1 = "Loot: added Fernando (NPC).";
    const String feat2_3_0_2 =
        "Browser: added custom user scripts support (add your own in Settings / Browser Options). Preexisting scripts might require code changes to work in Torn PDA.";
    const String feat2_3_0_3 = "Browser: added estimated stats to players' profiles.";
    const String feat2_3_0_4 =
        "Browser: added extra information when attacking or visiting other players' profiles. You will be warned if they belong to your same faction or a friendly faction, if they are on your friends' list, etc. You can configure friendly factions in the advanced browser settings inside of the Settings section.";
    const String feat2_3_0_5 =
        "Browser: added pull to refresh and optionally hide refresh icon (does not work in the chaining browser).";
    const String feat2_3_0_6 =
        "Chaining: added extra information to targets' notes when chaining, showing if the target has been online recently and if it belongs to a faction. Applies to standard targets and TAC.";
    const String feat2_3_0_7 = "Chaining: changed sorting by note color to match YATA's (G-Y-R-OFF or OFF-R-Y-G).";
    const String feat2_3_0_8 = "Chaining: you can now filter targets by note color.";
    const String feat2_3_0_9 = "Chaining: fixed TAC stats notes not showing correctly.";
    const String feat2_3_0_10 =
        "Chaining: notes color now sync with YATA even if the note is empty. The notebook icon is now also colored accordingly";
    const String feat2_3_0_11 = "Chaining: target cards now show flat respect. Added fair fight.";
    const String feat2_3_0_12 =
        "Friends: the notebook icon is now colored according to the note's color, even if empty.";
    const String feat2_3_0_13 =
        "Profile: added a check for property rental expiry (< 7 days) in the miscellaneous card";
    const String feat2_3_0_14 =
        "Profile: the manual hospital release notification can now be configured to trigger several minutes in advance (similar to travel notifications).";
    const String feat2_3_0_15 = "Profile: fixed company name when working for a public company.";
    const String feat2_3_0_16 = "Profile: fixed participants readiness check for OCs.";
    const String feat2_3_0_17 = "Travel: Improved foreign items layout for narrow screens.";
    const String feat2_3_0_18 = "Settings: moved browser options to a dedicated section to reduce complexity.";
    const String feat2_3_0_19 = "Corrected pixel density for certain devices.";
    const String feat2_3_0_20 = "Corrected Torn links not working when the website returns an unsecure (http) url.";
    const String feat2_3_0_21 = "Corrected targets sync issues caused by API changes.";
    v2_3_0.features.add(feat2_3_0_1);
    v2_3_0.features.add(feat2_3_0_2);
    v2_3_0.features.add(feat2_3_0_3);
    v2_3_0.features.add(feat2_3_0_4);
    v2_3_0.features.add(feat2_3_0_5);
    v2_3_0.features.add(feat2_3_0_6);
    v2_3_0.features.add(feat2_3_0_7);
    v2_3_0.features.add(feat2_3_0_8);
    v2_3_0.features.add(feat2_3_0_9);
    v2_3_0.features.add(feat2_3_0_10);
    v2_3_0.features.add(feat2_3_0_11);
    v2_3_0.features.add(feat2_3_0_12);
    v2_3_0.features.add(feat2_3_0_13);
    v2_3_0.features.add(feat2_3_0_14);
    v2_3_0.features.add(feat2_3_0_15);
    v2_3_0.features.add(feat2_3_0_16);
    v2_3_0.features.add(feat2_3_0_17);
    v2_3_0.features.add(feat2_3_0_18);
    v2_3_0.features.add(feat2_3_0_19);
    v2_3_0.features.add(feat2_3_0_20);
    v2_3_0.features.add(feat2_3_0_21);

    // VERSION 2.2.0
    final v2_2_0 = ChangeLogItem();
    v2_2_0.version = 'Torn PDA v2.2.0';
    v2_2_0.date = '25 FEB 2021';
    const String feat2_2_0_1 = "Travel: added foreign stock graphs with last 36 hours data";
    const String feat2_2_0_2 =
        "Travel: added restock and depletion times calculation, with flight departure times suggestions and manually activated notifications";
    const String feat2_2_0_3 = "Travel: added automatic alerts for items restock (Alerts section)";
    const String feat2_2_0_4 =
        "Travel: you can now specify your travel ticket type, which will affect departure and arrival times as well as profit calculation";
    const String feat2_2_0_5 = "Travel: arrival times are now shown in the main stock card";
    const String feat2_2_0_6 = "Travel: items can now be sorted by arrival time";
    const String feat2_2_0_7 = "Travel: added calculation of money to carry and direct access to vaults";
    const String feat2_2_0_8 =
        "Travel: the foreign stock page can now be refreshed by pulling. Also added a button in the app bar to manually refresh the API while in the Travel section";
    const String feat2_2_0_9 = "Travel: you can now optionally hide the airplane while flying (Settings)";
    const String feat2_2_0_10 = "Profile: you can now activate a manual notification for just before hospital release";
    const String feat2_2_0_11 =
        "Profile: you can now activate a manual notification, alarm or timer for just before hospital release";
    const String feat2_2_0_12 =
        "Profile: added Universal Health Care reviving services call when in hospital (activate in profile options)";
    const String feat2_2_0_13 =
        "Profile: added Organized Crimes in Misc and Travel cards (note: you need Api Access permission from your faction)";
    const String feat2_2_0_14 = "Profile: you can now manually sort the cards shown in the Profile section";
    const String feat2_2_0_15 =
        "Profile: you can now optionally activate a minimalistic travel card which shows the same information the Travel section offers (and disable the latter entirely if you wish)";
    const String feat2_2_0_16 = "Profile: added job points to the basic information card";
    const String feat2_2_0_17 = "Chaining: added fair fight to recent attacks cards";
    const String feat2_2_0_18 =
        "Chaining: added fair fight and respect calculation from TAC (realtime based on current chain hit number)";
    const String feat2_2_0_19 = "Chaining: added notes for TAC targets";
    const String feat2_2_0_20 = "City Finder now collapses (less intrusive)";
    const String feat2_2_0_21 = "Added option to clear the browser's cache (Settings)";
    const String feat2_2_0_22 =
        "Sound and vibration options for manually activated alarms have been moved to Settings and now apply equally to all alarms";
    const String feat2_2_0_23 = "Fixed forums URL copying";
    const String feat2_2_0_24 = "Fixed cooldowns time string";
    const String feat2_2_0_25 = "Fixed targets wipe functionality";
    const String feat2_2_0_26 = "Fixed other several minor bugs";
    v2_2_0.features.add(feat2_2_0_1);
    v2_2_0.features.add(feat2_2_0_2);
    v2_2_0.features.add(feat2_2_0_3);
    v2_2_0.features.add(feat2_2_0_4);
    v2_2_0.features.add(feat2_2_0_5);
    v2_2_0.features.add(feat2_2_0_6);
    v2_2_0.features.add(feat2_2_0_7);
    v2_2_0.features.add(feat2_2_0_8);
    v2_2_0.features.add(feat2_2_0_9);
    if (Platform.isIOS) v2_2_0.features.add(feat2_2_0_10);
    if (Platform.isAndroid) v2_2_0.features.add(feat2_2_0_11);
    v2_2_0.features.add(feat2_2_0_12);
    v2_2_0.features.add(feat2_2_0_13);
    v2_2_0.features.add(feat2_2_0_14);
    v2_2_0.features.add(feat2_2_0_15);
    v2_2_0.features.add(feat2_2_0_16);
    v2_2_0.features.add(feat2_2_0_17);
    v2_2_0.features.add(feat2_2_0_18);
    v2_2_0.features.add(feat2_2_0_19);
    v2_2_0.features.add(feat2_2_0_20);
    v2_2_0.features.add(feat2_2_0_21);
    if (Platform.isAndroid) v2_2_0.features.add(feat2_2_0_22);
    if (Platform.isIOS) v2_2_0.features.add(feat2_2_0_23);
    v2_2_0.features.add(feat2_2_0_24);
    v2_2_0.features.add(feat2_2_0_25);
    v2_2_0.features.add(feat2_2_0_26);

    // VERSION 2.1.1
    // ### ADDED FOR IOS ONLY ###
    final v2_1_1 = ChangeLogItem();
    v2_1_1.version = 'Torn PDA v2.1.1';
    v2_1_1.date = '30 JAN 2021';
    const String feat2_1_1_1 = "Fixed Awards not loading correctly on iOS";
    v2_1_1.features.add(feat2_1_1_1);

    // VERSION 2.1.0
    final v2_1_0 = ChangeLogItem();
    v2_1_0.version = 'Torn PDA v2.1.0';
    v2_1_0.date = '21 JAN 2021';
    const String feat2_1_0_1 = "Added Torn Attack Central mobile interface (see Chaining section)";
    const String feat2_1_0_2 =
        "Automatic alerts: added Events (includes trading alerts as a special category), with some predefined filters";
    const String feat2_1_0_3 = "You can now use your shortcuts directly from the browser (tap the page title)";
    const String feat2_1_0_4 = "Added the quick items widget to the chaining browser";
    const String feat2_1_0_5 = "Awards: activated pins sync with YATA";
    const String feat2_1_0_6 = "Awards: fixed sorting by days left";
    const String feat2_1_0_7 =
        "Notifications are now automatically removed from the notification bar when the application is launched (can be deactivated)";
    const String feat2_1_0_8 =
        "Added notification channels (in Android's notifications settings) so that users can configure each notification (sound, alert type, etc.) individually";
    const String feat2_1_0_9 = "You can now select the vibration pattern for notifications (Settings)";
    const String feat2_1_0_10 = "Fixed Discord link";
    const String feat2_1_0_11 = "Fixed issues when launching the external browser";
    const String feat2_1_0_12 = "Fixed URL copying";
    const String feat2_1_0_13 = "Fixed education warning when there are no pending courses";
    v2_1_0.features.add(feat2_1_0_1);
    v2_1_0.features.add(feat2_1_0_2);
    v2_1_0.features.add(feat2_1_0_3);
    v2_1_0.features.add(feat2_1_0_4);
    v2_1_0.features.add(feat2_1_0_5);
    v2_1_0.features.add(feat2_1_0_6);
    if (Platform.isAndroid) {
      v2_1_0.features.add(feat2_1_0_7);
      v2_1_0.features.add(feat2_1_0_8);
      v2_1_0.features.add(feat2_1_0_9);
    }
    v2_1_0.features.add(feat2_1_0_10);
    v2_1_0.features.add(feat2_1_0_11);
    v2_1_0.features.add(feat2_1_0_12);
    v2_1_0.features.add(feat2_1_0_13);

    // VERSION 2.0.0
    final v2_0_0 = ChangeLogItem();
    v2_0_0.version = 'Torn PDA v2.0.0';
    v2_0_0.date = '06 JAN 2021';
    const String feat2_0_0_1 =
        "YATA Awards: new section that constitutes the first official YATA mobile interface. Data comes straight from your YATA account";
    const String feat2_0_0_2 =
        "Quick Items: browse to the items section in Torn with the full browser and add your prefer items for a quick access later on";
    const String feat2_0_0_3 =
        "Alerts: added messages to automatic alerts (tap the notification to browse straight to the message). Most other notifications can now also be tapped to get access to their relevant areas";
    const String feat2_0_0_4 =
        "Tips: new section added to the main menu with some frequently asked questions and tips to get the maximum out or Torn PDA";
    const String feat2_0_0_5 = "You can now highlight your name in chat (choose color or disable in Settings)";
    const String feat2_0_0_6 = "Added a new button that allows to temporarily remove all chat windows from Torn";
    const String feat2_0_0_7 =
        "New browser features: you can now browse to any URL or add a website as a shortcut to your Profile section directly from the browser (tap the browser page title in the full browser or long press the close button in the quick browser)";
    const String feat2_0_0_8 =
        "Using the back button or back swipe while in the browser won't inadvertently close the browser any longer, but browse back if possible";
    const String feat2_0_0_9 =
        "Most links in Torn PDA open the quick browser with a short tap or the full browser with a long-press. Quick browser can be deactivated in Settings if desired";
    const String feat2_0_0_10 = "You can now select the number of events and messages to show in the Profile section";
    const String feat2_0_0_11 = "Added confirmation dialog to prevent exiting Torn PDA inadvertently (can be disabled)";
    const String feat2_0_0_12 = "Added Loot and Awards to the default launch section selector";
    const String feat2_0_0_13 = "Browser widgets should open faster and more reliably";
    const String feat2_0_0_14 = "Corrected travel money checks showing a warning when the exact amount was brought";
    const String feat2_0_0_15 = "Corrected appbar icons and colors";
    v2_0_0.features.add(feat2_0_0_1);
    v2_0_0.features.add(feat2_0_0_2);
    v2_0_0.features.add(feat2_0_0_3);
    v2_0_0.features.add(feat2_0_0_4);
    v2_0_0.features.add(feat2_0_0_5);
    v2_0_0.features.add(feat2_0_0_6);
    v2_0_0.features.add(feat2_0_0_7);
    v2_0_0.features.add(feat2_0_0_8);
    v2_0_0.features.add(feat2_0_0_9);
    v2_0_0.features.add(feat2_0_0_10);
    v2_0_0.features.add(feat2_0_0_11);
    v2_0_0.features.add(feat2_0_0_12);
    v2_0_0.features.add(feat2_0_0_13);
    v2_0_0.features.add(feat2_0_0_14);
    v2_0_0.features.add(feat2_0_0_15);

    // VERSION 1.9.7
    final v1_9_7 = ChangeLogItem();
    v1_9_7.version = 'Torn PDA v1.9.7';
    v1_9_7.date = '09 DEC 2020';
    const String feat1_9_7_1 = "Loot: fixed bug preventing notifications from working properly";
    const String feat1_9_7_2 = "Text corrections";
    v1_9_7.features.add(feat1_9_7_1);
    v1_9_7.features.add(feat1_9_7_2);

    // VERSION 1.9.6
    final v1_9_6 = ChangeLogItem();
    v1_9_6.version = 'Torn PDA v1.9.6';
    v1_9_6.date = '06 DEC 2020';
    const String feat1_9_6_1 = "Loot: added Scrooge (NPC)";
    const String feat1_9_6_2 =
        "Profile: added wallet money to the Basic Info card. Short/long tap to access your vaults with quick or full browser";
    const String feat1_9_6_3 =
        "Short or long tap the travel bar (in Profile & Travel) to launch the quick or full browser to Torn";
    const String feat1_9_6_4 = "Alerts section can now be correctly scrolled in smaller screens";
    const String feat1_9_6_5 = "Fixed other issues reported by users";
    v1_9_6.features.add(feat1_9_6_1);
    v1_9_6.features.add(feat1_9_6_2);
    v1_9_6.features.add(feat1_9_6_3);
    v1_9_6.features.add(feat1_9_6_4);
    v1_9_6.features.add(feat1_9_6_5);

    // VERSION 1.9.5
    final v1_9_5 = ChangeLogItem();
    v1_9_5.version = 'Torn PDA v1.9.5';
    v1_9_5.date = '30 NOV 2020';
    const String feat1_9_5_1 = "Fixed shortcuts menu persistence after app is closed";
    const String feat1_9_5_2 = "Fixed Discord link in About section";
    v1_9_5.features.add(feat1_9_5_1);
    v1_9_5.features.add(feat1_9_5_2);

    // VERSION 1.9.4
    final v1_9_4 = ChangeLogItem();
    v1_9_4.version = 'Torn PDA v1.9.4';
    v1_9_4.date = '28 NOV 2020';
    const String feat1_9_4_1 = "Alerts: added drugs cooldown automatic alert";
    const String feat1_9_4_2 = "Alerts: added racing automatic alert";
    const String feat1_9_4_3 =
        "Profile: you can now choose between an horizontal slidable list or a grid view for shortcuts";
    const String feat1_9_4_4 = "Browser: added quick controls (back, forward and refresh) for the quick browser";
    const String feat1_9_4_5 =
        "Browser: improved speed and corrected several reported issues (i.e.: hospital timer and other sections not showing)";
    v1_9_4.features.add(feat1_9_4_1);
    v1_9_4.features.add(feat1_9_4_2);
    v1_9_4.features.add(feat1_9_4_3);
    v1_9_4.features.add(feat1_9_4_4);
    v1_9_4.features.add(feat1_9_4_5);

    // VERSION 1.9.3
    final v1_9_3 = ChangeLogItem();
    v1_9_3.version = 'Torn PDA v1.9.3';
    const String feat1_9_3_1 =
        "Fixed error with messages titles, preventing some users from loading the Profile section entirely";
    const String feat1_9_3_2 = "Corrected emojis representation in message titles";
    v1_9_3.features.add(feat1_9_3_1);
    v1_9_3.features.add(feat1_9_3_2);

    // VERSION 1.9.2
    final v1_9_2 = ChangeLogItem();
    v1_9_2.version = 'Torn PDA v1.9.2';
    const String feat1_9_2_1 =
        "Profile: new shortcuts to your preferred game sections. Use the existing ones or configure your own. Short/long tap to open a quick or full browser";
    const String feat1_9_2_2 = "Profile: added a new card for received messages";
    const String feat1_9_2_3 = "Profile: added option to configure which cards are expanded or collapsed by default";
    const String feat1_9_2_4 = "Profile: the Basic Information card can now be collapsed";
    const String feat1_9_2_5 = "Browser: added loading progress bar (can be disabled)";
    const String feat1_9_2_6 = "Browser: quick crimes are now placed at the bottom when using a bottom app bar";
    const String feat1_9_2_7 = "Increased size of quick browser";
    const String feat1_9_2_8 = "Fixed error with chaining indications for players with no faction";
    v1_9_2.features.add(feat1_9_2_1);
    v1_9_2.features.add(feat1_9_2_2);
    v1_9_2.features.add(feat1_9_2_3);
    v1_9_2.features.add(feat1_9_2_4);
    v1_9_2.features.add(feat1_9_2_5);
    v1_9_2.features.add(feat1_9_2_6);
    v1_9_2.features.add(feat1_9_2_7);
    v1_9_2.features.add(feat1_9_2_8);

    // VERSION 1.9.1
    final v1_9_1 = ChangeLogItem();
    v1_9_1.version = 'Torn PDA v1.9.1';
    const String feat1_9_1_1 =
        "Profile: added several additional quick browser triggers (tap on the happy bar, life bar or the points icon)";
    const String feat1_9_1_2 = "Profile: added addiction icon and information to miscellaneous";
    const String feat1_9_1_3 = "Profile: added effective battle stats calculation";
    const String feat1_9_1_4 =
        "Profile: added chain information and warning (in case you are heading to the gym and unaware of the chain)";
    const String feat1_9_1_5 = "Chaining: added flags and travel direction for your targets";
    const String feat1_9_1_6 = "Settings: you can now place the application bar at the bottom of the screen";
    const String feat1_9_1_7 =
        "Fixed screen issues in several devices (wrong tap location, zoomed-in screen, loading times)";
    const String feat1_9_1_8 = "Fixed scroll not returning to the correct place after refreshing a page in the browser";
    const String feat1_9_1_9 =
        "Fixed issues with some devices and keyboards (special chars and autocorrect not displaying)";
    const String feat1_9_1_10 = "Fixed dropdown menus not opening in some tablets";
    const String feat1_9_1_11 = "Fixed empty notes being shown when attacking";
    const String feat1_9_1_12 = "Fixed capitalization when adding notes";
    v1_9_1.features.add(feat1_9_1_1);
    v1_9_1.features.add(feat1_9_1_2);
    v1_9_1.features.add(feat1_9_1_3);
    v1_9_1.features.add(feat1_9_1_4);
    v1_9_1.features.add(feat1_9_1_5);
    v1_9_1.features.add(feat1_9_1_6);
    v1_9_1.features.add(feat1_9_1_7);
    v1_9_1.features.add(feat1_9_1_8);
    v1_9_1.features.add(feat1_9_1_9);
    v1_9_1.features.add(feat1_9_1_10);
    v1_9_1.features.add(feat1_9_1_11);
    v1_9_1.features.add(feat1_9_1_12);

    // VERSION 1.9.0
    final v1_9_0 = ChangeLogItem();
    v1_9_0.version = 'Torn PDA v1.9.0';
    const String feat1_9_0_1 = "Alerts: added nerve to automatic alerts";
    const String feat1_9_0_2 = "Quick actions: long press app icon (supported devices) to launch Torn from home screen";
    const String feat1_9_0_3 =
        "Profile: tapping your energy or nerve bars will open a small browser to the gym or crimes, easier than ever";
    const String feat1_9_0_4 = "Profile: added stats, points and other useful information";
    const String feat1_9_0_5 =
        "Travel: you can now sort by quantity and see how many items of each type you already possess (can be disabled)";
    const String feat1_9_0_6 =
        "Travel: when you click a flag, you'll also get a check on if you have sufficient money on hand to fill your capacity with the item you selected";
    const String feat1_9_0_7 = "Bazaar: added button to fill maximum quantities automatically";
    const String feat1_9_0_8 =
        "Browser: changed top-left icon to better show if the browser is going to close (X) or go back (arrow). If visiting a vault after a trade, it now goes back to Trades.";
    const String feat1_9_0_9 = "Added TCT clock to main menu";
    const String feat1_9_0_10 = "Improved API integration with YATA";
    v1_9_0.features.add(feat1_9_0_1);
    v1_9_0.features.add(feat1_9_0_2);
    v1_9_0.features.add(feat1_9_0_3);
    v1_9_0.features.add(feat1_9_0_4);
    v1_9_0.features.add(feat1_9_0_5);
    v1_9_0.features.add(feat1_9_0_6);
    v1_9_0.features.add(feat1_9_0_7);
    v1_9_0.features.add(feat1_9_0_8);
    v1_9_0.features.add(feat1_9_0_9);
    v1_9_0.features.add(feat1_9_0_10);

    // VERSION 1.8.6
    final v1_8_6 = ChangeLogItem();
    v1_8_6.version = 'Torn PDA v1.8.6';
    const String feat1_8_6_1 =
        "Trading: if you are a professional trader and an user of Torn Trader, you can now activate a real time sync with your own prices, custom messages and receipt through the Trade Calculator (see options when in the Trade page in Torn to activate)";
    const String feat1_8_6_2 =
        "Trading: a new icon will redirect you directly to your personal, faction or company vault after a trade, so that you can keep your money safe from muggers";
    const String feat1_8_6_3 = "Profile: racing status added to the miscellaneous card";
    const String feat1_8_6_4 = "Minor bug fixes";
    v1_8_6.features.add(feat1_8_6_1);
    v1_8_6.features.add(feat1_8_6_2);
    v1_8_6.features.add(feat1_8_6_3);
    v1_8_6.features.add(feat1_8_6_4);

    // VERSION 1.8.5
    final v1_8_5 = ChangeLogItem();
    v1_8_5.version = 'Torn PDA v1.8.5';
    const String feat1_8_5_1 =
        "The color of your targets' notes is now exported and imported to/from YATA (in the process, blue color was transformed into orange for standardization)";
    const String feat1_8_5_2 =
        "While chaining, you'll be shown your note for each target before attacking, so that you can adjust your strategy accordingly (can be disabled)";
    const String feat1_8_5_3 = "You can now sort targets by note color";
    const String feat1_8_5_4 = "Fixed an issue where the target note could not be updated right after attacking";
    v1_8_5.features.add(feat1_8_5_1);
    v1_8_5.features.add(feat1_8_5_2);
    v1_8_5.features.add(feat1_8_5_3);
    v1_8_5.features.add(feat1_8_5_4);

    // VERSION 1.8.4
    final v1_8_4 = ChangeLogItem();
    v1_8_4.version = 'Torn PDA v1.8.4';
    const String feat1_8_4_1 =
        "Chaining: you can now export and import all your targets to/from YATA, including personal notes";
    const String feat1_8_4_2 = "Chaining: there is a new option to wipe all your targets (use carefully)";
    const String feat1_8_4_3 = "Profile: you can now schedule travel notifications directly from the profile section";
    const String feat1_8_4_4 =
        "Browser: swipe left/right in the top bar to browse forward/back. Also fixed an error that prevented some links (forum/profiles) from working properly.";
    const String feat1_8_4_5 =
        "Travel: while checking foreign stock, press any flag to access the travel agency directly";
    const String feat1_8_4_6 = "Visual enhancements to travel bar and chaining target's cards";
    const String feat1_8_4_7 = "Corrected several other issues";
    v1_8_4.features.add(feat1_8_4_1);
    v1_8_4.features.add(feat1_8_4_2);
    v1_8_4.features.add(feat1_8_4_3);
    v1_8_4.features.add(feat1_8_4_4);
    v1_8_4.features.add(feat1_8_4_5);
    v1_8_4.features.add(feat1_8_4_6);
    v1_8_4.features.add(feat1_8_4_7);

    // VERSION 1.8.3
    final v1_8_3 = ChangeLogItem();
    v1_8_3.version = 'Torn PDA v1.8.3';
    const String feat1_8_3_1 =
        "Chaining: added a chain watcher feature that can be activated both in "
        "the targets screen and while chaining";
    const String feat1_8_3_2 =
        "Profile: when you are in hospital, you can now send Nuclear Central "
        "Hospital a revive request by clicking a button. This is an optional feature and "
        "a contract/payment will be required by them; Torn PDA does not get anything in return";
    const String feat1_8_3_3 = "Profile: added travel arrival time information in the status card";
    v1_8_3.features.add(feat1_8_3_1);
    v1_8_3.features.add(feat1_8_3_2);
    v1_8_3.features.add(feat1_8_3_3);

    // VERSION 1.8.2
    final v1_8_2 = ChangeLogItem();
    v1_8_2.version = 'Torn PDA v1.8.2';
    const String feat1_8_2_1 =
        "Chaining: targets that can't be attacked (red status or in a different country) "
        "will be skipped automatically. Maximum of 3 targets. This feature can be deactivated.";
    const String feat1_8_2_2 =
        "Targets: added a hospital countdown and a clickable travel icon "
        "that shows your target's whereabouts";
    const String feat1_8_2_3 =
        "Recent attacks: a new clickable faction icon will show you if the target "
        "you are adding to your chaining list is a member of a faction";
    const String feat1_8_2_4 = "Profile: added a 'home' button and displaced the 'events' button to the events card";
    const String feat1_8_2_5 =
        "You can now copy to the clipboard the full URL you are visiting in Torn's "
        "website by pressing the page title for a few seconds";
    const String feat1_8_2_6 =
        "Bug fixes: travel percentage indicators and travel notification times "
        "were not working properly";
    v1_8_2.features.add(feat1_8_2_1);
    v1_8_2.features.add(feat1_8_2_2);
    v1_8_2.features.add(feat1_8_2_3);
    v1_8_2.features.add(feat1_8_2_4);
    v1_8_2.features.add(feat1_8_2_5);
    v1_8_2.features.add(feat1_8_2_6);

    // VERSION 1.8.1
    final v1_8_1 = ChangeLogItem();
    v1_8_1.version = 'Torn PDA v1.8.1';
    const String feat1_8_1_1 = "Loot: increased trigger options for loot notifications";
    const String feat1_8_1_2 =
        "Profile: corrected an issue causing delays when updating miscellaneous "
        "information";
    v1_8_1.features.add(feat1_8_1_1);
    v1_8_1.features.add(feat1_8_1_2);

    // VERSION 1.8.0
    final v1_8_0 = ChangeLogItem();
    v1_8_0.version = 'Torn PDA v1.8.0';
    const String feat1_8_0_1 =
        "Added a city item finder when you visit the city in Torn, with a list of "
        "items found and highlights on the map";
    const String feat1_8_0_2 =
        "Loot & Travel: you can now choose how long in advance will "
        "the notifications or other alerting methods be triggered";
    const String feat1_8_0_3 = "Browser: added a page refresh button at the top";
    const String feat1_8_0_4 = "Targets & Friends: you can now copy the ID to the clipboard";
    const String feat1_8_0_5 = "Profile: added a MISC section with bank and education expiries";
    const String feat1_8_0_6 =
        "Chaining: the bandage icon now gives access to your personal items, but "
        "also to your faction's armory";
    const String feat1_8_0_7 =
        "Fixed issue with alerts not working. If you are affected, please "
        "reload your API Key (just tap on 'reload')";
    v1_8_0.features.add(feat1_8_0_1);
    v1_8_0.features.add(feat1_8_0_2);
    v1_8_0.features.add(feat1_8_0_3);
    v1_8_0.features.add(feat1_8_0_4);
    v1_8_0.features.add(feat1_8_0_5);
    v1_8_0.features.add(feat1_8_0_6);
    v1_8_0.features.add(feat1_8_0_7);

    // VERSION 1.7.1
    final v1_7_1 = ChangeLogItem();
    v1_7_1.version = 'Torn PDA v1.7.1';
    const String feat1_7_1_1 =
        "Alerts section: added automatic alerts for hospital admission, "
        "revives and hospital release";
    const String feat1_7_1_2 = "Profile section: added TCT clock at the top";
    const String feat1_7_1_3 =
        "Chaining: added option to monitor your faction's chain while attacking "
        "several targets in a row";
    const String feat1_7_1_4 =
        "Targets section: replaced target's ID string with an extended information "
        "page for targets; also made the faction icon clickable for more details";
    const String feat1_7_1_5 =
        "Targets section: search form moved to the top, similar to the "
        "current layout in the Friends section";
    const String feat1_7_1_6 =
        "Travel section: added current item capacity value in the travel capacity "
        "dialog, so there is no need to move the slider to check it";
    const String feat1_7_1_7 =
        "Travel section: corrected an issue that prevented travel notifications "
        "from being manually activated in some cases";
    v1_7_1.features.add(feat1_7_1_1);
    v1_7_1.features.add(feat1_7_1_2);
    v1_7_1.features.add(feat1_7_1_3);
    v1_7_1.features.add(feat1_7_1_4);
    v1_7_1.features.add(feat1_7_1_5);
    v1_7_1.features.add(feat1_7_1_6);
    v1_7_1.features.add(feat1_7_1_7);

    // VERSION 1.7.0
    final v1_7_0 = ChangeLogItem();
    v1_7_0.version = 'Torn PDA v1.7.0';
    const String feat1_7_0_1 =
        "Added Trade Calculator, with total price calculation for cash, items and "
        "shares, plus the ability to copy total figures for a quick trading. Also added trades as "
        "a quick link in the Profile section";
    const String feat1_7_0_2 =
        "Decluttered the Travel section, with the foreign stocks page and "
        "notifications accessible through the floating button";
    const String feat1_7_0_3 = "Changed cooldown countdown to show total hours and minutes";
    v1_7_0.features.add(feat1_7_0_1);
    v1_7_0.features.add(feat1_7_0_2);
    v1_7_0.features.add(feat1_7_0_3);

    // VERSION 1.6.2
    final v1_6_2 = ChangeLogItem();
    v1_6_2.version = 'Torn PDA v1.6.2';
    const String feat1_6_2_1 =
        "Fixes error when loading API Key and the profile page for players "
        "that have deleted all their incoming events";
    v1_6_2.features.add(feat1_6_2_1);

    // VERSION 1.6.0
    final v1_6_0 = ChangeLogItem();
    v1_6_0.version = 'Torn PDA v1.6.0';
    const String feat1_6_0_1 = "New NPC Loot section";
    const String feat1_6_0_2 = "Added a quick crimes bar (internal app browser)";
    const String feat1_6_0_3 =
        "Added option to fill max travel items taking into "
        "account current money and capacity, as well as a quick return button "
        "in the app bar";
    const String feat1_6_0_4 = "Added energy in the automatic alerts section (beta)";
    const String feat1_6_0_5 =
        "Fixed issue with travel bar and timer not updating "
        "correctly after the flight has departed";
    v1_6_0.features.add(feat1_6_0_1);
    v1_6_0.features.add(feat1_6_0_2);
    v1_6_0.features.add(feat1_6_0_3);
    v1_6_0.features.add(feat1_6_0_4);
    v1_6_0.features.add(feat1_6_0_5);

    // VERSION 1.5.0
    final v1_5_0 = ChangeLogItem();
    v1_5_0.version = 'Torn PDA v1.5.0';
    const String feat1_5_0_1 =
        "New Alerts section with automatic notifications "
        "for travel";
    const String feat1_5_0_2 =
        "You can now set a custom trigger for energy and "
        "nerve notifications in the profile page";
    const String feat1_5_0_3 =
        "Several changes and another try at fixing issues "
        "reported by some players with the in-app browsers";
    const String feat1_5_0_4 = "Several other bug fixes and changes";
    v1_5_0.features.add(feat1_5_0_1);
    v1_5_0.features.add(feat1_5_0_2);
    v1_5_0.features.add(feat1_5_0_3);
    v1_5_0.features.add(feat1_5_0_4);

    // VERSION 1.4.1
    final v1_4_1 = ChangeLogItem();
    v1_4_1.version = 'Torn PDA v1.4.1';
    const String feat1_4_1_1 =
        "[Android] Now you can choose different notification "
        "styles (notification, alarm or timer) for each of the status bars and "
        "cooldowns available in the Profile section";
    const String feat1_4_1_2 =
        "Added option to select a test in-app browser, with a "
        "different engine, to try to solve issues reported by some players";
    const String feat1_4_1_3 = "Corrected Discord link in the About section";
    const String feat1_4_1_4 = "Several other bug fixes thanks to player feedback";
    if (Platform.isAndroid) {
      v1_4_1.features.add(feat1_4_1_1);
    }
    v1_4_1.features.add(feat1_4_1_2);
    v1_4_1.features.add(feat1_4_1_3);
    v1_4_1.features.add(feat1_4_1_4);

    // VERSION 1.4.0
    final v1_4_0 = ChangeLogItem();
    v1_4_0.version = 'Torn PDA v1.4.0';
    const String feat1_4_0_1 = "New 'About' section";
    const String feat1_4_0_2 =
        "You can now choose between 12h/24h time systems & "
        "local time (LT) or Torn City TIme (TCT) time zones";
    const String feat1_4_0_3 = "Added travel progress bar to the Travel section";
    const String feat1_4_0_4 =
        "Fixed an issue causing user settings preferences not "
        "to be applied after restarting the application";
    const String feat1_4_0_5 =
        "Fixed several issues reported in previous version "
        "(thanks Kivou + JDTech)";
    v1_4_0.features.add(feat1_4_0_1);
    v1_4_0.features.add(feat1_4_0_2);
    v1_4_0.features.add(feat1_4_0_3);
    v1_4_0.features.add(feat1_4_0_4);
    v1_4_0.features.add(feat1_4_0_5);

    // VERSION 1.3.0
    final v1_3_0 = ChangeLogItem();
    v1_3_0.version = 'Torn PDA v1.3.0';
    const String feat1_3_0_1 =
        "New Friends section, with quick access to player "
        "details and in-game actions. Personal notes and "
        "backup functionality is also included";
    const String feat1_3_0_2 =
        "New notifications (manually activated) added in the "
        "Profile section for energy, nerve, life and "
        "all cooldowns";
    const String feat1_3_0_3 =
        "Energy and nerve had their colors corrected in the "
        "Profile section to adapt to game colors";
    const String feat1_3_0_4 =
        "Other bug fixes and corrections thanks to "
        "players suggestions";
    v1_3_0.features.add(feat1_3_0_1);
    v1_3_0.features.add(feat1_3_0_2);
    v1_3_0.features.add(feat1_3_0_3);
    v1_3_0.features.add(feat1_3_0_4);

    // NEED TO ADD HERE!
    itemList.add(v3_2_4);
    itemList.add(v3_2_3);
    itemList.add(v3_2_2);
    itemList.add(v3_2_1);
    itemList.add(v3_2_0);
    itemList.add(v3_1_9);
    itemList.add(v3_1_8);
    itemList.add(v3_1_7);
    itemList.add(v3_1_6);
    itemList.add(v3_1_4);
    itemList.add(v3_1_3);
    itemList.add(v3_1_2);
    itemList.add(v3_1_1);
    itemList.add(v3_1_0);
    itemList.add(v3_0_2);
    itemList.add(v3_0_1);
    itemList.add(v2_9_6);
    itemList.add(v2_9_5);
    itemList.add(v2_9_3);
    itemList.add(v2_9_2);
    itemList.add(v2_9_1);
    itemList.add(v2_9_0);
    itemList.add(v2_8_9);
    itemList.add(v2_8_8);
    itemList.add(v2_8_7);
    itemList.add(v2_8_4);
    itemList.add(v2_8_2);
    itemList.add(v2_8_0);
    itemList.add(v2_7_0);
    itemList.add(v2_6_7);
    itemList.add(v2_6_6);
    itemList.add(v2_6_5);
    itemList.add(v2_6_4);
    itemList.add(v2_6_3);
    itemList.add(v2_6_2);
    itemList.add(v2_6_1);
    itemList.add(v2_6_0);
    itemList.add(v2_5_3);
    itemList.add(v2_5_2);
    itemList.add(v2_5_1);
    itemList.add(v2_5_0);
    itemList.add(v2_4_3);
    itemList.add(v2_4_2);
    itemList.add(v2_4_1);
    itemList.add(v2_4_0);
    itemList.add(v2_3_5);
    itemList.add(v2_3_4);
    itemList.add(v2_3_3);
    itemList.add(v2_3_2);
    itemList.add(v2_3_1);
    itemList.add(v2_3_0);
    itemList.add(v2_2_0);
    if (Platform.isIOS) itemList.add(v2_1_1);
    itemList.add(v2_1_0);
    itemList.add(v2_0_0);
    itemList.add(v1_9_7);
    itemList.add(v1_9_6);
    itemList.add(v1_9_5);
    itemList.add(v1_9_4);
    itemList.add(v1_9_3);
    itemList.add(v1_9_2);
    itemList.add(v1_9_1);
    itemList.add(v1_9_0);
    itemList.add(v1_8_6);
    itemList.add(v1_8_5);
    itemList.add(v1_8_4);
    itemList.add(v1_8_3);
    itemList.add(v1_8_2);
    itemList.add(v1_8_1);
    itemList.add(v1_8_0);
    itemList.add(v1_7_1);
    itemList.add(v1_7_0);
    itemList.add(v1_6_2);
    itemList.add(v1_6_0);
    itemList.add(v1_5_0);
    itemList.add(v1_4_1);
    itemList.add(v1_4_0);
    itemList.add(v1_3_0);

    for (var i = 0; i < itemList.length; i++) {
      _changeLogItems.putIfAbsent(itemList[i], () => itemList[i].features);
    }
  }

  Future<void> _checkAndroidBatteryOptimization() async {
    if (!Platform.isAndroid) return;

    const channel = MethodChannel('tornpda.channel');
    try {
      final bool isRestricted = await channel.invokeMethod('checkBatteryOptimization');

      if (isRestricted && mounted) {
        await showDialog(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text("Battery Optimization Detected"),
            content: const Text(
              "To ensure Live Updates work correctly in the background, please disable battery optimization for Torn PDA.",
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(context), child: const Text("Cancel")),
              TextButton(
                onPressed: () {
                  Navigator.pop(context);
                  channel.invokeMethod('openBatterySettings');
                },
                child: const Text("Open Settings"),
              ),
            ],
          ),
        );
      }
    } catch (_) {
      // Ignore errors
    }
  }

  @override
  Widget build(BuildContext context) {
    // Hidden under the browser
    final underBrowser = context.select<WebViewProvider?, bool>(
      (w) => (w?.browserShowInForeground ?? false) && !w!.webViewSplitActive,
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 15),
      child: Dialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 24),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(5.0)),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 5),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: Scrollbar(
                  controller: _scrollController,
                  thumbVisibility: true,
                  child: SingleChildScrollView(
                    controller: _scrollController,
                    child: Container(
                      padding: const EdgeInsets.fromLTRB(8, 25, 10, 15),
                      child: TickerMode(
                        enabled: !underBrowser,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: _items(),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              const Divider(thickness: 1, color: Colors.blueGrey),
              Padding(
                padding: const EdgeInsets.all(5),
                child: ElevatedButton(
                  onPressed: _isCloseButtonEnabled
                      ? () {
                          Navigator.of(context).pop();
                        }
                      : null,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _isCloseButtonEnabled ? null : Colors.grey.shade300,
                    foregroundColor: _isCloseButtonEnabled ? null : Colors.grey.shade500,
                  ),
                  child: Text(
                    _isCloseButtonEnabled ? 'Great!' : 'Great! ($_countdownSeconds)',
                    style: const TextStyle(fontSize: 15),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _items() {
    final itemList = <Widget>[];
    var itemNumber = 1;

    final isDark = Theme.of(context).brightness == Brightness.dark;

    itemList.add(
      Padding(
        padding: const EdgeInsets.only(bottom: 20),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: Image.asset('images/icons/torn_pda.png', width: 42, height: 42),
              ),
              const SizedBox(width: 12),
              Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'TORN PDA',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 2.5,
                      color: isDark ? Colors.grey[400] : Colors.grey[600],
                    ),
                  ),
                  const _AnimatedChangelogWordmark(),
                ],
              ),
            ],
          ),
        ),
      ),
    );

    for (final version in _modernVersions) {
      if (!_showAllChanges && itemNumber > _initialItemsToShow) break;
      final onlyHotfixes = !_showAllChanges && version.onlyHotfixesFor(widget.previousBuild);
      for (final card in version.cardsFor(_showAllChanges ? null : widget.previousBuild)) {
        if (itemNumber > 1) {
          itemList.add(
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 24, horizontal: 50),
              child: Divider(thickness: 1, color: Colors.blueGrey),
            ),
          );
        }
        itemList.add(_ModernVersionCard(version: card));
        itemNumber++;
      }
      if (onlyHotfixes) {
        itemNumber = _initialItemsToShow + 1;
        break;
      }
    }

    for (final entry in _changeLogItems.entries) {
      if (_showAllChanges || itemNumber <= _initialItemsToShow) {
        if (itemNumber > 1) {
          itemList.add(
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 24, horizontal: 50),
              child: Divider(thickness: 1, color: Colors.blueGrey),
            ),
          );
        }
        itemList.add(
          Padding(
            padding: const EdgeInsets.only(),
            child: Text(entry.key.version, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          ),
        );
        itemList.add(
          Padding(
            padding: const EdgeInsets.only(bottom: 15),
            child: Text(entry.key.date, style: const TextStyle(fontSize: 11)),
          ),
        );

        // Hotfix lines, if there are any
        for (final hotfix in entry.key.hotfixes) {
          itemList.add(
            Padding(
              padding: const EdgeInsets.fromLTRB(7, 10, 10, 10),
              child: Row(
                children: <Widget>[
                  const Icon(Icons.local_fire_department, color: Colors.orange, size: 20),
                  const Padding(padding: EdgeInsets.only(right: 12)),
                  Flexible(child: Text(hotfix)),
                ],
              ),
            ),
          );
        }

        // All other lines
        for (final feat in entry.value) {
          // Add other widget (such as enable/disable)
          if (feat is Widget) {
            itemList.add(feat);
            continue;
          }

          String featDescription = feat is ComplexFeature ? feat.text : feat;
          itemList.add(
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 10, 10, 10),
              child: Row(
                children: <Widget>[
                  _pdaIcon(),
                  const Padding(padding: EdgeInsets.only(right: 12)),
                  Flexible(
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Flexible(child: Text(featDescription)),
                        if (feat is ComplexFeature && feat.explanation != null) _complexFeatureToast(feat),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        }
        itemNumber++;
      }
    }

    if (!_showAllChanges && _changeLogItems.length >= _initialItemsToShow) {
      itemList.add(
        Padding(
          padding: const EdgeInsets.only(top: 24.0),
          child: Column(
            children: [
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 50.0),
                child: Divider(thickness: 1, color: Colors.blueGrey),
              ),
              const SizedBox(height: 16),
              TextButton(
                onPressed: () {
                  setState(() {
                    _showAllChanges = true;
                  });
                },
                child: const Text('Show earlier changes...', style: TextStyle(color: Colors.blue, fontSize: 15)),
              ),
            ],
          ),
        ),
      );
    }
    return itemList;
  }

  /// If [secondsToShow] is null, the close button will be always shown
  Padding _complexFeatureToast(ComplexFeature feat) {
    return Padding(
      padding: const EdgeInsets.only(left: 5),
      child: GestureDetector(
        child: const Icon(Icons.info_outline),
        onTap: () {
          toastification.show(
            closeOnClick: true,
            alignment: Alignment.center,
            title: Padding(padding: const EdgeInsets.all(8.0), child: Text(feat.explanation!, maxLines: 100)),
            autoCloseDuration: feat.secondsToShow == null ? null : Duration(seconds: feat.secondsToShow!),
            animationDuration: const Duration(milliseconds: 200),
            showProgressBar: false,
            style: ToastificationStyle.flat,
            closeButton: ToastCloseButton(
              showType: feat.closeButton || feat.secondsToShow == null
                  ? CloseButtonShowType.always
                  : CloseButtonShowType.none,
            ),
            icon: const Icon(Icons.info_outline),
            borderSide: BorderSide(width: 1, color: Colors.grey[700]!),
          );
        },
      ),
    );
  }

  Widget _pdaIcon() {
    return const Padding(
      padding: EdgeInsets.only(right: 4),
      child: SizedBox(height: 18, width: 18, child: ImageIcon(AssetImage('images/icons/pda_icon.png'))),
    );
  }
}

class _ModernVersionCard extends StatelessWidget {
  final _MVersion version;

  const _ModernVersionCard({required this.version});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final theme = context.watch<ThemeProvider>();
    final accent = theme.getTextColor(isDark ? const Color(0xFF64B5F6) : const Color(0xFF1565C0));
    final dateColor = isDark ? Colors.grey[400] : Colors.grey[600];
    final contributors = version.contributors;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Center(
          child: Container(
            margin: const EdgeInsets.only(bottom: 6),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 7),
            decoration: BoxDecoration(
              border: Border.all(color: accent.withValues(alpha: 0.4), width: 1.2),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  version.version,
                  style: TextStyle(color: accent, fontSize: 18, fontWeight: FontWeight.bold),
                ),
                Text(version.date, style: TextStyle(color: dateColor, fontSize: 12)),
              ],
            ),
          ),
        ),
        for (final notice in version.notices) _NoticeLine(text: notice),
        for (final section in version.sections) _ModernSectionTile(section: section, contributors: contributors),
        _ContributorsFooter(contributors: contributors),
      ],
    );
  }
}

class _NoticeLine extends StatelessWidget {
  final String text;

  const _NoticeLine({required this.text});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 4, 4, 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.only(top: 1),
            child: Icon(Icons.local_fire_department, color: Colors.orange, size: 20),
          ),
          const SizedBox(width: 10),
          Expanded(child: Text(text, style: const TextStyle(fontSize: 15, height: 1.4))),
        ],
      ),
    );
  }
}

class _ModernSectionTile extends StatelessWidget {
  final _MSection section;
  final List<String> contributors;

  const _ModernSectionTile({required this.section, required this.contributors});

  @override
  Widget build(BuildContext context) {
    final visibleItems = section.items.where((i) => i.visibleOnThisPlatform).toList();
    if (visibleItems.isEmpty) return const SizedBox.shrink();

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accent = context.watch<ThemeProvider>().getTextColor(_sectionAccent(section.color, isDark));

    return Theme(
      data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
      child: ExpansionTile(
        initiallyExpanded: true,
        tilePadding: const EdgeInsets.symmetric(horizontal: 4),
        leading: Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(
            color: accent.withValues(alpha: isDark ? 0.20 : 0.12),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(section.icon, size: 19, color: accent),
        ),
        title: Text(
          section.title,
          style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: accent),
        ),
        childrenPadding: const EdgeInsets.only(left: 6, right: 4, bottom: 8),
        children: [
          for (final item in visibleItems)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: item.detail == null
                  ? Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _AuthorDot(author: item.author, contributors: contributors),
                        Expanded(child: Text(item.description, style: const TextStyle(fontSize: 15, height: 1.4))),
                        if (item.feedbackNumber != null) _FeedbackNumber(number: item.feedbackNumber!, color: accent),
                      ],
                    )
                  : _FlipItem(item: item, contributors: contributors, accent: accent),
            ),
        ],
      ),
    );
  }
}

class _FlipItem extends StatefulWidget {
  final _MItem item;
  final List<String> contributors;
  final Color accent;

  const _FlipItem({required this.item, required this.contributors, required this.accent});

  @override
  State<_FlipItem> createState() => _FlipItemState();
}

class _FlipItemState extends State<_FlipItem> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 450),
  );

  void _flip() {
    if (_controller.isAnimating) return;
    _controller.value < 0.5 ? _controller.forward() : _controller.reverse();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.item.pinned) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [_front(pinned: true), const SizedBox(height: 8), _back(pinned: true)],
      );
    }
    return AnimatedSize(
      duration: const Duration(milliseconds: 250),
      alignment: Alignment.topCenter,
      curve: Curves.easeOut,
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          final showFront = _controller.value < 0.5;
          final transform = Matrix4.identity()
            ..setEntry(3, 2, 0.0012)
            ..rotateY(_controller.value * pi);
          return Transform(
            alignment: Alignment.center,
            transform: transform,
            child: showFront
                ? _front()
                : Transform(alignment: Alignment.center, transform: Matrix4.identity()..rotateY(pi), child: _back()),
          );
        },
      ),
    );
  }

  Widget _front({bool pinned = false}) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _AuthorDot(author: widget.item.author, contributors: widget.contributors),
        Expanded(child: Text(widget.item.description, style: const TextStyle(fontSize: 15, height: 1.4))),
        if (widget.item.feedbackNumber != null)
          _FeedbackNumber(number: widget.item.feedbackNumber!, color: widget.accent),
        if (!pinned)
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: _flip,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
              child: Icon(Icons.info_outline, size: 22, color: widget.accent),
            ),
          ),
      ],
    );
  }

  Widget _back({bool pinned = false}) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: pinned ? null : _flip,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: widget.accent.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: widget.accent.withValues(alpha: 0.4)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(widget.item.detail!, style: const TextStyle(fontSize: 14, height: 1.4)),
                  if (widget.item.docUrl != null) ...[
                    const SizedBox(height: 12),
                    GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => context.read<WebViewProvider>().openBrowserPreference(
                        context: context,
                        url: widget.item.docUrl!,
                        browserTapType: BrowserTapType.short,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.menu_book_outlined, size: 16, color: widget.accent),
                          const SizedBox(width: 6),
                          Text(
                            "Read the documentation",
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                              color: widget.accent,
                              decoration: TextDecoration.underline,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  if (widget.item.diagrams.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    FeatureDiagram(scenes: widget.item.diagrams),
                  ],
                  if (widget.item.images.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    _ChangelogImages(images: widget.item.images),
                  ],
                ],
              ),
            ),
            if (!pinned) ...[const SizedBox(width: 8), Icon(Icons.close, size: 18, color: widget.accent)],
          ],
        ),
      ),
    );
  }
}

class _FeedbackNumber extends StatelessWidget {
  final int number;
  final Color color;

  const _FeedbackNumber({required this.number, required this.color});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => context.read<WebViewProvider>().openBrowserPreference(
        context: context,
        url: 'https://feedback.tornpda.com/n/$number',
        browserTapType: BrowserTapType.short,
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
        child: Text(
          '#$number',
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.bold,
            color: color,
            decoration: TextDecoration.underline,
          ),
        ),
      ),
    );
  }
}

class _ChangelogImages extends StatefulWidget {
  final List<_MImage> images;

  const _ChangelogImages({required this.images});

  @override
  State<_ChangelogImages> createState() => _ChangelogImagesState();
}

class _ChangelogImagesState extends State<_ChangelogImages> {
  final _controller = PageController();
  Timer? _timer;
  int _page = 0;

  @override
  void initState() {
    super.initState();
    if (widget.images.length < 2) return;
    _timer = Timer.periodic(const Duration(seconds: 4), (_) {
      if (!_controller.hasClients) return;
      final next = (_page + 1) % widget.images.length;
      _controller.animateToPage(next, duration: const Duration(milliseconds: 400), curve: Curves.easeInOut);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final ink = Theme.of(context).textTheme.bodyMedium?.color ?? Colors.grey;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          height: 130,
          child: PageView.builder(
            controller: _controller,
            itemCount: widget.images.length,
            onPageChanged: (page) => setState(() => _page = page),
            itemBuilder: (_, index) {
              final image = widget.images[index];
              return Image.asset(isDark ? image.dark ?? image.light : image.light, fit: BoxFit.contain);
            },
          ),
        ),
        if (widget.images.length > 1) ...[
          const SizedBox(height: 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: List.generate(
              widget.images.length,
              (index) => Container(
                width: 6,
                height: 6,
                margin: const EdgeInsets.symmetric(horizontal: 3),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: ink.withValues(alpha: index == _page ? 0.8 : 0.25),
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _AuthorDot extends StatelessWidget {
  final String author;
  final List<String> contributors;

  const _AuthorDot({required this.author, required this.contributors});

  @override
  Widget build(BuildContext context) {
    final color = context.watch<ThemeProvider>().getTextColor(_colorFor(author, contributors));
    return Padding(
      padding: const EdgeInsets.only(top: 6, right: 10),
      child: Tooltip(
        message: author,
        child: Container(
          width: 9,
          height: 9,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
      ),
    );
  }
}

class _ContributorsFooter extends StatelessWidget {
  final List<String> contributors;

  const _ContributorsFooter({required this.contributors});

  @override
  Widget build(BuildContext context) {
    if (contributors.isEmpty) return const SizedBox.shrink();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final labelColor = isDark ? Colors.grey[400] : Colors.grey[600];
    final keyValid = Get.isRegistered<UserController>() && Get.find<UserController>().isApiKeyValid;

    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 18, 4, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.favorite, size: 15, color: labelColor),
              const SizedBox(width: 7),
              Text(
                'Contributors',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: labelColor, letterSpacing: 0.5),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [for (final name in contributors) _contributorChip(context, name, isDark, keyValid)],
          ),
        ],
      ),
    );
  }

  Widget _contributorChip(BuildContext context, String name, bool isDark, bool keyValid) {
    final color = context.watch<ThemeProvider>().getTextColor(_colorFor(name, contributors));
    final xid = _contributorXids[name];
    final tappable = keyValid && xid != null;

    final chip = Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: isDark ? 0.18 : 0.12),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.5)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 7),
          Text(
            name,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: color,
              decoration: tappable ? TextDecoration.underline : null,
              decorationColor: color,
            ),
          ),
        ],
      ),
    );

    if (!tappable) return chip;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => context.read<WebViewProvider>().openBrowserPreference(
        context: context,
        url: 'https://www.torn.com/profiles.php?XID=$xid',
        browserTapType: BrowserTapType.short,
      ),
      child: chip,
    );
  }
}

class _SlideGradient extends GradientTransform {
  final double slide;

  const _SlideGradient(this.slide);

  @override
  Matrix4 transform(Rect bounds, {TextDirection? textDirection}) =>
      Matrix4.translationValues(bounds.width * slide, 0, 0);
}

// La rojigualda... :)
class _AnimatedChangelogWordmark extends StatefulWidget {
  const _AnimatedChangelogWordmark();

  @override
  State<_AnimatedChangelogWordmark> createState() => _AnimatedChangelogWordmarkState();
}

class _AnimatedChangelogWordmarkState extends State<_AnimatedChangelogWordmark> with SingleTickerProviderStateMixin {
  static const _flagRed = Color(0xFFC60B1E);
  static const _flagGold = Color(0xFFFFC400);
  static const _style = TextStyle(fontSize: 24, fontWeight: FontWeight.w800, letterSpacing: 1.5, color: Colors.white);

  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: const Duration(seconds: 10))..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.watch<ThemeProvider>();
    if (theme.accesibilityNoTextColors) {
      return Text('CHANGELOG', style: _style.copyWith(color: theme.mainText));
    }

    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        final gradient = LinearGradient(
          colors: const [_flagRed, _flagGold, _flagRed],
          stops: const [0.0, 0.5, 1.0],
          tileMode: TileMode.repeated,
          transform: _SlideGradient(_controller.value),
        );
        return ShaderMask(shaderCallback: (bounds) => gradient.createShader(bounds), child: child);
      },
      child: const Text('CHANGELOG', style: _style),
    );
  }
}
