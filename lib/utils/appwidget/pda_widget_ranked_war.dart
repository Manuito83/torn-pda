import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:home_widget/home_widget.dart';
import 'package:intl/intl.dart';
import 'package:torn_pda/models/chaining/ranked_wars_model.dart';
import 'package:torn_pda/models/profile/own_profile_basic.dart';
import 'package:torn_pda/providers/api/api_v1_calls.dart';
import 'package:torn_pda/utils/background_prefs.dart';

/// Fetches Ranked War data and persists it for the Ranked War widget.
/// Called from:
/// - fetchAndPersistWidgetData (only if the Ranked War widget is installed)
/// Purpose: Find a relevant upcoming/active war for the user’s faction and store a compact snapshot.
Future<void> refreshRankedWarWidgetData(String savedUserRaw, String apiKey) async {
  OwnProfileBasic user;
  try {
    user = ownProfileBasicFromJson(savedUserRaw);
  } catch (e) {
    user = OwnProfileBasic();
  }
  final dynamic warResponse = await ApiCallsV1.getAppWidgetRankedWars(forcedApiKey: apiKey);

  // Get the faction ID to be used for the check
  int? factionIdForCheck = user.faction?.factionId;

  // --- DEBUG: RANKED WAR WIDGET ---
  if (kDebugMode) {
    factionIdForCheck = 52726;
  }
  // --- END DEBUG ---

  bool warFound = false;
  bool finishedWarFound = false;
  if (warResponse is RankedWarsModel && factionIdForCheck != null) {
    final ts = DateTime.now().millisecondsSinceEpoch;
    RankedWar? finishedWar;
    for (final warMap in warResponse.rankedwars!.entries) {
      if (warMap.value.factions!.containsKey(factionIdForCheck.toString())) {
        final war = warMap.value;
        final warStarts = war.war!.start! * 1000;
        final warEnds = war.war!.end! * 1000;

        final bool warIsUpcoming = warStarts > ts;
        final bool warIsActive = warStarts < ts && war.war!.end == 0;
        final bool warIsFinished = war.war!.end != 0 && (ts - warEnds < 48 * 3600 * 1000);

        WarFaction playerFaction = WarFaction();
        WarFaction enemyFaction = WarFaction();
        war.factions!.forEach((id, factionData) {
          if (id == factionIdForCheck.toString()) {
            playerFaction = factionData;
          } else {
            enemyFaction = factionData;
          }
        });

        if (warIsUpcoming || warIsActive) {
          warFound = true;
          HomeWidget.saveWidgetData<bool>('rw_widget_visibility', true);

          if (warIsUpcoming) {
            HomeWidget.saveWidgetData<String>('rw_state', 'upcoming');
            final timeDifference = DateTime.fromMillisecondsSinceEpoch(warStarts).difference(DateTime.now());
            String countdown;
            if (timeDifference.inMinutes < 15) {
              if (Platform.isIOS) {
                countdown = "About to start!";
              } else {
                countdown = "about to start!";
              }
            } else if (timeDifference.inMinutes < 45) {
              if (Platform.isIOS) {
                countdown = "Less than 1h!";
              } else {
                countdown = "in less than 1h!";
              }
            } else {
              String twoDigits(int n) => n.toString().padLeft(2, "0");
              if (timeDifference.inDays > 0) {
                if (Platform.isIOS) {
                  countdown = '${timeDifference.inDays}d ${twoDigits(timeDifference.inHours.remainder(24))}h';
                } else {
                  countdown = 'in ${timeDifference.inDays}d ${twoDigits(timeDifference.inHours.remainder(24))}h';
                }
              } else {
                if (Platform.isIOS) {
                  countdown = '${twoDigits(timeDifference.inHours)}h';
                } else {
                  countdown = 'in ${twoDigits(timeDifference.inHours)}h';
                }
              }
              countdown = countdown.replaceAll("0d ", "");
            }
            HomeWidget.saveWidgetData<String>('rw_countdown_string', countdown);

            final warStartDateTime = DateTime.fromMillisecondsSinceEpoch(warStarts);
            final dateFormat = DateFormat('MMM d, HH:mm');
            // Use same timezone preference as other widget times
            bool timeZoneIsLocal = (await BackgroundPrefs().getDefaultTimeZone()) != 'torn';
            final displayDateTime = timeZoneIsLocal ? warStartDateTime : warStartDateTime.toUtc();
            HomeWidget.saveWidgetData<String>('rw_date_string', dateFormat.format(displayDateTime));

            final bool lessThan24h = warStarts - ts < 86400000;
            HomeWidget.saveWidgetData<bool>('rw_upcoming_soon', lessThan24h);

            HomeWidget.saveWidgetData<String>('rw_player_faction_tag', user.faction!.factionTag);
            HomeWidget.saveWidgetData<String>('rw_enemy_faction_name', enemyFaction.name);
            HomeWidget.saveWidgetData<int>('rw_player_chain', 0);
          } else {
            HomeWidget.saveWidgetData<String>('rw_state', 'active');
            HomeWidget.saveWidgetData<int>('rw_player_score', playerFaction.score);
            HomeWidget.saveWidgetData<int>('rw_enemy_score', enemyFaction.score);
            HomeWidget.saveWidgetData<String>('rw_player_faction_tag', user.faction!.factionTag);
            HomeWidget.saveWidgetData<String>('rw_enemy_faction_name', enemyFaction.name);
            HomeWidget.saveWidgetData<int>('rw_target_score', war.war!.target);
            HomeWidget.saveWidgetData<int>('rw_player_chain', playerFaction.chain ?? 0);
          }
          break;
        } else if (warIsFinished && !finishedWarFound) {
          // Save the most recent finished war within 48h
          finishedWar = war;
          finishedWarFound = true;
        }
      }
    }
    if (!warFound && finishedWarFound && finishedWar != null) {
      HomeWidget.saveWidgetData<bool>('rw_widget_visibility', true);
      HomeWidget.saveWidgetData<String>('rw_state', 'finished');
      WarFaction playerFaction = WarFaction();
      WarFaction enemyFaction = WarFaction();
      finishedWar.factions!.forEach((id, factionData) {
        if (id == factionIdForCheck.toString()) {
          playerFaction = factionData;
        } else {
          enemyFaction = factionData;
        }
      });
      HomeWidget.saveWidgetData<int>('rw_player_score', playerFaction.score);
      HomeWidget.saveWidgetData<int>('rw_enemy_score', enemyFaction.score);
      HomeWidget.saveWidgetData<String>('rw_player_faction_tag', user.faction!.factionTag);
      HomeWidget.saveWidgetData<String>('rw_enemy_faction_name', enemyFaction.name);
      HomeWidget.saveWidgetData<int>('rw_target_score', finishedWar.war!.target);
      // Winner
      String winner = "";
      if (playerFaction.score != null && enemyFaction.score != null) {
        winner = playerFaction.score! > enemyFaction.score! ? playerFaction.name ?? "" : enemyFaction.name ?? "";
      }
      HomeWidget.saveWidgetData<String>('rw_winner', winner);
      // End date
      final warEndDateTime = DateTime.fromMillisecondsSinceEpoch(finishedWar.war!.end! * 1000);
      final dateFormat = DateFormat('MMM d, HH:mm');
      // Use same timezone preference as other widget times
      bool timeZoneIsLocal = (await BackgroundPrefs().getDefaultTimeZone()) != 'torn';
      final displayDateTime = timeZoneIsLocal ? warEndDateTime : warEndDateTime.toUtc();
      HomeWidget.saveWidgetData<String>('rw_end_date_string', dateFormat.format(displayDateTime));
    }
  }
  if (!warFound && !finishedWarFound) {
    HomeWidget.saveWidgetData<bool>('rw_widget_visibility', false);
    HomeWidget.saveWidgetData<int>('rw_player_chain', 0);
  }
}
