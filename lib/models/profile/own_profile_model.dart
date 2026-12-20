// To parse this JSON data, do
//
//     final ownProfileModel = ownProfileModelFromJson(jsonString);

// Dart imports:
import 'dart:convert';

import 'package:torn_pda/models/json_values.dart';
import 'package:torn_pda/models/profile/own_profile_basic.dart';

OwnProfileExtended ownProfileExtendedFromJson(String str) => OwnProfileExtended.fromJson(json.decode(str));
String ownProfileExtendedToJson(OwnProfileExtended data) => json.encode(data.toJson());

Event? eventFromJson(String str) => Event.fromJson(JsonReader(json.decode(str)));
String eventToJson(Event data) => json.encode(data.toJson());

class OwnProfileExtended {
  OwnProfileExtended({
    this.rank,
    this.level,
    this.gender,
    this.property,
    this.signup,
    this.awards,
    this.friends,
    this.enemies,
    this.forumPosts,
    this.karma,
    this.age,
    this.role,
    this.donator,
    this.playerId,
    this.name,
    this.propertyId,
    this.serverTime,
    this.moneyOnHand,
    this.life,
    this.status,
    this.job,
    this.faction,
    this.married,
    this.states,
    this.lastAction,
    this.happy,
    this.energy,
    this.nerve,
    this.chain,
    this.networth,
    this.cooldowns,
    this.events,
    this.messages,
    this.notifications,
    this.travel,
    this.icons,
  });

  String? rank;
  int? level;
  String? gender;
  String? property;
  DateTime? signup;
  int? awards;
  int? friends;
  int? enemies;
  int? forumPosts;
  int? karma;
  int? age;
  String? role;
  int? donator;
  int? playerId;
  String? name;
  int? propertyId;
  int? serverTime;
  int? moneyOnHand;
  Life? life;
  Status? status;
  Job? job;
  Faction? faction;
  Married? married;
  States? states;
  LastAction? lastAction;
  Happy? happy;
  Energy? energy;
  Nerve? nerve;
  Chain? chain;
  Map<String, double?>? networth;
  Cooldowns? cooldowns;
  List<Event>? events;
  Map<String, TornMessage>? messages;
  Notifications? notifications;
  Travel? travel;
  dynamic icons;

  // Other screens read these without checks
  bool get hasSharedFields => ![
        playerId,
        moneyOnHand,
        faction,
        energy?.fulltime,
        nerve?.fulltime,
        cooldowns?.drug,
        cooldowns?.medical,
        cooldowns?.booster,
        status?.color,
        status?.state,
        travel?.timestamp,
        travel?.destination,
      ].contains(null);

  factory OwnProfileExtended.fromJson(Map<String, dynamic> map, {BadFieldCallback? onBadField}) {
    final json = JsonReader(map, onBadField: onBadField);
    return OwnProfileExtended(
      rank: json.text("rank"),
      level: json.integer("level"),
      gender: json.text("gender"),
      property: json.text("property"),
      signup: DateTime.tryParse(json.text("signup") ?? ""),
      awards: json.integer("awards"),
      friends: json.integer("friends"),
      enemies: json.integer("enemies"),
      forumPosts: json.integer("forum_posts"),
      karma: json.integer("karma"),
      age: json.integer("age"),
      role: json.text("role"),
      donator: json.integer("donator"),
      playerId: json.integer("player_id"),
      name: json.text("name"),
      propertyId: json.integer("property_id"),
      serverTime: json.integer("server_time"),
      moneyOnHand: json.integer("money_onhand", missing: 0),
      life: json.block("life", Life.fromJson),
      status: json.block("status", Status.fromReader),
      job: json.block("job", Job.fromJson),
      faction: json.block("faction", Faction.fromJson),
      married: json.block("married", Married.fromJson),
      states: json.block("states", States.fromJson),
      lastAction: json.block("last_action", LastAction.fromJson),
      happy: json.block("happy", Happy.fromJson),
      energy: json.block("energy", Energy.fromJson),
      nerve: json.block("nerve", Nerve.fromJson),
      chain: json.block("chain", Chain.fromJson),
      networth: json.block("networth", (worth) => {for (final key in worth.keys) key: worth.decimal(key)}),
      cooldowns: json.block("cooldowns", Cooldowns.fromJson),
      events: json.list("events", Event.fromJson),
      messages: json.entries("messages", TornMessage.fromJson),
      notifications: json.block("notifications", Notifications.fromJson),
      travel: json.block("travel", Travel.fromJson),
      // If it's List<dynamic>, it's empty [], so we initialise values to null (there is a null check
      // afterwards in Profile). Otherwise, it's a map that can be generated from the class.
      // For some reason this is the only place where this happens if user is idle for some days
      icons: json["icons"] is List<dynamic>
          ? TornIcons()
          : json.block(
              "icons", (icons) => TornIcons.fromJson({for (final key in icons.keys) key: icons.text(key)})),
    );
  }

