// ignore_for_file: non_constant_identifier_names

import 'dart:async';
import 'dart:developer';

// ignore: depend_on_referenced_packages
import 'package:chopper/chopper.dart' as chopper;
import 'package:get/get.dart';
import 'package:torn_pda/models/api_v2/torn_v2.enums.swagger.dart' as enums;
import 'package:torn_pda/models/api_v2/torn_v2.swagger.dart';
import 'package:torn_pda/models/appwidget/appwidget_lists.dart' show appWidgetListLimit;
import 'package:torn_pda/models/chat/chat_faction_headlines.dart';
import 'package:torn_pda/models/inventory/inventory_v2_model.dart';
import 'package:torn_pda/models/json_values.dart';
import 'package:torn_pda/models/player_list_page.dart';
import 'package:torn_pda/models/profile/other_profile_model/other_profile_pda.dart';
import 'package:torn_pda/models/profile/own_profile_misc.dart';
import 'package:torn_pda/models/profile/own_profile_model.dart' show TornMessage;
import 'package:torn_pda/providers/api/api_caller.dart';
import 'package:torn_pda/providers/api/api_utils.dart';
import 'package:torn_pda/utils/travel/travel_times.dart';

String apiV2LegacyRequests = "";

class ApiCallsV2 {
  /// Get item market listings
  /// PAYLOAD
  /// Required "id": Item id
  /// Optional "bonus": Used to filter weapons with a specific bonus.
  /// Optional "offset"
  static Future<dynamic> getMarketItemApi_v2({required Map<String, dynamic> payload}) async {
    final apiCaller = Get.find<ApiCallerController>();
    final apiResponse = await apiCaller.enqueueApiCall<MarketItemMarketResponse>(
      apiSelection_v2: ApiSelection_v2.marketItem,
      apiCall: (client, apiKey) {
        return client.marketIdItemmarketGet(id: payload["id"], bonus: payload["bonus"]);
      },
    );
    return apiResponse;
  }

  static Future<dynamic> getItemHistory_v2({required int itemId, int limit = 1000}) async {
    final apiCaller = Get.find<ApiCallerController>();
    final apiResponse = await apiCaller.enqueueApiCall<dynamic>(
      apiSelection_v2: ApiSelection_v2.marketItem,
      apiCall: (client, apiKey) => client.client.send<dynamic, dynamic>(
        chopper.Request(
          'GET',
          Uri.parse('/market/$itemId/itemhistory'),
          client.client.baseUrl,
          parameters: {'limit': '$limit', 'comment': 'PDA-App', 'legacy': apiV2LegacyRequests},
        ),
      ),
    );
    return apiResponse is ApiError ? apiResponse : _deepCastJson(apiResponse);
  }

  static Future<dynamic> getUserMarketItemsApi_v2() async {
    final apiCaller = Get.find<ApiCallerController>();
    final apiResponse = await apiCaller.enqueueApiCall<UserItemMarketResponse>(
      apiSelection_v2: ApiSelection_v2.marketItem,
      apiCall: (client, apiKey) {
        return client.userItemmarketGet();
      },
    );
    return apiResponse;
  }

  /// Returns [ProfileMiscResult], [ApiError] or null
  static Future<dynamic> getUserProfileMiscAndMarket_v2({
    bool includeOrganizedCrime = false,
    bool includeVirus = false,
    bool includeMessages = false,
    BadFieldCallback? onBadField,
  }) async {
    final apiCaller = Get.find<ApiCallerController>();
    final apiResponse = await apiCaller.enqueueApiCall<dynamic>(
      apiSelection_v2: ApiSelection_v2.userProfileMisc,
      apiCall: (client, apiKey) {
        return client.userGet(
          selections:
              "money,education,workstats,battlestats,jobpoints,properties,skills,bazaar,itemmarket,perks"
              "${includeOrganizedCrime ? ",organizedcrime" : ""}"
              "${includeVirus ? ",virus" : ""}"
              "${includeMessages ? ",messages" : ""}",
        );
      },
    );

    if (apiResponse is ApiError) return apiResponse;
    return parseProfileMisc(
      apiResponse as Map<String, dynamic>,
      includeOrganizedCrime: includeOrganizedCrime,
      includeVirus: includeVirus,
      onBadField: onBadField,
    );
  }

