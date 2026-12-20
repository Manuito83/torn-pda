// Project imports:
import 'package:torn_pda/models/profile/own_profile_model.dart';

class FirebaseUserModel extends OwnProfileExtended {
  String? token;
  String? uid;
  bool discreet = false;
  String? vibration;
  bool? travelNotification = false;
  bool travelStocksInNotification = false;
  bool? foreignRestockNotification = false;
  bool? foreignRestockNotificationOnlyCurrentCountry = false;
  bool foreignRestockNotificationOnlyLanded = false;
  bool foreignRestockNotificationSellout = false;
  bool? cityShopRestockNotification = false;
  bool cityShopOnlyConfirmed = false;
  bool cityShopOnlyInTorn = true;
  bool cityShopHoursEnabled = false;
  int cityShopHoursFrom = 0;
  int cityShopHoursTo = 0;
  int cityShopMutedUntil = 0;
  Map<String, dynamic> cityShopActiveAlerts = {};
  bool? abroadStayNotification = false;
  List<int> abroadStayIntervals = [];
  bool abroadStayIncludeHospital = false;
  bool? energyNotification = false;
  bool energyLastCheckFull = true;
  bool? nerveNotification = false;
  bool nerveLastCheckFull = true;
  bool? lifeNotification = false;
  bool lifeLastCheckFull = true;
  List lootAlerts = [];
  bool? lootRangersAlerts = false;
  int? lootAlertAheadSeconds;
  int? lootRangersAheadSeconds;
  bool? hospitalNotification = false;
  bool? drugsNotification = false;
  bool drugsInfluence = false;
  bool? medicalNotification = false;
  bool medicalInfluence = false;
  bool? boosterNotification = false;
  bool boosterInfluence = false;
  bool? racingNotification = false;
  bool? messagesNotification = false;
  bool? eventsNotification = false;
  List eventsFilter = [];
  bool? refillsNotification = false;
  int? refillsTime = 22;
  List refillsRequested = [];
  Map<String, dynamic> restockActiveAlerts = {};
  bool racingSent = true;
  bool? stockMarketNotification = false;
  List stockMarketShares = [];
  bool? factionAssistMessage = true;
  bool? retalsNotification = false;
  bool? retalsNotificationDonor = false;
  bool retalsNotificationHost = false;
  bool factionHeadlinesNotification = false;
  bool? forumsSubscription = false;
  String? laTravelPushToken;
  String? laRacingPushToken;
  bool? workStatsNotification = false;
  int workStatsManualLaborTarget = 0;
  int workStatsIntelligenceTarget = 0;
  int workStatsEnduranceTarget = 0;

  FirebaseUserModel();

  List<String> get activeAlerts => [
    if (energyNotification == true) 'energy',
    if (nerveNotification == true) 'nerve',
    if (lifeNotification == true) 'life',
    if (travelNotification == true) 'travel',
    if (hospitalNotification == true) 'hospital',
    if (drugsNotification == true) 'drugs',
    if (medicalNotification == true) 'medical',
    if (boosterNotification == true) 'booster',
    if (racingNotification == true) 'racing',
    if (messagesNotification == true) 'messages',
    if (eventsNotification == true) 'events',
    if (refillsNotification == true) 'refills',
    if (stockMarketNotification == true) 'stock_market',
    if (retalsNotification == true) 'retals',
    if (factionHeadlinesNotification) 'faction_headlines',
    if (lootAlerts.isNotEmpty) 'loot_npc',
    if (lootRangersAlerts == true) 'loot_rangers',
    if (foreignRestockNotification == true) 'foreign_restock',
    if (cityShopRestockNotification == true) 'city_shop',
    if (abroadStayNotification == true) 'abroad_stay',
    if (forumsSubscription == true) 'forums',
    if (workStatsNotification == true) 'work_stats',
  ];

  FirebaseUserModel.fromProfileModel(OwnProfileExtended model) {
    playerId = model.playerId;
    level = model.level;
    status = model.status;
    name = model.name;
    life = model.life;
  }