  Map<String, dynamic> toJson() => {
        "rank": rank,
        "level": level,
        "gender": gender,
        "property": property,
        "signup": signup?.toIso8601String(),
        "awards": awards,
        "friends": friends,
        "enemies": enemies,
        "forum_posts": forumPosts,
        "karma": karma,
        "age": age,
        "role": role,
        "donator": donator,
        "player_id": playerId,
        "name": name,
        "property_id": propertyId,
        "server_time": serverTime,
        "money_onhand": moneyOnHand,
        "life": life?.toJson(),
        "status": status?.toJson(),
        "job": job?.toJson(),
        "faction": faction?.toJson(),
        "married": married?.toJson(),
        "states": states?.toJson(),
        "last_action": lastAction?.toJson(),
        "happy": happy?.toJson(),
        "energy": energy?.toJson(),
        "nerve": nerve?.toJson(),
        "chain": chain?.toJson(),
        "networth": networth == null ? null : Map.from(networth!).map((k, v) => MapEntry<String, dynamic>(k, v)),
        "cooldowns": cooldowns?.toJson(),
        "events": events,
        "messages": messages,
        "notifications": notifications,
        "travel": travel?.toJson(),
        "icons": icons?.toJson(),
      };
}

class Chain {
  Chain({
    this.current,
    this.maximum,
    this.timeout,
    this.modifier,
    this.cooldown,
  });

  int? current;
  int? maximum;
  int? timeout;
  double? modifier;
  int? cooldown;

  factory Chain.fromJson(JsonReader json) => Chain(
        current: json.integer("current"),
        maximum: json.integer("maximum"),
        timeout: json.integer("timeout"),
        modifier: json.decimal("modifier"),
        cooldown: json.integer("cooldown"),
      );

  Map<String, dynamic> toJson() => {
        "current": current,
        "maximum": maximum,
        "timeout": timeout,
        "modifier": modifier,
        "cooldown": cooldown,
      };
}

class Cooldowns {
  Cooldowns({
    this.drug,
    this.medical,
    this.booster,
  });

  int? drug;
  int? medical;
  int? booster;

  factory Cooldowns.fromJson(JsonReader json) => Cooldowns(
        drug: json.integer("drug"),
        medical: json.integer("medical"),
        booster: json.integer("booster"),
      );

  Map<String, dynamic> toJson() => {
        "drug": drug,
        "medical": medical,
        "booster": booster,
      };
}

class Energy {
  Energy({
    this.current,
    this.maximum,
    this.increment,
    this.interval,
    this.ticktime,
    this.fulltime,
  });

  int? current;
  int? maximum;
  int? increment;
  int? interval;
  int? ticktime;
  int? fulltime;

  bool get isComplete => ![current, maximum, increment, interval, ticktime, fulltime].contains(null);

  factory Energy.fromJson(JsonReader json) => Energy(
        current: json.integer("current"),
        maximum: json.integer("maximum"),
        increment: json.integer("increment"),
        interval: json.integer("interval"),
        ticktime: json.integer("ticktime"),
        fulltime: json.integer("fulltime"),
      );

  Map<String, dynamic> toJson() => {
        "current": current,
        "maximum": maximum,
        "increment": increment,
        "interval": interval,
        "ticktime": ticktime,
        "fulltime": fulltime,
      };
}

class Nerve {
  Nerve({
    this.current,
    this.maximum,
    this.increment,
    this.interval,
    this.ticktime,
    this.fulltime,
  });

  int? current;
  int? maximum;
  int? increment;
  int? interval;
  int? ticktime;
  int? fulltime;

  bool get isComplete => ![current, maximum, increment, interval, ticktime, fulltime].contains(null);