  static ProfileMiscResult? parseProfileMisc(
    Map<String, dynamic> apiResponse, {
    bool includeOrganizedCrime = false,
    bool includeVirus = false,
    BadFieldCallback? onBadField,
  }) {
    try {
      final ownProfileMisc = OwnProfileMisc.fromJson(apiResponse, onBadField: onBadField);

      UserItemMarketResponse? market;
      try {
        final raw = _deepCastJson(apiResponse["itemmarket"]);
        if (raw is List) {
          market = UserItemMarketResponse(
            itemmarket: raw.map((e) => UserItemMarketListing.fromJson(e as Map<String, dynamic>)).toList(),
            // Not paginated
            metadata: const RequestMetadataWithLinks(links: RequestLinks(next: null, prev: null)),
          );
        }
      } catch (e) {
        log("Error converting misc itemmarket node: $e");
      }

      UserOrganizedCrimeResponse? oc;
      if (includeOrganizedCrime) {
        for (final key in const ["organizedCrime", "organizedcrime"]) {
          if (apiResponse.containsKey(key)) {
            final node = apiResponse[key];
            if (!_isSelectionError(node)) {
              oc = UserOrganizedCrimeResponse(organizedCrime: _deepCastJson(node));
            }
            break;
          }
        }
      }

      bool virusResolved = false;
      UserVirus? virus;
      if (includeVirus && apiResponse.containsKey("virus")) {
        final node = apiResponse["virus"];
        if (!_isSelectionError(node)) {
          try {
            if (node != null) virus = UserVirus.fromJson(_deepCastJson(node) as Map<String, dynamic>);
            virusResolved = true;
          } catch (_) {
            onBadField?.call("virus", jsonTypeName(node));
          }
        }
      }

      double? travelTimeReduction;
      final perksNode = _deepCastJson(apiResponse["perks"]);
      if (perksNode is Map && perksNode.values.any((list) => list is List)) {
        travelTimeReduction = TravelTimes.parseReduction([
          for (final list in perksNode.values)
            if (list is List) ...list,
        ]);
      }

      return ProfileMiscResult(
        ownProfileMisc,
        market,
        oc,
        virusResolved,
        virus,
        travelTimeReduction: travelTimeReduction,
        messages: JsonReader(apiResponse, onBadField: onBadField).list("messages", TornMessage.fromJson),
      );
    } catch (e, trace) {
      log("Error converting V2 OwnProfileMisc: $e, $trace");
      return null;
    }
  }

