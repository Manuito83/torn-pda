import 'dart:async';

// ignore: depend_on_referenced_packages
import 'package:chopper/chopper.dart' as chopper;
import 'package:flutter/foundation.dart';
import 'package:get/get.dart';
import 'package:torn_pda/models/api_v2/torn_v2.enums.swagger.dart' as enums;
import 'package:torn_pda/models/api_v2/torn_v2.swagger.dart';
import 'package:torn_pda/models/chaining/bars_model.dart';
import 'package:torn_pda/models/chat/chat_faction_events.dart';
import 'package:torn_pda/models/chat/chat_faction_roster.dart';
import 'package:torn_pda/models/chat/chat_forum.dart';
import 'package:torn_pda/models/chat/chat_item_price.dart';
import 'package:torn_pda/models/chat/chat_links.dart';
import 'package:torn_pda/models/chat/chat_models.dart';
import 'package:torn_pda/models/chat/chat_status.dart';
import 'package:torn_pda/models/company/employees_model.dart';
import 'package:torn_pda/models/items_model.dart';
import 'package:torn_pda/providers/api/api_caller.dart';
import 'package:torn_pda/providers/api/api_utils.dart';
import 'package:torn_pda/providers/api/api_v1_calls.dart';
import 'package:torn_pda/providers/api/api_v2_calls.dart';
import 'package:torn_pda/providers/chain_status_controller.dart';
import 'package:torn_pda/providers/chat/chat_api_host.dart';
import 'package:torn_pda/providers/user_controller.dart';

class PdaChatApiHost extends ChatApiHost {
  const PdaChatApiHost();

  static const int _maxFriendPages = 3;

  @override
  int get playerId => Get.isRegistered<UserController>() ? Get.find<UserController>().playerId : 0;

  @override
  int? get factionId => Get.isRegistered<UserController>() ? Get.find<UserController>().factionId : null;

  @override
  int? get companyId => Get.isRegistered<UserController>() ? Get.find<UserController>().companyId : null;

  @override
  int? get companyType =>
      Get.isRegistered<UserController>() ? Get.find<UserController>().basic?.job?.companyType : null;

  @override
  String? get ownApiKey => Get.isRegistered<UserController>() ? Get.find<UserController>().apiKey : null;

  @override
  String? get factionName =>
      Get.isRegistered<UserController>() ? Get.find<UserController>().basic?.faction?.factionName : null;

  @override
  ValueListenable<bool>? get apiKeyValid =>
      Get.isRegistered<UserController>() ? _UserKeyValid(Get.find<UserController>()) : null;

  @override
  Future<String?> fetchOwnFactionEmblem() async => (await ApiCallsV2.getOwnFactionBasic_v2())?.tagImage;

  @override
  ({int current, int seconds}) get ownChain {
    if (!Get.isRegistered<ChainStatusController>()) return (current: 0, seconds: 0);
    final chain = Get.find<ChainStatusController>();
    final chaining = chain.statusActive || chain.watcherActive;
    final details = chain.chainModel?.chain;
    return (
      current: chaining && details?.cooldown == 0 ? details?.current ?? 0 : 0,
      seconds: chain.currentSecondsCounter,
    );
  }

  @override
  Stream<int> get apiCallCounts =>
      Get.isRegistered<ApiCallerController>() ? Get.find<ApiCallerController>().callCountStream : const Stream.empty();

  @override
  Future<({Map<String, dynamic>? data, int? errorId})> fetchPlayerProfile(int id, {required String selections}) async {
    final response = await Get.find<ApiCallerController>().enqueueApiCall<dynamic>(
      apiSelection_v2: ApiSelection_v2.otherUserProfile,
      apiCall: (client, apiKey) => client.userGet(id: '$id', selections: selections),
    );
    if (response is ApiError) return (data: null, errorId: response.errorId);
    return (data: response is Map<String, dynamic> ? response : null, errorId: null);
  }

  @override
  Future<({Map<String, dynamic>? data, int? errorId})> fetchBazaar(int sellerId) async {
    if (!Get.isRegistered<ApiCallerController>()) return (data: null, errorId: 999);
    final response = await Get.find<ApiCallerController>().enqueueApiCall(
      apiSelection: ApiSelection_v1.bazaar,
      prefix: '$sellerId',
    );
    if (response is ApiError) return (data: null, errorId: response.errorId ?? 0);
    return (data: response is Map<String, dynamic> ? response : null, errorId: null);
  }