  factory Nerve.fromJson(JsonReader json) => Nerve(
        current: json.integer("current"),
        maximum: json.integer("maximum"),
        increment: json.integer("increment"),
        interval: json.integer("interval"),
        ticktime: json.integer("ticktime"),
        fulltime: json.integer("fulltime"),
      );

  Map<String, dynamic> toJson() => {
        "current": current,
        "maximum": maximum,
        "increment": increment,
        "interval": interval,
        "ticktime": ticktime,
        "fulltime": fulltime,
      };
}

class Happy {
  Happy({
    this.current,
    this.maximum,
    this.increment,
    this.interval,
    this.ticktime,
    this.fulltime,
  });

  int? current;
  int? maximum;
  int? increment;
  int? interval;
  int? ticktime;
  int? fulltime;

  factory Happy.fromJson(JsonReader json) => Happy(
        current: json.integer("current"),
        maximum: json.integer("maximum"),
        increment: json.integer("increment"),
        interval: json.integer("interval"),
        ticktime: json.integer("ticktime"),
        fulltime: json.integer("fulltime"),
      );

  Map<String, dynamic> toJson() => {
        "current": current,
        "maximum": maximum,
        "increment": increment,
        "interval": interval,
        "ticktime": ticktime,
        "fulltime": fulltime,
      };
}

class Life {
  Life({
    this.current,
    this.maximum,
    this.increment,
    this.interval,
    this.ticktime,
    this.fulltime,
  });

  int? current;
  int? maximum;
  int? increment;
  int? interval;
  int? ticktime;
  int? fulltime;

  factory Life.fromJson(JsonReader json) => Life(
        current: json.integer("current"),
        maximum: json.integer("maximum"),
        increment: json.integer("increment"),
        interval: json.integer("interval"),
        ticktime: json.integer("ticktime"),
        fulltime: json.integer("fulltime"),
      );

  Map<String, dynamic> toJson() => {
        "current": current,
        "maximum": maximum,
        "increment": increment,
        "interval": interval,
        "ticktime": ticktime,
        "fulltime": fulltime,
      };
}

class Event {
  Event({
    this.timestamp,
    this.event,
  });

  int? timestamp;
  String? event;

  static Event? fromJson(JsonReader json) {
    final timestamp = json.integer("timestamp", required: true);
    final event = json.text("event", required: true);
    return timestamp == null || event == null ? null : Event(timestamp: timestamp, event: event);
  }

  Map<String, dynamic> toJson() => {
        "timestamp": timestamp,
        "event": event,
      };
}

class TornMessage {
  TornMessage({
    required this.timestamp,
    this.name,
    this.type,
    this.title,
    this.seen,
    this.read,
  });

  int timestamp;
  String? name;
  String? type;
  String? title;
  bool? seen;
  bool? read;

  static TornMessage? fromJson(JsonReader json) {
    final timestamp = json.integer("timestamp", required: true);
    if (timestamp == null) return null;
    return TornMessage(
      timestamp: timestamp,
      name: json.text("name"),
      type: json.text("type"),
      title: json.text("title"),
      seen: json.flag("seen"),
      read: json.flag("read"),
    );
  }

  Map<String, dynamic> toJson() => {
        "timestamp": timestamp,
        "name": name,
        "type": type,
        "title": title,
        "seen": seen,
        "read": read,
      };
}

class Notifications {
  Notifications({
    this.messages,
    this.events,
    this.awards,
    this.competition,
  });

  int? messages;
  int? events;
  int? awards;
  int? competition;

  factory Notifications.fromJson(JsonReader json) => Notifications(
        messages: json.integer("messages"),
        events: json.integer("events"),
        awards: json.integer("awards"),
        competition: json.integer("competition"),
      );

  Map<String, dynamic> toJson() => {
        "messages": messages,
        "events": events,
        "awards": awards,
        "competition": competition,
      };
}

class Faction {
  Faction({
    this.position,
    this.factionId,
    this.daysInFaction,
    this.factionName,
    this.factionTag,
  });

  String? position;
  int? factionId;
  int? daysInFaction;
  String? factionName;
  String? factionTag;

  factory Faction.fromJson(JsonReader json) => Faction(
        position: json.text("position"),
        factionId: json.integer("faction_id"),
        daysInFaction: json.integer("days_in_faction"),
        factionName: json.text("faction_name"),
        factionTag: json.text("faction_tag", missing: ""),
      );