  /// Get the user's inventory for a single category (see InventoryProvider.apiCategories)
  /// [withDisplay] adds one display call
  /// Returns [InventoryV2Category], [ApiError] or null
  static Future<dynamic> getUserInventory_v2({required String cat, bool withDisplay = false}) async {
    final apiCaller = Get.find<ApiCallerController>();
    final List<InventoryV2Item> items = [];
    List<InventoryV2DisplayItem>? display;
    int timestamp = 0;
    int offset = 0;

    // Torn pages at 250
    while (true) {
      final int currentOffset = offset;
      final apiResponse = await apiCaller.enqueueApiCall<dynamic>(
        apiSelection_v2: ApiSelection_v2.userInventory,
        apiCall: (client, apiKey) {
          return client.userGet(
            selections: "inventory",
            cat: cat,
            limit: 250,
            offset: currentOffset,
          );
        },
      );

      if (apiResponse is ApiError) return apiResponse;

      try {
        final body = _deepCastJson(apiResponse) as Map<String, dynamic>;
        final node = body["inventory"];
        if (_isSelectionError(node) || node is! Map<String, dynamic>) return null;

        final page = InventoryV2Category.fromJson(node);
        items.addAll(page.items);
        if (page.timestamp > 0) timestamp = page.timestamp;

        final metadata = body["_metadata"];
        final links = metadata is Map<String, dynamic> ? metadata["links"] : null;
        final next = links is Map<String, dynamic> ? links["next"] : null;
        if (next == null || page.items.isEmpty) break;
        offset = currentOffset + page.items.length;
      } catch (e, trace) {
        log("Error converting V2 InventoryV2Category: $e, $trace");
        return null;
      }
    }

    if (withDisplay) {
      final displayResponse = await apiCaller.enqueueApiCall<dynamic>(
        apiSelection_v2: ApiSelection_v2.userInventory,
        apiCall: (client, apiKey) => client.userGet(selections: "display"),
      );
      try {
        final node = displayResponse is ApiError ? null : _deepCastJson(displayResponse)["display"];
        final rows = node is Map ? node["items"] : node;
        if (rows is List) {
          display = rows.whereType<Map<String, dynamic>>().map(InventoryV2DisplayItem.fromJson).toList();
        }
      } catch (e, trace) {
        log("Error converting V2 InventoryV2DisplayItem: $e, $trace");
      }
    }

    return InventoryV2Category(items: items, timestamp: timestamp, display: display);
  }

  /// List of [TornMessage], [ApiError] or null if unreadable
  static Future<dynamic> getUserMessages_v2({BadFieldCallback? onBadField}) async {
    final apiResponse = await Get.find<ApiCallerController>().enqueueApiCall<dynamic>(
      apiSelection_v2: ApiSelection_v2.userMessages,
      apiCall: (client, apiKey) => client.userGet(selections: "messages"),
    );
    if (apiResponse is ApiError) return apiResponse;
    return JsonReader(apiResponse as Map, onBadField: onBadField).list("messages", TornMessage.fromJson);
  }

  /// Get the current virus coding information (item being programmed and `until` timestamp).
  /// Returns the [UserVirus] object, `null` when no virus is being programmed, or an [ApiError]
  static Future<dynamic> getUserVirus_v2() async {
    final apiCaller = Get.find<ApiCallerController>();
    final apiResponse = await apiCaller.enqueueApiCall<UserVirusResponse>(
      apiSelection_v2: ApiSelection_v2.userVirus,
      apiCall: (client, apiKey) {
        return client.userVirusGet();
      },
    );

    if (apiResponse is ApiError) return apiResponse;
    try {
      if (apiResponse is UserVirusResponse) {
        if (apiResponse.virus == null) return null;
        return UserVirus.fromJson(apiResponse.virus as Map<String, dynamic>);
      }
      if (apiResponse is Map<String, dynamic>) {
        final virus = apiResponse["virus"];
        if (virus == null) return null;
        return UserVirus.fromJson(virus as Map<String, dynamic>);
      }
      return null;
    } catch (e, trace) {
      log("Error converting V2 UserVirus: $e, $trace");
      return null;
    }
  }

  static Future<dynamic> getOtherUserProfile_v2({required Map<String, dynamic> payload}) async {
    final apiCaller = Get.find<ApiCallerController>();
    final apiResponse = await apiCaller.enqueueApiCall<dynamic>(
      apiSelection_v2: ApiSelection_v2.otherUserProfile,
      apiCall: (client, apiKey) {
        return client.userGet(
          id: payload["id"],
          selections: "profile,personalstats,faction,job,icons",
          cat: "all",
        );
      },
    );

    if (apiResponse is ApiError) return null;
    try {
      final otherProfile = OtherProfilePDA.fromJson(apiResponse as Map<String, dynamic>);
      return otherProfile;
    } catch (e, trace) {
      log("Error converting V2 OtherProfilePDA: $e, $trace");
      return null;
    }
  }

