// To parse this JSON data, do
//
//     final ownProfileMisc = ownProfileMiscFromJson(jsonString);

import 'dart:convert';
import 'dart:developer';

import 'package:torn_pda/models/json_values.dart';
import 'package:torn_pda/models/profile/user_v2_selections/education_v2_model.dart';
import 'package:torn_pda/models/profile/user_v2_selections/property_v2_model.dart';

OwnProfileMisc ownProfileMiscFromJson(String rawJson) =>
    OwnProfileMisc.fromJson(json.decode(rawJson) as Map<String, dynamic>);

String ownProfileMiscToJson(OwnProfileMisc data) => json.encode(data.toJson());

int? bazaarUidsAverage(dynamic uids) {
  final prices = [
    if (uids is List)
      for (final u in uids)
        if (u is Map) ?asInt(u["price"]),
  ];
  return prices.isEmpty ? null : prices.reduce((a, b) => a + b) ~/ prices.length;
}

class OwnProfileMisc {
  // V2 API selections transitioned
  final EducationV2? education;
  final List<PropertyV2> properties;

  // V2 API CURRENTLY IN transition from legacy in v3.8.4
  WorkStats? workStats;
  BattleStats? battleStats;
  Jobpoints? jobpoints;
  Money? money;
  Skills? skills;

  // Legacy / V1 API fields not transitioned by Torn
  int? playerId;
  CityBank? cityBank;
  List<String>? strengthInfo;
  List<String>? defenseInfo;
  List<String>? speedInfo;
  List<String>? dexterityInfo;
  List<Bazaar>? bazaar;
  List<Itemmarket>? itemmarket;
  Metadata? metadata;

  // Battle Stats Getters
  double get effectiveStrength => battleStats?.effectiveStrength ?? 0.0;
  double get effectiveDefense => battleStats?.effectiveDefense ?? 0.0;
  double get effectiveSpeed => battleStats?.effectiveSpeed ?? 0.0;
  double get effectiveDexterity => battleStats?.effectiveDexterity ?? 0.0;
  double get effectiveTotal => battleStats?.effectiveTotal ?? 0.0;

  // Battle Stats Modifiers Getters
  int get strengthModifierPercent => battleStats?.strengthModifierPercent ?? 0;
  int get defenseModifierPercent => battleStats?.defenseModifierPercent ?? 0;
  int get speedModifierPercent => battleStats?.speedModifierPercent ?? 0;
  int get dexterityModifierPercent => battleStats?.dexterityModifierPercent ?? 0;

  OwnProfileMisc({
    required this.education,
    required this.properties,
    this.workStats,
    this.battleStats,
    this.jobpoints,
    this.money,
    this.skills,
    this.playerId,
    this.cityBank,
    this.strengthInfo,
    this.defenseInfo,
    this.speedInfo,
    this.dexterityInfo,
    this.bazaar,
    this.itemmarket,
    this.metadata,
  });

  factory OwnProfileMisc.fromJson(Map<String, dynamic> map, {BadFieldCallback? onBadField}) {
    final json = JsonReader(map, onBadField: onBadField);
    return OwnProfileMisc(
      education: json["education"] == null
          ? EducationV2(complete: [])
          : json.block("education", EducationV2.fromJson),
      properties: json.list("properties", PropertyV2.fromJson) ?? [],
      // Legacy responses keep these at root
      workStats: json["workstats"] == null ? WorkStats.fromJson(json) : json.block("workstats", WorkStats.fromJson),
      battleStats: json["battlestats"] == null
          ? BattleStats.legacy(json)
          : json.block("battlestats", BattleStats.fromJson),
      jobpoints: json.block("jobpoints", Jobpoints.fromJson),
      money: json["money"] == null ? Money.legacy(json) : json.block("money", Money.fromJson),
      skills: json["skills"] == null
          ? Skills.legacy(json)
          : Skills(skillList: json.list("skills", Skill.fromJson)),
      playerId: json.integer("player_id"),
      cityBank: json.block("city_bank", CityBank.fromJson),
      strengthInfo: json.values("strength_info", asText) ?? [],
      defenseInfo: json.values("defense_info", asText) ?? [],
      speedInfo: json.values("speed_info", asText) ?? [],
      dexterityInfo: json.values("dexterity_info", asText) ?? [],
      bazaar:
          (json["bazaar"] is Map
              ? json.block("bazaar", (bazaar) => bazaar.list("items", Bazaar.fromJson))
              : json.list("bazaar", Bazaar.fromJson)) ??
          [],
      itemmarket: json.list("itemmarket", Itemmarket.fromJson) ?? [],
      metadata: json.block("_metadata", Metadata.fromJson),
    );
  }