  Map<String, dynamic> toJson() => {
        "position": position,
        "faction_id": factionId,
        "days_in_faction": daysInFaction,
        "faction_name": factionName,
        "faction_tag": factionTag ?? "",
      };
}

class Job {
  Job({
    this.job,
    this.position,
    this.companyId,
    this.companyName,
    this.companyType,
  });

  String? job;
  String? position;
  int? companyId;
  String? companyName;
  int? companyType;

  factory Job.fromJson(JsonReader json) => Job(
        job: json.text("job"),
        position: json.text("position"),
        companyId: json.integer("company_id"),
        companyName: json.text("company_name"),
        companyType: json.integer("company_type"),
      );

  Map<String, dynamic> toJson() => {
        "job": job,
        "position": position,
        "company_id": companyId,
        "company_name": companyName,
        "company_type": companyType,
      };
}

class LastAction {
  LastAction({
    this.status,
    this.timestamp,
    this.relative,
  });

  String? status;
  int? timestamp;
  String? relative;

  factory LastAction.fromJson(JsonReader json) => LastAction(
        status: json.text("status"),
        timestamp: json.integer("timestamp"),
        relative: json.text("relative"),
      );

  Map<String, dynamic> toJson() => {
        "status": status,
        "timestamp": timestamp,
        "relative": relative,
      };
}

class Married {
  Married({
    this.spouseId,
    this.spouseName,
    this.duration,
  });

  int? spouseId;
  String? spouseName;
  int? duration;

  factory Married.fromJson(JsonReader json) => Married(
        spouseId: json.integer("spouse_id"),
        spouseName: json.text("spouse_name"),
        duration: json.integer("duration"),
      );

  Map<String, dynamic> toJson() => {
        "spouse_id": spouseId,
        "spouse_name": spouseName,
        "duration": duration,
      };
}

class States {
  States({
    this.hospitalTimestamp,
    this.jailTimestamp,
  });

  int? hospitalTimestamp;
  int? jailTimestamp;

  factory States.fromJson(JsonReader json) => States(
        hospitalTimestamp: json.integer("hospital_timestamp"),
        jailTimestamp: json.integer("jail_timestamp"),
      );

  Map<String, dynamic> toJson() => {
        "hospital_timestamp": hospitalTimestamp,
        "jail_timestamp": jailTimestamp,
      };
}

class Travel {
  Travel({
    this.destination,
    this.timestamp,
    this.departed,
    this.timeLeft,
    this.method,
  });

  String? destination;
  int? timestamp;
  int? departed;
  int? timeLeft;
  String? method;

  bool get isComplete => ![destination, timestamp, departed, timeLeft].contains(null);

  factory Travel.fromJson(JsonReader json) => Travel(
        destination: json.text("destination"),
        timestamp: json.integer("timestamp"),
        departed: json.integer("departed"),
        timeLeft: json.integer("time_left"),
        method: json.text("method"),
      );

  Map<String, dynamic> toJson() => {
        "destination": destination,
        "timestamp": timestamp,
        "departed": departed,
        "time_left": timeLeft,
        "method": method,
      };
}

class TornIcons {
  TornIcons({
    this.icon3,
    this.icon4,
    this.icon12,
    this.icon13,
    this.icon15,
    this.icon16,
    this.icon17,
    this.icon18,
    this.icon20,
    this.icon29,
    this.icon30,
    this.icon31,
    this.icon32,
    this.icon33,
    this.icon37,
    this.icon39,
    this.icon40,
    this.icon41,
    this.icon42,
    this.icon43,
    this.icon44,
    this.icon45,
    this.icon46,
    this.icon47,
    this.icon48,
    this.icon49,
    this.icon50,
    this.icon51,
    this.icon52,
    this.icon53,
    this.icon57,
    this.icon58,
    this.icon59,
    this.icon60,
    this.icon61,
    this.icon63,
    this.icon64,
    this.icon65,
    this.icon66,
    this.icon67,
    this.icon68,
    this.icon75,
    this.icon76,
    this.icon78,
    this.icon79,
    this.icon80,
    this.icon81,
    this.icon83,
    this.icon84,
    this.icon85,
    this.icon86,
  });