  static Future<FactionBasic?> getOwnFactionBasic_v2() async {
    final apiCaller = Get.find<ApiCallerController>();
    final apiResponse = await apiCaller.enqueueApiCall<dynamic>(
      apiSelection_v2: ApiSelection_v2.factionBasic,
      apiCall: (client, apiKey) {
        return client.factionBasicGet();
      },
    );
    return apiResponse is FactionBasicResponse ? apiResponse.basic : null;
  }

  /// Response or ApiError
  static Future<Object?> getOwnFactionNews_v2() async {
    final apiCaller = Get.find<ApiCallerController>();
    return apiCaller.enqueueApiCall<dynamic>(
      apiSelection_v2: ApiSelection_v2.factionNews,
      apiCall: (client, apiKey) {
        return client.factionNewsGet(cat: enums.FactionNewsCategory.main, limit: 50);
      },
    );
  }

  /// Returns [List<ChatFactionHeadline>], [ApiError] or null
  static Future<Object?> getFactionHeadlines_v2() async {
    final apiCaller = Get.find<ApiCallerController>();
    final apiResponse = await apiCaller.enqueueApiCall<dynamic>(
      apiSelection_v2: ApiSelection_v2.factionHeadlines,
      apiCall: (client, apiKey) => client.client.send<dynamic, dynamic>(
        chopper.Request(
          'GET',
          Uri.parse('/faction/headlines'),
          client.client.baseUrl,
          parameters: {'striptags': 'true', 'comment': 'PDA-App'},
        ),
      ),
    );
    if (apiResponse is ApiError) return apiResponse;
    final body = _deepCastJson(apiResponse);
    return body is Map<String, dynamic> ? ChatFactionHeadline.parse(body) : null;
  }

  static Future<dynamic> getTornCalendar_v2() async {
    final apiCaller = Get.find<ApiCallerController>();
    final apiResponse = await apiCaller.enqueueApiCall<dynamic>(
      apiSelection_v2: ApiSelection_v2.tornCalendar,
      apiCall: (client, apiKey) {
        return client.tornCalendarGet();
      },
    );

    if (apiResponse is TornCalendarResponse) {
      return apiResponse;
    }

    log("Error converting V2 TornCalendarModel");
    return null;
  }

  static Future<UserCalendarResponse?> getUserCalendar_v2() async {
    final apiCaller = Get.find<ApiCallerController>();
    final apiResponse = await apiCaller.enqueueApiCall<UserCalendarResponse>(
      apiSelection_v2: ApiSelection_v2.userCalendar,
      apiCall: (client, apiKey) {
        return client.userCalendarGet();
      },
    );

    if (apiResponse is UserCalendarResponse) {
      return apiResponse;
    }

    log("Error converting V2 UserCalendarResponse");
    return null;
  }

  static Future<dynamic> getUserOC2Crime_v2() async {
    final apiCaller = Get.find<ApiCallerController>();
    final apiResponse = await apiCaller.enqueueApiCall<dynamic>(
      apiSelection_v2: ApiSelection_v2.oc2UserCrime,
      apiCall: (client, apiKey) {
        return client.userOrganizedcrimeGet();
      },
    );

    if (apiResponse is UserOrganizedCrimeResponse) {
      return apiResponse;
    }

    log("No OC2 crime found");
    return null;
  }

  /// Returns [PlayerListPage], [ApiError] or null
  static Future<dynamic> getUserTargetsList_v2({int limit = 50, int offset = 0, enums.ApiSortAsc? sort}) {
    return _getPlayerList_v2(ApiSelection_v2.userTargetsList, cat: 'targets', limit: limit, offset: offset, sort: sort);
  }

  static Future<PlayerListPage?> getUserFriendsList_v2({int offset = 0}) async {
    final apiResponse = await _getPlayerList_v2(ApiSelection_v2.userFriendsList, cat: 'friends', offset: offset);
    return apiResponse is PlayerListPage ? apiResponse : null;
  }