  Map<String, dynamic> toJson() => {
    "education": education?.toJson(),
    "properties": List<dynamic>.from(properties.map((x) => x.toJson())),
    "workstats": workStats?.toJson(),
    "battlestats": battleStats?.toJson(),
    "jobpoints": jobpoints?.toJson(),
    "money": money?.toJson(),
    "skills": skills?.skillList?.map((x) => x.toJson()).toList() ?? [],
    "player_id": playerId,
    "city_bank": cityBank?.toJson(),
    "strength_info": strengthInfo == null ? [] : List<dynamic>.from(strengthInfo!.map((x) => x)),
    "defense_info": defenseInfo == null ? [] : List<dynamic>.from(defenseInfo!.map((x) => x)),
    "speed_info": speedInfo == null ? [] : List<dynamic>.from(speedInfo!.map((x) => x)),
    "dexterity_info": dexterityInfo == null ? [] : List<dynamic>.from(dexterityInfo!.map((x) => x)),
    "bazaar": bazaar == null ? [] : List<dynamic>.from(bazaar!.map((x) => x.toJson())),
    "itemmarket": itemmarket == null ? [] : List<dynamic>.from(itemmarket!.map((x) => x.toJson())),
    "_metadata": metadata?.toJson(),
  };
}

class Bazaar {
  int? id;
  String? name;
  String? type;
  int? quantity;
  int? price;
  int? marketPrice;
  int? uid;

  Bazaar({this.id, this.name, this.type, this.quantity, this.price, this.marketPrice, this.uid});

  factory Bazaar.fromJson(JsonReader json) => Bazaar(
    id: json.integer("id") ?? json.integer("ID"),
    name: json.text("name"),
    type: json.text("type"),
    quantity: json.integer("quantity"),
    price: json.integer("price") ?? bazaarUidsAverage(json["uids"]),
    marketPrice: json.integer("market_price"),
    uid: json.integer("UID"),
  );

  Map<String, dynamic> toJson() => {
    "ID": id,
    "name": name,
    "type": type,
    "quantity": quantity,
    "price": price,
    "market_price": marketPrice,
    "UID": uid,
  };
}

class CityBank {
  int? amount;
  int? timeLeft;

  CityBank({this.amount, this.timeLeft});

  factory CityBank.fromJson(JsonReader json) =>
      CityBank(amount: json.integer("amount"), timeLeft: json.integer("time_left"));

  Map<String, dynamic> toJson() => {"amount": amount, "time_left": timeLeft};
}

class Itemmarket {
  int? id;
  int? price;
  int? averagePrice;
  int? amount;
  bool? isAnonymous;
  int? available;
  Item? item;

  Itemmarket({this.id, this.price, this.averagePrice, this.amount, this.isAnonymous, this.available, this.item});

  factory Itemmarket.fromJson(JsonReader json) => Itemmarket(
    id: json.integer("id"),
    price: json.integer("price"),
    averagePrice: json.integer("average_price"),
    amount: json.integer("amount"),
    isAnonymous: json.flag("is_anonymous"),
    available: json.integer("available"),
    item: json.block("item", Item.fromJson),
  );