  String? icon3;
  String? icon4;
  String? icon12;
  String? icon13;
  String? icon15;
  String? icon16;
  String? icon17;
  String? icon18;
  String? icon20;
  String? icon29;
  String? icon30;
  String? icon31;
  String? icon32;
  String? icon33;
  String? icon37;
  String? icon39;
  String? icon40;
  String? icon41;
  String? icon42;
  String? icon43;
  String? icon44;
  String? icon45;
  String? icon46;
  String? icon47;
  String? icon48;
  String? icon49;
  String? icon50;
  String? icon51;
  String? icon52;
  String? icon53;
  String? icon57;
  String? icon58;
  String? icon59;
  String? icon60;
  String? icon61;
  String? icon63;
  String? icon64;
  String? icon65;
  String? icon66;
  String? icon67;
  String? icon68;
  String? icon75;
  String? icon76;
  String? icon78;
  String? icon79;
  String? icon80;
  String? icon81;
  String? icon83;
  String? icon84;
  String? icon85;
  String? icon86;

  factory TornIcons.fromJson(Map<String, dynamic> json) => TornIcons(
        icon3: json["icon3"],
        icon4: json["icon4"],
        icon12: json["icon12"],
        icon13: json["icon13"],
        icon15: json["icon15"],
        icon16: json["icon16"],
        icon17: json["icon17"],
        icon18: json["icon18"],
        icon20: json["icon20"],
        icon29: json["icon29"],
        icon30: json["icon30"],
        icon31: json["icon31"],
        icon32: json["icon32"],
        icon33: json["icon33"],
        icon37: json["icon37"],
        icon39: json["icon39"],
        icon40: json["icon40"],
        icon41: json["icon41"],
        icon42: json["icon42"],
        icon43: json["icon43"],
        icon44: json["icon44"],
        icon45: json["icon45"],
        icon46: json["icon46"],
        icon47: json["icon47"],
        icon48: json["icon48"],
        icon49: json["icon49"],
        icon50: json["icon50"],
        icon51: json["icon51"],
        icon52: json["icon52"],
        icon53: json["icon53"],
        icon57: json["icon57"],
        icon58: json["icon58"],
        icon59: json["icon59"],
        icon60: json["icon60"],
        icon61: json["icon61"],
        icon63: json["icon63"],
        icon64: json["icon64"],
        icon65: json["icon65"],
        icon66: json["icon66"],
        icon67: json["icon67"],
        icon68: json["icon68"],
        icon75: json["icon75"],
        icon76: json["icon76"],
        icon78: json["icon78"],
        icon79: json["icon79"],
        icon80: json["icon80"],
        icon81: json["icon81"],
        icon83: json["icon83"],
        icon84: json["icon84"],
        icon85: json["icon85"],
        icon86: json["icon86"],
      );

  Map<String, dynamic> toJson() => {
        "icon3": icon3,
        "icon4": icon4,
        "icon12": icon12,
        "icon13": icon13,
        "icon15": icon15,
        "icon16": icon16,
        "icon17": icon17,
        "icon18": icon18,
        "icon20": icon20,
        "icon29": icon29,
        "icon30": icon30,
        "icon31": icon31,
        "icon32": icon32,
        "icon33": icon33,
        "icon37": icon37,
        "icon39": icon39,
        "icon40": icon40,
        "icon41": icon41,
        "icon42": icon42,
        "icon43": icon43,
        "icon44": icon44,
        "icon45": icon45,
        "icon46": icon46,
        "icon47": icon47,
        "icon48": icon48,
        "icon49": icon49,
        "icon50": icon50,
        "icon51": icon51,
        "icon52": icon52,
        "icon53": icon53,
        "icon57": icon57,
        "icon58": icon58,
        "icon59": icon59,
        "icon60": icon60,
        "icon61": icon61,
        "icon63": icon63,
        "icon64": icon64,
        "icon65": icon65,
        "icon66": icon66,
        "icon67": icon67,
        "icon68": icon68,
        "icon75": icon75,
        "icon76": icon76,
        "icon78": icon78,
        "icon79": icon79,
        "icon80": icon80,
        "icon81": icon81,
        "icon83": icon83,
        "icon84": icon85 == null ? null : icon84,
        "icon85": icon85,
        "icon86": icon86,
      };
}