  @override
  Future<Map<String, dynamic>?> fetchTornV2(
    String path, {
    String? selections,
    Map<String, String>? query,
    bool keepError = false,
  }) async {
    final selection = switch (path) {
      _ when path.startsWith('/faction') => ApiSelection_v2.factionBasic,
      _ when path.startsWith('/forum') => ApiSelection_v2.forumThread,
      _ when path.startsWith('/market') => ApiSelection_v2.marketItem,
      _ => ApiSelection_v2.otherUserProfile,
    };
    final response = await Get.find<ApiCallerController>().enqueueApiCall<dynamic>(
      apiSelection_v2: selection,
      apiCall: (client, apiKey) => client.client.send<dynamic, dynamic>(
        chopper.Request(
          'GET',
          Uri.parse(path),
          client.client.baseUrl,
          parameters: {'selections': ?selections, ...?query, 'comment': 'PDA-App'},
        ),
      ),
    );
    if (keepError && response is ApiError) {
      return {
        'error': {'code': response.errorId, 'error': response.errorReason},
      };
    }
    return response is Map<String, dynamic> ? response : null;
  }

  @override
  Future<ChatItemCatalog?> fetchItemsCatalog() async {
    final items = await ApiCallsV1.getItems();
    if (items is! ItemsModel) return null;
    return {
      for (final MapEntry(:key, :value) in items.items?.entries ?? const <MapEntry<String, Item>>[])
        if (int.tryParse(key) case final id?)
          id: ChatCatalogItem(
            name: value.name,
            type: value.type?.name,
            marketValue: value.marketValue,
            description: value.description,
          ),
    };
  }

  @override
  Future<ChatForumThreadInfo?> fetchForumThread(int threadId) async {
    final response = await Get.find<ApiCallerController>().enqueueApiCall<ForumThreadResponse>(
      apiSelection_v2: ApiSelection_v2.forumThread,
      apiCall: (client, apiKey) => client.forumThreadIdThreadGet(threadId: threadId),
    );
    if (response is! ForumThreadResponse) return null;
    final thread = response.thread;
    return ChatForumThreadInfo(
      title: thread.title,
      posts: thread.posts,
      forumId: thread.forumId,
      authorName: thread.author.username,
    );
  }

  @override
  Future<Map<int, ChatForumSectionInfo>?> fetchForumSections() async {
    final response = await Get.find<ApiCallerController>().enqueueApiCall<ForumCategoriesResponse>(
      apiSelection_v2: ApiSelection_v2.forumCategories,
      apiCall: (client, apiKey) => client.forumCategoriesGet(comment: 'PDA-App'),
    );
    if (response is! ForumCategoriesResponse) return null;
    return {for (final c in response.categories) c.id: ChatForumSectionInfo(title: c.title, threads: c.threads)};
  }

  @override
  Future<({List<Object> listings, int? cacheTimestamp})?> fetchMarketItem(int itemId) async {
    final response = await ApiCallsV2.getMarketItemApi_v2(payload: {'id': itemId});
    if (response is! MarketItemMarketResponse) return null;
    return (listings: response.itemmarket.listings, cacheTimestamp: response.itemmarket.cacheTimestamp);
  }

  @override
  Future<List<(ChatUser, ChatLastAction)>?> fetchCompanyEmployees() async {
    final company = await ApiCallsV1.getCompanyEmployees();
    if (company is! CompanyEmployees) return null;
    return [
      for (final e in company.companyEmployees?.entries ?? const <MapEntry<String, CompanyEmployee>>[])
        if ((
              int.tryParse(e.key),
              e.value.name,
              chatLastAction(e.value.lastAction?.status, e.value.lastAction?.timestamp),
            )
            case (final int id, final String name, final ChatLastAction action))
          (
            ChatUser(
              id: id,
              name: name,
              leader: chatIsLead(e.value.position),
              playerStatus: ChatPlayerStatus.from(
                e.value.status?.state,
                e.value.status?.description,
                e.value.status?.until,
              ),
            ),
            action,
          ),
    ];
  }

  @override
  Future<List<(ChatUser, ChatLastAction)>?> fetchTornFriends() async {
    final friends = <(ChatUser, ChatLastAction)>[];
    for (var page = 0; page < _maxFriendPages; page++) {
      final response = await ApiCallsV2.getUserFriendsList_v2(offset: page * 50);
      if (response == null) return page == 0 ? null : friends;
      for (final f in response.list) {
        final action = chatLastAction(f.lastAction.status, f.lastAction.timestamp);
        if (action != null) friends.add((ChatUser(id: f.id, name: f.name), action));
      }
      if (response.list.length < 50 || response.metadata.links.next == null) break;
    }
    return friends;
  }