  Map<String, dynamic> toJson() => {
    "id": id,
    "price": price,
    "average_price": averagePrice,
    "amount": amount,
    "is_anonymous": isAnonymous,
    "available": available,
    "item": item?.toJson(),
  };
}

class Item {
  int? id;
  String? name;
  String? type;
  dynamic uid;
  dynamic stats;
  dynamic rarity;
  List<dynamic> bonuses;

  Item({this.id, this.name, this.type, this.uid, this.stats, this.rarity, required this.bonuses});

  factory Item.fromJson(JsonReader json) => Item(
    id: json.integer("id"),
    name: json.text("name"),
    type: json.text("type"),
    uid: json["uid"],
    stats: json["stats"],
    rarity: json["rarity"],
    bonuses: json.values("bonuses", (bonus) => bonus) ?? [],
  );

  Map<String, dynamic> toJson() => {
    "id": id,
    "name": name,
    "type": type,
    "uid": uid,
    "stats": stats,
    "rarity": rarity,
    "bonuses": bonuses,
  };
}

class Jobpoints {
  Jobs? jobs;
  List<CompanyJobpoints>? companies;

  Jobpoints({this.jobs, this.companies});

  factory Jobpoints.fromJson(JsonReader json) => Jobpoints(
    jobs: json.block("jobs", Jobs.fromJson),
    companies: json["companies"] is Map
        ? _legacyCompanies(json)
        : json.list("companies", CompanyJobpoints.fromJson),
  );

  // TODO: Remove when legacy API is discontinued
  static List<CompanyJobpoints> _legacyCompanies(JsonReader json) {
    final companies = <CompanyJobpoints>[];
    json.entries("companies", (company) => company)?.forEach((key, company) {
      final id = asInt(key);
      final points = company.integer("jobpoints", missing: 0);
      if (id == null || points == null) return;
      companies.add(CompanyJobpoints.legacy(id, company.text("name") ?? '', points));
    });
    return companies;
  }

  Map<String, dynamic> toJson() => {
    "jobs": jobs?.toJson(),
    "companies": companies?.map((x) => x.toJson()).toList() ?? [],
  };
}

class CompanyJobpoints {
  CompanyInfo company;
  int points;

  CompanyJobpoints({required this.company, required this.points});

  static CompanyJobpoints? fromJson(JsonReader json) {
    final company = json.block("company", CompanyInfo.fromJson);
    final points = json.integer("points", missing: 0);
    return company == null || points == null ? null : CompanyJobpoints(company: company, points: points);
  }

  // TODO: Remove when legacy API is discontinued
  factory CompanyJobpoints.legacy(int id, String name, int jobpoints) => CompanyJobpoints(
    company: CompanyInfo(id: id, name: name),
    points: jobpoints,
  );

  Map<String, dynamic> toJson() => {"company": company.toJson(), "points": points};
}

class CompanyInfo {
  int id;
  String name;

  CompanyInfo({required this.id, required this.name});

  static CompanyInfo? fromJson(JsonReader json) {
    final id = json.integer("id", required: true);
    return id == null ? null : CompanyInfo(id: id, name: json.text("name") ?? '');
  }

  Map<String, dynamic> toJson() => {"id": id, "name": name};
}

// Legacy class - TODO: Remove when legacy API is discontinued
class Company {
  String? name;
  int? jobpoints;

  Company({this.name, this.jobpoints});

  factory Company.fromJson(Map<String, dynamic> json) {
    try {
      return Company(name: json["name"], jobpoints: json["jobpoints"]);
    } catch (e) {
      log('Error parsing Company: $e');
      return Company();
    }
  }

  Map<String, dynamic> toJson() => {"name": name, "jobpoints": jobpoints};
}

class Jobs {
  int? army;
  int? medical;
  int? casino;
  int? education;
  int? law;
  int? grocer;

  Jobs({this.army, this.medical, this.casino, this.education, this.law, this.grocer});