  static Future<dynamic> _getPlayerList_v2(
    ApiSelection_v2 selection, {
    required String cat,
    int limit = 50,
    int offset = 0,
    enums.ApiSortAsc? sort,
  }) async {
    final apiCaller = Get.find<ApiCallerController>();
    final apiResponse = await apiCaller.enqueueApiCall<dynamic>(
      apiSelection_v2: selection,
      apiCall: (client, apiKey) {
        final request = chopper.Request(
          'GET',
          Uri.parse('/user/playerlists'),
          client.client.baseUrl,
          parameters: {
            'cat': cat,
            'limit': limit,
            'offset': offset,
            'sort': ?sort?.value,
            'comment': 'PDA-App',
            'legacy': apiV2LegacyRequests,
          },
        );
        return client.client.send<dynamic, dynamic>(request);
      },
    );
    if (apiResponse is ApiError) return apiResponse;
    return PlayerListPage.fromJson(_deepCastJson(apiResponse));
  }

  /// Widget call without Getx
  static Future<dynamic> getAppWidgetUser_v2({
    required String selections,
    required String apiKey,
    int limit = appWidgetListLimit,
  }) async {
    final apiResponse = await ApiCallerController().enqueueApiCall<dynamic>(
      apiSelection_v2: ApiSelection_v2.appWidget,
      forcedApiKey: apiKey,
      apiCall: (client, apiKey) {
        return client.userGet(selections: selections, limit: limit, striptags: enums.ApiStripTags.$true);
      },
    );
    return apiResponse is ApiError ? apiResponse : _deepCastJson(apiResponse);
  }

  static Future<dynamic> getAppWidgetStock_v2({required int stockId, required String apiKey}) async {
    final apiResponse = await ApiCallerController().enqueueApiCall<dynamic>(
      apiSelection_v2: ApiSelection_v2.appWidget,
      forcedApiKey: apiKey,
      apiCall: (client, apiKey) {
        final request = chopper.Request(
          'GET',
          Uri.parse('/torn/$stockId/stocks'),
          client.client.baseUrl,
          parameters: {'comment': 'PDA-App', 'legacy': apiV2LegacyRequests},
        );
        return client.client.send<dynamic, dynamic>(request);
      },
    );
    return apiResponse is ApiError ? apiResponse : _deepCastJson(apiResponse);
  }

  static Future<dynamic> searchUsers_v2({required Map<String, String> query}) async {
    final apiResponse = await Get.find<ApiCallerController>().enqueueApiCall<dynamic>(
      apiSelection_v2: ApiSelection_v2.userSearch,
      apiCall: (client, apiKey) => client.client.send<dynamic, dynamic>(
        chopper.Request(
          'GET',
          Uri.parse('/user/search'),
          client.client.baseUrl,
          parameters: {...query, 'comment': 'PDA-App'},
        ),
      ),
    );
    return apiResponse is ApiError ? apiResponse : _deepCastJson(apiResponse);
  }
}

/// Torn can answer a single selection with {code, error} instead of the data, and only
/// the top level error is checked elsewhere
bool _isSelectionError(dynamic node) => node is Map && node.containsKey('code') && node.containsKey('error');

/// Nested nodes can arrive as `Map<dynamic, dynamic>`, which the swagger parsers reject
dynamic _deepCastJson(dynamic node) {
  if (node is Map) return node.map((k, v) => MapEntry(k.toString(), _deepCastJson(v)));
  if (node is List) return node.map(_deepCastJson).toList();
  return node;
}

class ProfileMiscResult {
  final OwnProfileMisc misc;
  final UserItemMarketResponse? itemmarket;
  final UserOrganizedCrimeResponse? organizedCrime;
  final bool virusResolved; // if false, the virus below means nothing
  final UserVirus? virus; // null means nothing being programmed
  final double? travelTimeReduction; // null when perks did not come
  final List<TornMessage>? messages;
  ProfileMiscResult(
    this.misc,
    this.itemmarket,
    this.organizedCrime,
    this.virusResolved,
    this.virus, {
    this.travelTimeReduction,
    this.messages,
  });
}