  @override
  Future<List<ChatFactionMember>?> fetchFactionMembers(int factionId, {bool fresh = false}) async {
    // Timestamp skips Torn's 30 s cache
    final timestamp = fresh ? '${DateTime.now().millisecondsSinceEpoch ~/ 1000}' : null;
    final response = await Get.find<ApiCallerController>().enqueueApiCall<dynamic>(
      apiSelection_v2: ApiSelection_v2.factionMembers,
      apiCall: (client, apiKey) => factionId == ChatLink.ownFaction
          ? client.factionMembersGet(striptags: enums.ApiStripTagsTrue.$false, timestamp: timestamp)
          : client.factionIdMembersGet(id: factionId, striptags: enums.ApiStripTagsTrue.$false, timestamp: timestamp),
    );
    return response is FactionMembersResponse ? response.members.map(_factionMember).toList() : null;
  }

  @override
  Future<({List<ChatFactionNewsItem>? news, int? errorId})> fetchOwnFactionNews() async {
    final response = await ApiCallsV2.getOwnFactionNews_v2();
    if (response is ApiError) return (news: null, errorId: response.errorId ?? 0);
    if (response is! FactionNewsResponse) return (news: null, errorId: null);
    return (
      news: [for (final n in response.news) ChatFactionNewsItem(id: n.id, text: n.text, timestamp: n.timestamp)],
      errorId: null,
    );
  }

  @override
  Future<({int hits, int timeout, int? errorId})?> fetchEnemyChain(int enemyFactionId) async {
    final response = await Get.find<ApiCallerController>().enqueueApiCall<dynamic>(
      apiSelection_v2: ApiSelection_v2.factionChain,
      apiCall: (client, apiKey) => client.factionIdChainGet(id: enemyFactionId),
    );
    if (response is ApiError) return (hits: 0, timeout: 0, errorId: response.errorId ?? 0);
    if (response is! FactionOngoingChainResponse) return null;
    return (hits: response.chain.current, timeout: response.chain.timeout, errorId: null);
  }

  @override
  Future<ChatPlayerBars?> fetchOwnBars({bool force = false}) async {
    if (!force) {
      final chain = Get.isRegistered<ChainStatusController>() ? Get.find<ChainStatusController>() : null;
      return _chatBars(chain?.barsAndStatusModel);
    }
    final fetched = await ApiCallsV1.getBarsAndPlayerStatus();
    return fetched is BarsStatusCooldownsModel ? _chatBars(fetched) : null;
  }

  ChatPlayerBars? _chatBars(BarsStatusCooldownsModel? model) {
    if (model == null) return null;
    ChatBar? bar(PersonalBars? b) =>
        b?.current != null && b?.maximum != null ? (current: b!.current!, maximum: b.maximum!) : null;
    return ChatPlayerBars(
      serverTime: model.serverTime,
      state: model.status?.state,
      until: model.status?.until ?? 0,
      destination: model.travel?.destination ?? '',
      landing: model.travel?.timestamp ?? 0,
      energy: bar(model.energy),
      energyFullTime: model.energy?.fulltime ?? 0,
      nerve: bar(model.nerve),
      happy: model.happy?.current,
      life: bar(model.life),
      drugCooldown: model.cooldowns?.drug ?? 0,
      boosterCooldown: model.cooldowns?.booster ?? 0,
      medicalCooldown: model.cooldowns?.medical ?? 0,
      factionName: model.faction?.factionName,
      moneyOnHand: model.moneyOnhand,
    );
  }
}

ChatFactionMember _factionMember(FactionMember m) {
  final until = m.status.until;
  final details = m.status.details;
  return ChatFactionMember(
    id: m.id,
    name: m.name,
    position: m.position,
    level: m.level,
    daysInFaction: m.daysInFaction,
    lastAction: (status: m.lastAction.status, timestamp: m.lastAction.timestamp, relative: m.lastAction.relative),
    status: (
      state: m.status.state,
      description: m.status.description,
      details: details is String ? details : '',
      until: until is int ? until : int.tryParse('$until') ?? 0,
    ),
  );
}

class _UserKeyValid implements ValueListenable<bool> {
  _UserKeyValid(this._user);

  final UserController _user;

  @override
  bool get value => _user.isApiKeyValid;

  @override
  void addListener(VoidCallback listener) => _user.addListener(listener);

  @override
  void removeListener(VoidCallback listener) => _user.removeListener(listener);
}