  factory Jobs.fromJson(JsonReader json) => Jobs(
    army: json.integer("army"),
    medical: json.integer("medical"),
    casino: json.integer("casino"),
    education: json.integer("education"),
    law: json.integer("law"),
    grocer: json.integer("grocer"),
  );

  Map<String, dynamic> toJson() => {
    "army": army,
    "medical": medical,
    "casino": casino,
    "education": education,
    "law": law,
    "grocer": grocer,
  };
}

class Metadata {
  Links? links;

  Metadata({this.links});

  factory Metadata.fromJson(JsonReader json) => Metadata(links: json.block("links", Links.fromJson));

  Map<String, dynamic> toJson() => {"links": links?.toJson()};
}

class Links {
  dynamic prev;
  dynamic next;

  Links({this.prev, this.next});

  factory Links.fromJson(JsonReader json) => Links(prev: json["prev"], next: json["next"]);

  Map<String, dynamic> toJson() => {"prev": prev, "next": next};
}

class WorkStats {
  final int? manualLabor;
  final int? intelligence;
  final int? endurance;

  int get total => (manualLabor ?? 0) + (intelligence ?? 0) + (endurance ?? 0);

  WorkStats({this.manualLabor, this.intelligence, this.endurance});

  factory WorkStats.fromJson(JsonReader json) => WorkStats(
    manualLabor: json.integer("manual_labor", missing: 0),
    intelligence: json.integer("intelligence", missing: 0),
    endurance: json.integer("endurance", missing: 0),
  );

  Map<String, dynamic> toJson() => {"manual_labor": manualLabor, "intelligence": intelligence, "endurance": endurance};
}

class BattleStats {
  final BattleStat? strength;
  final BattleStat? defense;
  final BattleStat? speed;
  final BattleStat? dexterity;
  final int? total;

  BattleStats({this.strength, this.defense, this.speed, this.dexterity, this.total});

  /// Valores efectivos calculados (con modificadores aplicados)
  double get effectiveStrength => strength?.effectiveValue ?? 0.0;
  double get effectiveDefense => defense?.effectiveValue ?? 0.0;
  double get effectiveSpeed => speed?.effectiveValue ?? 0.0;
  double get effectiveDexterity => dexterity?.effectiveValue ?? 0.0;
  double get effectiveTotal => effectiveStrength + effectiveDefense + effectiveSpeed + effectiveDexterity;

  /// Modificadores en porcentaje
  int get strengthModifierPercent => strength?.totalModifierPercent ?? 0;
  int get defenseModifierPercent => defense?.totalModifierPercent ?? 0;
  int get speedModifierPercent => speed?.totalModifierPercent ?? 0;
  int get dexterityModifierPercent => dexterity?.totalModifierPercent ?? 0;

  factory BattleStats.fromJson(JsonReader json) => BattleStats(
    strength: json.block("strength", BattleStat.fromJson),
    defense: json.block("defense", BattleStat.fromJson),
    speed: json.block("speed", BattleStat.fromJson),
    dexterity: json.block("dexterity", BattleStat.fromJson),
    total: json.integer("total"),
  );

  // TODO: Remove when legacy API is discontinued
  factory BattleStats.legacy(JsonReader json) {
    BattleStat? stat(String name) {
      final value = json.integer(name);
      if (value == null) return null;
      final modifier = json.integer("${name}_modifier", missing: 0);
      return BattleStat.legacy(value, modifier, json.values("${name}_info", asText) ?? []);
    }

    return BattleStats(
      strength: stat("strength"),
      defense: stat("defense"),
      speed: stat("speed"),
      dexterity: stat("dexterity"),
      total: json.integer("total"),
    );
  }

  Map<String, dynamic> toJson() => {
    "strength": strength?.toJson(),
    "defense": defense?.toJson(),
    "speed": speed?.toJson(),
    "dexterity": dexterity?.toJson(),
    "total": total,
  };
}

class BattleStat {
  final int value;
  final int? modifier;
  final List<BattleStatModifier>? modifiers;