  Map<String, Object?> toMap() {
    return {
      "uid": uid,
      "name": name,
      "life": life,
      "level": level,
      "token": token,
      "status": status,
      "discrete": discreet, // We need to accept this typo (discreet)
      "vibration": vibration,
      "travelNotification": travelNotification,
      "travelStocksInNotification": travelStocksInNotification,
      "foreignRestockNotification": foreignRestockNotification,
      "foreignRestockNotificationOnlyCurrentCountry": foreignRestockNotificationOnlyCurrentCountry,
      "foreignRestockNotificationOnlyLanded": foreignRestockNotificationOnlyLanded,
      "foreignRestockNotificationSellout": foreignRestockNotificationSellout,
      "cityShopRestockNotification": cityShopRestockNotification,
      "cityShopOnlyConfirmed": cityShopOnlyConfirmed,
      "cityShopOnlyInTorn": cityShopOnlyInTorn,
      "cityShopHoursEnabled": cityShopHoursEnabled,
      "cityShopHoursFrom": cityShopHoursFrom,
      "cityShopHoursTo": cityShopHoursTo,
      "cityShopMutedUntil": cityShopMutedUntil,
      "cityShopActiveAlerts": cityShopActiveAlerts,
      "abroadStayNotification": abroadStayNotification,
      "abroadStayIntervals": abroadStayIntervals,
      "abroadStayIncludeHospital": abroadStayIncludeHospital,
      "energyNotification": energyNotification,
      "energyLastCheckFull": energyLastCheckFull,
      "nerveNotification": nerveNotification,
      "nerveLastCheckFull": nerveLastCheckFull,
      "lifeNotification": lifeNotification,
      "lifeLastCheckFull": lifeLastCheckFull,
      "lootAlerts": lootAlerts,
      "lootRangersNotification": lootRangersAlerts,
      "lootAlertAheadSeconds": lootAlertAheadSeconds,
      "lootRangersAheadSeconds": lootRangersAheadSeconds,
      "hospitalNotification": hospitalNotification,
      "drugsNotification": drugsNotification,
      "drugsInfluence": drugsInfluence,
      "medicalNotification": medicalNotification,
      "medicalInfluence": medicalInfluence,
      "boosterNotification": boosterNotification,
      "boosterInfluence": boosterInfluence,
      "racingNotification": racingNotification,
      "messagesNotification": messagesNotification,
      "eventsNotification": eventsNotification,
      "eventsFilter": eventsFilter,
      "refillsNotification": refillsNotification,
      "refillsTime": refillsTime,
      "refillsRequested": refillsRequested,
      "restockActiveAlerts": restockActiveAlerts,
      "racingSent": racingSent,
      "stockMarketNotification": stockMarketNotification,
      "stockMarketShares": stockMarketShares,
      "factionAssistMessage": factionAssistMessage,
      "retalsNotification": retalsNotification,
      "retalsNotificationDonor": retalsNotificationDonor,
      "retalsNotificationHost": retalsNotificationHost,
      "factionHeadlinesNotification": factionHeadlinesNotification,
      "forumsSubscriptionsNotification": forumsSubscription,
      "la_travel_push_token": laTravelPushToken,
      "la_racing_push_token": laRacingPushToken,
      "workStatsNotification": workStatsNotification,
      "workStatsManualLaborTarget": workStatsManualLaborTarget,
      "workStatsIntelligenceTarget": workStatsIntelligenceTarget,
      "workStatsEnduranceTarget": workStatsEnduranceTarget,
    };
  }