  BattleStat({required this.value, this.modifier, this.modifiers});

  double get effectiveValue {
    if (modifiers == null || modifiers!.isEmpty) {
      return value.toDouble();
    }

    int totalModifierPercent = 0;
    final RegExp percentRegex = RegExp(r"(\+|\-)([0-9]+)(%)");

    for (final mod in modifiers!) {
      final matches = percentRegex.allMatches(mod.effect);
      for (final match in matches) {
        final change = int.tryParse(match.group(2) ?? '0') ?? 0;
        if (match.group(1) == '-') {
          totalModifierPercent -= change;
        } else if (match.group(1) == '+') {
          totalModifierPercent += change;
        }
      }
    }

    return value + (value * totalModifierPercent / 100);
  }

  int get totalModifierPercent {
    if (modifiers == null || modifiers!.isEmpty) {
      return 0;
    }

    int totalModifierPercent = 0;
    final RegExp percentRegex = RegExp(r"(\+|\-)([0-9]+)(%)");

    for (final mod in modifiers!) {
      final matches = percentRegex.allMatches(mod.effect);
      for (final match in matches) {
        final change = int.tryParse(match.group(2) ?? '0') ?? 0;
        if (match.group(1) == '-') {
          totalModifierPercent -= change;
        } else if (match.group(1) == '+') {
          totalModifierPercent += change;
        }
      }
    }

    return totalModifierPercent;
  }

  bool get hasModifiers {
    return modifiers != null && modifiers!.isNotEmpty && totalModifierPercent != 0;
  }

  static BattleStat? fromJson(JsonReader json) {
    final value = json.integer("value", required: true);
    if (value == null) return null;
    return BattleStat(
      value: value,
      modifier: json.integer("modifier"),
      modifiers: json.list("modifiers", BattleStatModifier.fromJson),
    );
  }

  // TODO: Remove when legacy API is discontinued
  factory BattleStat.legacy(int value, int? modifier, List<String> infoList) {
    // Parse infoList to create modifiers
    final List<BattleStatModifier> parsedModifiers = [];
    final RegExp percentRegex = RegExp(r"(\+|\-)([0-9]+)(%)");

    for (final info in infoList) {
      final matches = percentRegex.allMatches(info);
      for (final match in matches) {
        final sign = match.group(1) ?? '';
        final percentValue = int.tryParse(match.group(2) ?? '0') ?? 0;
        final effect = '$sign$percentValue%';

        parsedModifiers.add(BattleStatModifier(effect: effect, value: percentValue.toDouble(), type: 'legacy'));
      }
    }

    return BattleStat(value: value, modifier: modifier, modifiers: parsedModifiers.isEmpty ? null : parsedModifiers);
  }

  Map<String, dynamic> toJson() => {
    "value": value,
    "modifier": modifier,
    "modifiers": modifiers?.map((x) => x.toJson()).toList(),
  };
}

class BattleStatModifier {
  final String effect;
  final double? value;
  final String type;

  BattleStatModifier({required this.effect, this.value, required this.type});

  factory BattleStatModifier.fromJson(JsonReader json) => BattleStatModifier(
    effect: json.text("effect") ?? '',
    value: json.decimal("value", missing: 0),
    type: json.text("type") ?? '',
  );

  Map<String, dynamic> toJson() => {"effect": effect, "value": value, "type": type};
}

class Money {
  final int? points;
  final int? wallet;
  final int? company;
  final int? vault;
  final int? caymanBank;
  final CityBankV2? cityBank;
  final FactionMoney? faction;
  final int? dailyNetworth;

  Money({
    this.points,
    this.wallet,
    this.company,
    this.vault,
    this.caymanBank,
    this.cityBank,
    this.faction,
    this.dailyNetworth,
  });

  factory Money.fromJson(JsonReader json) => Money(
    points: json.integer("points", missing: 0),
    wallet: json.integer("wallet", missing: 0),
    company: json.integer("company", missing: 0),
    vault: json.integer("vault", missing: 0),
    caymanBank: json.integer("cayman_bank", missing: 0),
    cityBank: json["city_bank"] == null ? CityBankV2() : json.block("city_bank", CityBankV2.fromJson),
    faction: json.block("faction", FactionMoney.fromJson),
    dailyNetworth: json.integer("daily_networth", missing: 0),
  );

  // TODO: Remove when legacy API is discontinued
  factory Money.legacy(JsonReader json) => Money(
    points: json.integer("points", missing: 0),
    wallet: json.integer("money_onhand", missing: 0),
    company: json.integer("company_funds", missing: 0),
    vault: json.integer("vault_amount", missing: 0),
    caymanBank: json.integer("cayman_bank", missing: 0),
    cityBank: json["city_bank"] == null ? CityBankV2() : json.block("city_bank", CityBankV2.legacy),
    dailyNetworth: json.integer("daily_networth", missing: 0),
  );

  Map<String, dynamic> toJson() => {
    "points": points,
    "wallet": wallet,
    "company": company,
    "vault": vault,
    "cayman_bank": caymanBank,
    "city_bank": cityBank?.toJson(),
    "faction": faction?.toJson(),
    "daily_networth": dailyNetworth,
  };
}

class CityBankV2 {
  final int? amount;
  final int? until;

  CityBankV2({this.amount = 0, this.until = 0});

  factory CityBankV2.fromJson(JsonReader json) =>
      CityBankV2(amount: json.integer("amount", missing: 0), until: json.integer("until", missing: 0));

  // TODO: Remove when legacy API is discontinued
  factory CityBankV2.legacy(JsonReader json) =>
      CityBankV2(amount: json.integer("amount", missing: 0), until: json.integer("time_left", missing: 0));

  Map<String, dynamic> toJson() => {"amount": amount, "until": until};
}

class FactionMoney {
  final int? money;
  final int? points;

  FactionMoney({this.money, this.points});

  factory FactionMoney.fromJson(JsonReader json) =>
      FactionMoney(money: json.integer("money", missing: 0), points: json.integer("points", missing: 0));

  Map<String, dynamic> toJson() => {"money": money, "points": points};
}

class Skills {
  final List<Skill>? skillList;

  Skills({this.skillList});

  // TODO: Remove when legacy API is discontinued
  factory Skills.legacy(JsonReader json) {
    final List<Skill> skills = [];

    // Map all known skill fields from legacy to new structure
    final Map<String, String> skillMap = {
      'forgery': 'Forgery',
      'search_for_cash': 'Search for Cash',
      'bootlegging': 'Bootlegging',
      'card_skimming': 'Card Skimming',
      'reviving': 'Reviving',
      'graffiti': 'Graffiti',
      'hunting': 'Hunting',
      'burglary': 'Burglary',
      'shoplifting': 'Shoplifting',
      'cracking': 'Cracking',
      'scamming': 'Scamming',
      'pickpocketing': 'Pickpocketing',
      'racing': 'Racing',
      'hustling': 'Hustling',
      'disposal': 'Disposal',
      'arson': 'Arson',
    };

    skillMap.forEach((slug, name) {
      // Legacy levels always come as text
      final level = asDouble(json[slug]) ?? json.decimal(slug);
      if (level != null) skills.add(Skill(slug: slug, name: name, level: level));
    });

    return Skills(skillList: skills);
  }

  Map<String, dynamic> toJson() => {"skills": skillList == null ? [] : skillList!.map((x) => x.toJson()).toList()};
}

class Skill {
  final String slug;
  final String name;
  final double level;

  Skill({required this.slug, required this.name, required this.level});

  static Skill? fromJson(JsonReader json) {
    final level = json.decimal("level", missing: 0);
    return level == null ? null : Skill(slug: json.text("slug") ?? '', name: json.text("name") ?? '', level: level);
  }

  Map<String, dynamic> toJson() => {"slug": slug, "name": name, "level": level};
}