  static FirebaseUserModel fromMap(Map data) {
    return FirebaseUserModel()
      ..discreet = data["discrete"] ?? false // We need to accept this typo (discreet)
      ..vibration = data["vibration"] is String ? data["vibration"] : null
      ..travelNotification = data["travelNotification"] ?? false
      ..travelStocksInNotification = data["travelStocksInNotification"] ?? false
      ..foreignRestockNotification = data["foreignRestockNotification"] ?? false
      ..foreignRestockNotificationOnlyCurrentCountry = data["foreignRestockNotificationOnlyCurrentCountry"] ?? false
      ..foreignRestockNotificationOnlyLanded = data["foreignRestockNotificationOnlyLanded"] ?? false
      ..foreignRestockNotificationSellout = data["foreignRestockNotificationSellout"] ?? false
      ..cityShopRestockNotification = data["cityShopRestockNotification"] ?? false
      ..cityShopOnlyConfirmed = data["cityShopOnlyConfirmed"] ?? false
      ..cityShopOnlyInTorn = data["cityShopOnlyInTorn"] ?? true
      ..cityShopHoursEnabled = data["cityShopHoursEnabled"] ?? false
      ..cityShopHoursFrom = (data["cityShopHoursFrom"] ?? 0) as int
      ..cityShopHoursTo = (data["cityShopHoursTo"] ?? 0) as int
      ..cityShopMutedUntil = (data["cityShopMutedUntil"] ?? 0) as int
      ..cityShopActiveAlerts = Map<String, dynamic>.from(data["cityShopActiveAlerts"] ?? const <String, dynamic>{})
      ..abroadStayNotification = data["abroadStayNotification"] ?? false
      ..abroadStayIntervals = List<int>.from(data["abroadStayIntervals"] ?? const <int>[])
      ..abroadStayIncludeHospital = data["abroadStayIncludeHospital"] ?? false
      ..energyNotification = data["energyNotification"] ?? false
      ..energyLastCheckFull = data["energyLastCheckFull"] ?? false
      ..nerveNotification = data["nerveNotification"] ?? false
      ..nerveLastCheckFull = data["nerveLastCheckFull"] ?? false
      ..lifeNotification = data["lifeNotification"] ?? false
      ..lifeLastCheckFull = data["lifeLastCheckFull"] ?? false
      ..lootAlerts = data["lootAlerts"] ?? []
      ..lootRangersAlerts = data["lootRangersNotification"] ?? false
      ..lootAlertAheadSeconds = data["lootAlertAheadSeconds"]
      ..lootRangersAheadSeconds = data["lootRangersAheadSeconds"]
      ..hospitalNotification = data["hospitalNotification"] ?? false
      ..drugsNotification = data["drugsNotification"] ?? false
      ..drugsInfluence = data["drugsInfluence"] ?? false
      ..medicalNotification = data["medicalNotification"] ?? false
      ..medicalInfluence = data["medicalInfluence"] ?? false
      ..boosterNotification = data["boosterNotification"] ?? false
      ..boosterInfluence = data["boosterInfluence"] ?? false
      ..racingNotification = data["racingNotification"] ?? false
      ..messagesNotification = data["messagesNotification"] ?? false
      ..eventsNotification = data["eventsNotification"] ?? false
      ..eventsFilter = data["eventsFilter"] ?? []
      ..refillsNotification = data["refillsNotification"] ?? false
      ..refillsTime = data["refillsTime"] ?? 22
      ..refillsRequested = data["refillsRequested"] ?? []
      ..racingSent = data["racingSent"] ?? false
      ..playerId = data["playerId"]
      ..level = data["level"]
      ..name = data["name"]
      ..life = Life()
      ..life!.current = data["life"]
      ..stockMarketNotification = data["stockMarketNotification"] ?? false
      ..stockMarketShares = data["stockMarketShares"] ?? []
      ..factionAssistMessage = data["factionAssistMessage"] ?? true
      ..retalsNotification = data["retalsNotification"] ?? false
      ..retalsNotificationDonor = data["retalsNotificationDonor"] ?? false
      ..retalsNotificationHost = data["retalsNotificationHost"] == true
      ..factionHeadlinesNotification = data["factionHeadlinesNotification"] == true
      ..forumsSubscription = data["forumsSubscriptionsNotification"] ?? false
      ..laTravelPushToken = data["la_travel_push_token"]
      ..laRacingPushToken = data["la_racing_push_token"]
      ..workStatsNotification = data["workStatsNotification"] ?? false
      ..workStatsManualLaborTarget = data["workStatsManualLaborTarget"] ?? 0
      ..workStatsIntelligenceTarget = data["workStatsIntelligenceTarget"] ?? 0
      ..workStatsEnduranceTarget = data["workStatsEnduranceTarget"] ?? 0;
  }
}
