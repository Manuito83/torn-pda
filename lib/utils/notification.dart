// Dart imports:
import 'dart:io';
import 'dart:typed_data';

// Flutter imports:
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

// Package imports:
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

// Project imports:
import 'package:timezone/timezone.dart' as tz;
import 'package:torn_pda/main.dart';
import 'package:torn_pda/models/chat/chat_tone.dart';
import 'package:torn_pda/models/territory_map/alert_subscriptions.dart';
import 'package:torn_pda/providers/settings_provider.dart';
import 'package:torn_pda/utils/background_prefs.dart';
import 'package:torn_pda/utils/chat_notifications.dart';
import 'package:torn_pda/utils/shared_prefs.dart';
import 'package:torn_pda/widgets/chat/native_chat.dart';
import 'package:torn_pda/widgets/settings/alarm_permissions_dialog.dart';

// IDS
// 101 -> 110 profile cooldowns
// 201 travel arrival
// 211 travel departure
// 300 war targets status
// 400 loot
// 499 loot rangers
// 555 chain watcher
// 556 chain watch ending
// 677000 -> 677999 native chat alerts
// 678000 -> 678999 native chat reminders
// 777 script updates
const webviewNotificationIdPrefix = 88; // 88001, 88002, etc
const newItemsChannel = 'Alerts new items';

Future showNotification(Map payload, int notId) async {
  try {
    await showNotificationBoth(payload, notId);
  } catch (e, stackTrace) {
    logErrorToCrashlytics("Show notification", "$e", stackTrace);
  }
}

Future showNotificationBoth(Map payload, int notId) async {
  var onTapPayload = '';
  var channelId = '';
  var channelName = '';
  var channelDescription = '';

  String channel = '';
  String messageId = '';
  String tradeId = '';
  String assistId = '';
  String bulkDetails = '';

  if (payload.isNotEmpty) {
    channel = payload["channelId"] ?? '';
    messageId = payload["tornMessageId"] ?? '';
    tradeId = payload["tornTradeId"] ?? '';
    assistId = payload["assistId"] ?? '';
    bulkDetails = payload["bulkDetails"] ?? '';
    if (payload["tornChat"] != null) {
      channel = 'tornChat';
      bulkDetails = payload["message"] ?? 'Chat message received';
    }
  }

  String notificationIcon = "notification_icon";
  Color? notificationColor = Colors.grey;

  if (channel.contains("Alerts energy")) {
    notificationIcon = "notification_energy";
    notificationColor = Colors.green;
    onTapPayload += 'energy';
    channelId = 'Alerts energy';
    channelName = 'Alerts energy';
    channelDescription = 'Automatic alerts for energy';
  } else if (channel.contains("Alerts nerve")) {
    notificationIcon = "notification_nerve";
    notificationColor = Colors.red;
    onTapPayload += 'nerve';
    channelId = 'Alerts nerve';
    channelName = 'Alerts nerve';
    channelDescription = 'Automatic alerts for nerve';
  } else if (channel.contains("Alerts life")) {
    notificationIcon = "notification_life";
    notificationColor = Colors.red;
    onTapPayload += 'life';
    channelId = 'Alerts life';
    channelName = 'Alerts life';
    channelDescription = 'Automatic alerts for life';
  } else if (channel.contains("Alerts travel")) {
    notificationIcon = "notification_travel";
    notificationColor = Colors.blue;
    onTapPayload += 'travel';
    channelId = 'Alerts travel';
    channelName = 'Alerts travel';
    channelDescription = 'Automatic alerts for travel';
  } else if (channel.contains("Alerts restocks")) {
    notificationIcon = "notification_travel";
    notificationColor = Colors.blue;
    onTapPayload += 'restocks';
    channelId = 'Alerts restocks';
    channelName = 'Alerts restocks';
    channelDescription = 'Automatic alerts for foreign restocks';
  } else if (channel.contains("Alerts city shops")) {
    notificationIcon = "notification_city_shops";
    notificationColor = Colors.blue;
    onTapPayload += 'cityShops:${payload["shopId"] ?? ""}';
    channelId = 'Alerts city shops';
    channelName = 'Alerts city shops';
    channelDescription = 'Automatic alerts for city shop restocks';
  } else if (channel.contains("Alerts feedback")) {
    notificationColor = Colors.blue;
    onTapPayload += 'feedbackId:${payload["feedbackId"] ?? ""}';
    channelId = 'Alerts feedback';
    channelName = 'Alerts feedback';
    channelDescription = 'Automatic alerts for feedback';
  } else if (channel.contains("Alerts abroad stay")) {
    notificationIcon = "notification_travel";
    notificationColor = Colors.blue;
    onTapPayload += 'abroadStay';
    channelId = 'Alerts abroad stay';
    channelName = 'Alerts abroad stay';
    channelDescription = 'Automatic reminders while staying abroad';
  } else if (channel.contains("Alerts hospital")) {
    notificationIcon = "notification_hospital";
    notificationColor = Colors.orange[400];
    onTapPayload += 'hospital';
    channelId = 'Alerts hospital';
    channelName = 'Alerts hospital';
    channelDescription = 'Automatic alerts for hospital';
  } else if (channel.contains("Alerts drugs")) {
    notificationIcon = "notification_drugs";
    notificationColor = Colors.pink;
    onTapPayload += 'drugs';
    channelId = 'Alerts drugs';
    channelName = 'Alerts drugs';
    channelDescription = 'Automatic alerts for drugs';
  } else if (channel.contains("Alerts medical")) {
    notificationIcon = "notification_medical";
    notificationColor = Colors.pink;
    onTapPayload += 'medical';
    channelId = 'Alerts medical';
    channelName = 'Alerts medical';
    channelDescription = 'Automatic alerts for medical';
  } else if (channel.contains("Alerts booster")) {
    notificationIcon = "notification_booster";
    notificationColor = Colors.pink;
    onTapPayload += 'booster';
    channelId = 'Alerts booster';
    channelName = 'Alerts booster';
    channelDescription = 'Automatic alerts for booster';
  } else if (channel.contains("Alerts racing")) {
    notificationIcon = "notification_racing";
    notificationColor = Colors.orange[800];
    onTapPayload += 'racing';
    channelId = 'Alerts racing';
    channelName = 'Alerts racing';
    channelDescription = 'Automatic alerts for racing';
  } else if (channel.contains("Alerts messages")) {
    notificationIcon = "notification_messages";
    notificationColor = Colors.purple[700];
    // If payload comes from Firebase with a torn message (mail) id
    if (messageId != '') {
      onTapPayload += 'tornMessageId:$messageId';
    } else {
      onTapPayload += 'tornMessageId:0';
    }
    channelId = 'Alerts messages';
    channelName = 'Alerts messages';
    channelDescription = 'Automatic alerts for messages';
  } else if (channel.contains("Alerts events")) {
    notificationIcon = "notification_events";
    notificationColor = Colors.purple[700];
    onTapPayload += 'events';
    channelId = 'Alerts events';
    channelName = 'Alerts events';
    channelDescription = 'Automatic alerts for events';
  } else if (channel.contains("Alerts trades")) {
    notificationIcon = "notification_trades";
    notificationColor = Colors.green[700];
    // If payload comes from Firebase with a trade id
    if (tradeId != '') {
      onTapPayload += 'tornTradeId:$tradeId';
    } else {
      onTapPayload += 'tornTradeId:0';
    }
    channelId = 'Alerts trades';
    channelName = 'Alerts trades';
    channelDescription = 'Automatic alerts for trades';
  } else if (channel.contains("Alerts refills")) {
    notificationIcon = "notification_refills";
    notificationColor = Colors.blue;
    onTapPayload += 'refills';
    channelId = 'Alerts refills';
    channelName = 'Alerts refills';
    channelDescription = 'Automatic alerts for refills';
  } else if (channel.contains("Alerts stocks")) {
    notificationIcon = "notification_stock_market";
    notificationColor = Colors.green;
    onTapPayload += 'stockMarket';
    channelId = 'Alerts stocks';
    channelName = 'Alerts stocks';
    channelDescription = 'Automatic alerts for stocks';
  } else if (channel.contains("Alerts assists")) {
    notificationIcon = "notification_assists";
    notificationColor = Colors.red;
    onTapPayload += 'assistId:$assistId###assistDetails:${payload["body"]}###bulkDetails:$bulkDetails';
    channelId = 'Alerts assists';
    channelName = 'Alerts assists';
    channelDescription = 'Automatic alerts for assists';
  } else if (channel.contains("Alerts loot")) {
    notificationIcon = "notification_loot";
    notificationColor = Colors.red;
    onTapPayload += 'lootId:$assistId###bulkDetails:$bulkDetails';
    channelId = 'Alerts loot';
    channelName = 'Alerts loot';
    channelDescription = 'Automatic alerts for loot';
  } else if (channel.contains("Alerts retals")) {
    notificationIcon = "notification_retals";
    notificationColor = Colors.red;
    onTapPayload += 'retalId:$assistId###retalsNumber:$bulkDetails';
    channelId = 'Alerts retals';
    channelName = 'Alerts retals';
    channelDescription = 'Automatic alerts for retals';
  } else if (channel.contains("Alerts faction headlines")) {
    notificationIcon = "notification_icon";
    notificationColor = Colors.orange[900];
    onTapPayload += 'factionHeadlines';
    channelId = 'Alerts faction headlines';
    channelName = 'Alerts faction headlines';
    channelDescription = 'Automatic alerts for urgent faction headlines';
  } else if (channel.contains("Alerts test")) {
    notificationIcon = "notification_icon";
    notificationColor = Colors.grey;
    channelId = 'Alerts test';
    channelName = 'Alerts test';
    channelDescription = 'Alerts troubleshooting notification';
  } else if (channel.contains("Alerts information")) {
    notificationIcon = "notification_icon";
    notificationColor = Colors.grey;
    channelId = 'Alerts information';
    channelName = 'Alerts information';
    channelDescription = 'Information messages';
  } else if (channel.contains("tornChat")) {
    channelId = "Torn chat";
    channelName = "Torn chat";
    channelDescription = 'Torn chat notifications';
    onTapPayload += payload["nativeChatTap"] ?? 'tornChat';
    notificationIcon = "notification_chat";
    notificationColor = Colors.green;
  } else if (channel.contains("Alerts forums")) {
    notificationIcon = "notification_forums";
    notificationColor = Colors.green;
    onTapPayload += 'forums###$bulkDetails';
    channelId = 'Alerts forums';
    channelName = 'Alerts forums';
    channelDescription = 'Automatic alerts for forums';
  } else if (channel.contains("Alerts work stats")) {
    notificationIcon = "notification_icon";
    notificationColor = Colors.amber;
    channelId = 'Alerts work stats';
    channelName = 'Alerts work stats';
    channelDescription = 'Automatic alerts for work stats targets';
  } else if (channel == territoryAlertsChannel) {
    notificationColor = Colors.purple[700];
    onTapPayload += alertTapPayload(payload);
    channelId = territoryAlertsChannel;
    channelName = territoryAlertsChannel;
    channelDescription = 'Assaults and territory changes on the map';
  } else if (channel == newItemsChannel) {
    notificationIcon = "notification_travel";
    notificationColor = const Color(0xFF389500);
    channelId = newItemsChannel;
    channelName = newItemsChannel;
    channelDescription = 'New items in foreign shops';
  }

  String title = payload["title"] ?? "";
  String body = payload["body"] ?? "";
  if (channel.contains("tornChat")) {
    List<String> parts = (payload["message"] ?? "").split(":");

    title = parts.isNotEmpty ? parts[0].trim() : "";
    body = parts.length > 1 ? parts.sublist(1).join(":").trim() : "";
    if (await BackgroundPrefs().getDiscreetAt()) {
      title = discreetChatTitle;
      body = discreetChatBody;
    }
  }

  final tone = ChatTone.decode('${payload["chatTone"]}') ?? const ChatTone(ChatSound.silent);

  if (Platform.isAndroid) {
    final modifier = await getNotificationChannelsModifiers();

    // Add s for custom sounds
    if (channelId.contains("travel") || channelId.contains("assists") || channelId.contains("loot")) {
      channelId = "$channelId ${modifier.channelIdModifier} s";
      channelName = "$channelName ${modifier.channelIdModifier} s";
    } else if (channelId != territoryAlertsChannel && channelId != newItemsChannel) {
      channelId = "$channelId ${modifier.channelIdModifier}";
      channelName = "$channelName ${modifier.channelIdModifier}";
    }

    final platformChannelSpecifics = NotificationDetails(
      android: channel.contains("tornChat")
          ? await tornChatAndroidDetails(body, tone: tone)
          : AndroidNotificationDetails(
        channelId,
        channelName,
        channelDescription: channelDescription,
        styleInformation: const BigTextStyleInformation(''),
        priority: Priority.max,
        visibility: NotificationVisibility.public,
        icon: notificationIcon,
        color: notificationColor,
        ledOnMs: 1000,
        ledOffMs: 500,
        ticker: payload["title"],
      ),
    );

    await flutterLocalNotificationsPlugin.show(
      id: notId,
      title: title,
      body: body,
      notificationDetails: platformChannelSpecifics,
      // Set payload to be handled by local notifications
      payload: onTapPayload,
    );
  } else if (Platform.isIOS) {
    var platformChannelSpecifics = const NotificationDetails(
      iOS: DarwinNotificationDetails(presentSound: true, sound: 'slow_spring_board.aiff'),
    );
    if (channelName.contains("travel")) {
      platformChannelSpecifics = const NotificationDetails(
        iOS: DarwinNotificationDetails(presentSound: true, sound: 'aircraft_seatbelt.aiff'),
      );
    } else if (channelName.contains("assists")) {
      platformChannelSpecifics = const NotificationDetails(
        iOS: DarwinNotificationDetails(presentSound: true, sound: 'sword_clash.aiff'),
      );
    } else if (channelName.contains("loot")) {
      platformChannelSpecifics = const NotificationDetails(
        iOS: DarwinNotificationDetails(presentSound: true, sound: 'sword_clash.aiff'),
      );
    } else if (channelName.contains("retals")) {
      platformChannelSpecifics = const NotificationDetails(
        iOS: DarwinNotificationDetails(presentSound: true, sound: 'sword_clash.aiff'),
      );
    } else if (channelName.contains("race")) {
      platformChannelSpecifics = const NotificationDetails(
        iOS: DarwinNotificationDetails(presentSound: true, sound: 'car_start.aiff'),
      );
    } else if (channel.contains("tornChat")) {
      platformChannelSpecifics = NotificationDetails(iOS: tornChatIosDetails(tone));
    }

    await flutterLocalNotificationsPlugin.show(
      id: notId,
      title: title,
      body: body,
      notificationDetails: platformChannelSpecifics,
      // Set payload to be handled by local notifications
      payload: onTapPayload,
    );
  }
}

class VibrationModifier {
  String? channelIdModifier;
  Int64List? vibrationPattern;
}

Future<VibrationModifier> getNotificationChannelsModifiers({String? mod = ""}) async {
  var savedPattern = mod;
  if (mod == "") {
    savedPattern = await Prefs().getVibrationPattern();
  }

  final vibrationPatternLong = Int64List(8);
  vibrationPatternLong[0] = 0;
  vibrationPatternLong[1] = 400;
  vibrationPatternLong[2] = 400;
  vibrationPatternLong[3] = 600;
  vibrationPatternLong[4] = 400;
  vibrationPatternLong[5] = 800;
  vibrationPatternLong[6] = 400;
  vibrationPatternLong[7] = 1000;

  final vibrationPatternMedium = Int64List(5);
  vibrationPatternMedium[0] = 0;
  vibrationPatternMedium[1] = 400;
  vibrationPatternMedium[2] = 400;
  vibrationPatternMedium[3] = 400;
  vibrationPatternMedium[4] = 400;

  final vibrationPatternShort = Int64List(2);
  vibrationPatternShort[0] = 0;
  vibrationPatternShort[1] = 400;

  final vibrationPatternOff = Int64List(1);
  vibrationPatternOff[0] = 0;

  final modifier = VibrationModifier();
  if (savedPattern == "no-vib") {
    modifier.channelIdModifier = "no-vib";
    modifier.vibrationPattern = vibrationPatternOff;
  } else if (savedPattern == "short") {
    modifier.channelIdModifier = "short";
    modifier.vibrationPattern = vibrationPatternShort;
  } else if (savedPattern == "medium") {
    modifier.channelIdModifier = "medium";
    modifier.vibrationPattern = vibrationPatternMedium;
  } else if (savedPattern == "long") {
    modifier.channelIdModifier = "long";
    modifier.vibrationPattern = vibrationPatternLong;
  }

  return modifier;
}

Future<void> showChainStyleNotification(
  int id,
  String title,
  String body, {
  required String channel,
  required String description,
  String? tag,
  String payload = '',
}) async {
  final modifier = await getNotificationChannelsModifiers();
  final details = NotificationDetails(
    android: AndroidNotificationDetails(
      "$channel ${modifier.channelIdModifier}",
      "$channel ${modifier.channelIdModifier}",
      channelDescription: description,
      priority: Priority.high,
      visibility: NotificationVisibility.public,
      icon: 'notification_chain',
      tag: tag,
      color: Colors.red,
      ledColor: const Color.fromARGB(255, 255, 0, 0),
      ledOnMs: 1000,
      ledOffMs: 500,
    ),
    iOS: const DarwinNotificationDetails(presentSound: true, sound: 'slow_spring_board.aiff'),
  );
  await flutterLocalNotificationsPlugin.show(
    id: id,
    title: title,
    body: body,
    notificationDetails: details,
    payload: payload,
  );
}

Future configureNotificationChannels({String? mod = ""}) async {
  List<AndroidNotificationChannel> channels = [];

  final modifier = await getNotificationChannelsModifiers(mod: mod);

  channels.add(
    AndroidNotificationChannel(
      'Alerts test ${modifier.channelIdModifier}',
      'Alerts test ${modifier.channelIdModifier}',
      description: 'Alerts troubleshooting notification',
      importance: Importance.max,
      sound: const RawResourceAndroidNotificationSound('slow_spring_board'),
      vibrationPattern: modifier.vibrationPattern,
      enableLights: true,
      ledColor: const Color.fromARGB(255, 255, 0, 0),
    ),
  );

  channels.add(
    AndroidNotificationChannel(
      'Alerts travel ${modifier.channelIdModifier} s',
      'Alerts travel ${modifier.channelIdModifier} s',
      description: 'Automatic alerts for travel',
      importance: Importance.max,
      sound: const RawResourceAndroidNotificationSound('aircraft_seatbelt'),
      vibrationPattern: modifier.vibrationPattern,
      enableLights: true,
      ledColor: const Color.fromARGB(255, 255, 0, 0),
    ),
  );

  channels.add(
    AndroidNotificationChannel(
      'Alerts restocks ${modifier.channelIdModifier}',
      'Alerts restocks ${modifier.channelIdModifier}',
      description: 'Automatic alerts for foreign restocks',
      importance: Importance.max,
      sound: const RawResourceAndroidNotificationSound('slow_spring_board'),
      vibrationPattern: modifier.vibrationPattern,
      enableLights: true,
      ledColor: const Color.fromARGB(255, 255, 0, 0),
    ),
  );

  channels.add(
    AndroidNotificationChannel(
      'Alerts city shops ${modifier.channelIdModifier}',
      'Alerts city shops ${modifier.channelIdModifier}',
      description: 'Automatic alerts for city shop restocks',
      importance: Importance.max,
      sound: const RawResourceAndroidNotificationSound('slow_spring_board'),
      vibrationPattern: modifier.vibrationPattern,
      enableLights: true,
      ledColor: const Color.fromARGB(255, 255, 0, 0),
    ),
  );

  channels.add(
    AndroidNotificationChannel(
      'Alerts feedback ${modifier.channelIdModifier}',
      'Alerts feedback ${modifier.channelIdModifier}',
      description: 'Automatic alerts for feedback',
      importance: Importance.max,
      sound: const RawResourceAndroidNotificationSound('slow_spring_board'),
      vibrationPattern: modifier.vibrationPattern,
      enableLights: true,
      ledColor: const Color.fromARGB(255, 255, 0, 0),
    ),
  );

  channels.add(
    AndroidNotificationChannel(
      'Alerts abroad stay ${modifier.channelIdModifier}',
      'Alerts abroad stay ${modifier.channelIdModifier}',
      description: 'Automatic reminders while staying abroad',
      importance: Importance.max,
      sound: const RawResourceAndroidNotificationSound('slow_spring_board'),
      vibrationPattern: modifier.vibrationPattern,
      enableLights: true,
      ledColor: const Color.fromARGB(255, 255, 0, 0),
    ),
  );

  channels.add(
    AndroidNotificationChannel(
      'Manual travel ${modifier.channelIdModifier} s',
      'Manual travel ${modifier.channelIdModifier} s',
      description: 'Manual notifications for travel',
      importance: Importance.max,
      sound: const RawResourceAndroidNotificationSound('aircraft_seatbelt'),
      vibrationPattern: modifier.vibrationPattern,
      enableLights: true,
      ledColor: const Color.fromARGB(255, 255, 0, 0),
    ),
  );

  channels.add(
    AndroidNotificationChannel(
      'Manual flight departure ${modifier.channelIdModifier} s',
      'Manual flight departure ${modifier.channelIdModifier} s',
      description: 'Manual notifications for delayed flight departure',
      importance: Importance.max,
      sound: const RawResourceAndroidNotificationSound('aircraft_seatbelt'),
      vibrationPattern: modifier.vibrationPattern,
      enableLights: true,
      ledColor: const Color.fromARGB(255, 255, 0, 0),
    ),
  );

  channels.add(
    AndroidNotificationChannel(
      'Alerts energy ${modifier.channelIdModifier}',
      'Alerts energy ${modifier.channelIdModifier}',
      description: 'Automatic alerts for energy',
      importance: Importance.max,
      sound: const RawResourceAndroidNotificationSound('slow_spring_board'),
      vibrationPattern: modifier.vibrationPattern,
      enableLights: true,
      ledColor: const Color.fromARGB(255, 255, 0, 0),
    ),
  );

  channels.add(
    AndroidNotificationChannel(
      'Manual energy ${modifier.channelIdModifier}',
      'Manual energy ${modifier.channelIdModifier}',
      description: 'Manual notifications for energy',
      importance: Importance.max,
      sound: const RawResourceAndroidNotificationSound('slow_spring_board'),
      vibrationPattern: modifier.vibrationPattern,
      enableLights: true,
      ledColor: const Color.fromARGB(255, 255, 0, 0),
    ),
  );

  channels.add(
    AndroidNotificationChannel(
      'Alerts nerve ${modifier.channelIdModifier}',
      'Alerts nerve ${modifier.channelIdModifier}',
      description: 'Automatic alerts for nerve',
      importance: Importance.max,
      sound: const RawResourceAndroidNotificationSound('slow_spring_board'),
      vibrationPattern: modifier.vibrationPattern,
      enableLights: true,
      ledColor: const Color.fromARGB(255, 255, 0, 0),
    ),
  );

  channels.add(
    AndroidNotificationChannel(
      'Manual nerve ${modifier.channelIdModifier}',
      'Manual nerve ${modifier.channelIdModifier}',
      description: 'Manual notifications for nerve',
      importance: Importance.max,
      sound: const RawResourceAndroidNotificationSound('slow_spring_board'),
      vibrationPattern: modifier.vibrationPattern,
      enableLights: true,
      ledColor: const Color.fromARGB(255, 255, 0, 0),
    ),
  );

  channels.add(
    AndroidNotificationChannel(
      'Alerts hospital ${modifier.channelIdModifier}',
      'Alerts hospital ${modifier.channelIdModifier}',
      description: 'Automatic alerts for hospital',
      importance: Importance.max,
      sound: const RawResourceAndroidNotificationSound('slow_spring_board'),
      vibrationPattern: modifier.vibrationPattern,
      enableLights: true,
      ledColor: const Color.fromARGB(255, 255, 0, 0),
    ),
  );

  channels.add(
    AndroidNotificationChannel(
      'Manual hospital ${modifier.channelIdModifier}',
      'Manual hospital ${modifier.channelIdModifier}',
      description: 'Manual notifications for hospital',
      importance: Importance.max,
      sound: const RawResourceAndroidNotificationSound('slow_spring_board'),
      vibrationPattern: modifier.vibrationPattern,
      enableLights: true,
      ledColor: const Color.fromARGB(255, 255, 0, 0),
    ),
  );

  channels.add(
    AndroidNotificationChannel(
      'Manual jail ${modifier.channelIdModifier}',
      'Manual jail ${modifier.channelIdModifier}',
      description: 'Manual notifications for jail',
      importance: Importance.max,
      sound: const RawResourceAndroidNotificationSound('slow_spring_board'),
      vibrationPattern: modifier.vibrationPattern,
      enableLights: true,
      ledColor: const Color.fromARGB(255, 255, 0, 0),
    ),
  );

  channels.add(
    AndroidNotificationChannel(
      'Manual war ${modifier.channelIdModifier}',
      'Manual war ${modifier.channelIdModifier}',
      description: 'Manual notifications for war',
      importance: Importance.max,
      sound: const RawResourceAndroidNotificationSound('slow_spring_board'),
      vibrationPattern: modifier.vibrationPattern,
      enableLights: true,
      ledColor: const Color.fromARGB(255, 255, 0, 0),
    ),
  );

  channels.add(
    AndroidNotificationChannel(
      'Manual race start ${modifier.channelIdModifier}',
      'Manual race start ${modifier.channelIdModifier}',
      description: 'Manual notifications for race start',
      importance: Importance.max,
      sound: const RawResourceAndroidNotificationSound('car_start'),
      vibrationPattern: modifier.vibrationPattern,
      enableLights: true,
      ledColor: const Color.fromARGB(255, 255, 0, 0),
    ),
  );

  channels.add(
    AndroidNotificationChannel(
      'Alerts drugs ${modifier.channelIdModifier}',
      'Alerts drugs ${modifier.channelIdModifier}',
      description: 'Automatic alerts for drugs',
      importance: Importance.max,
      sound: const RawResourceAndroidNotificationSound('slow_spring_board'),
      vibrationPattern: modifier.vibrationPattern,
      enableLights: true,
      ledColor: const Color.fromARGB(255, 255, 0, 0),
    ),
  );

  channels.add(
    AndroidNotificationChannel(
      'Manual drugs ${modifier.channelIdModifier}',
      'Manual drugs ${modifier.channelIdModifier}',
      description: 'Manual notifications for drugs',
      importance: Importance.max,
      sound: const RawResourceAndroidNotificationSound('slow_spring_board'),
      vibrationPattern: modifier.vibrationPattern,
      enableLights: true,
      ledColor: const Color.fromARGB(255, 255, 0, 0),
    ),
  );

  channels.add(
    AndroidNotificationChannel(
      'Alerts racing ${modifier.channelIdModifier}',
      'Alerts racing ${modifier.channelIdModifier}',
      description: 'Automatic alerts for racing',
      importance: Importance.max,
      sound: const RawResourceAndroidNotificationSound('car_start'),
      vibrationPattern: modifier.vibrationPattern,
      enableLights: true,
      ledColor: const Color.fromARGB(255, 255, 0, 0),
    ),
  );

  channels.add(
    AndroidNotificationChannel(
      'Alerts messages ${modifier.channelIdModifier}',
      'Alerts messages ${modifier.channelIdModifier}',
      description: 'Automatic alerts for messages',
      importance: Importance.max,
      sound: const RawResourceAndroidNotificationSound('slow_spring_board'),
      vibrationPattern: modifier.vibrationPattern,
      enableLights: true,
      ledColor: const Color.fromARGB(255, 255, 0, 0),
    ),
  );

  channels.add(
    AndroidNotificationChannel(
      'Alerts events ${modifier.channelIdModifier}',
      'Alerts events ${modifier.channelIdModifier}',
      description: 'Automatic alerts for events',
      importance: Importance.max,
      sound: const RawResourceAndroidNotificationSound('slow_spring_board'),
      vibrationPattern: modifier.vibrationPattern,
      enableLights: true,
      ledColor: const Color.fromARGB(255, 255, 0, 0),
    ),
  );

  channels.add(
    AndroidNotificationChannel(
      'Alerts trades ${modifier.channelIdModifier}',
      'Alerts trades ${modifier.channelIdModifier}',
      description: 'Automatic alerts for trades',
      importance: Importance.max,
      sound: const RawResourceAndroidNotificationSound('slow_spring_board'),
      vibrationPattern: modifier.vibrationPattern,
      enableLights: true,
      ledColor: const Color.fromARGB(255, 255, 0, 0),
    ),
  );

  channels.add(
    AndroidNotificationChannel(
      'Alerts loot ${modifier.channelIdModifier} s',
      'Alerts loot ${modifier.channelIdModifier} s',
      description: 'Automatic alerts for loot',
      importance: Importance.max,
      sound: const RawResourceAndroidNotificationSound('sword_clash'),
      vibrationPattern: modifier.vibrationPattern,
      enableLights: true,
      ledColor: const Color.fromARGB(255, 255, 0, 0),
    ),
  );

  channels.add(
    AndroidNotificationChannel(
      'Manual loot ${modifier.channelIdModifier}',
      'Manual loot ${modifier.channelIdModifier}',
      description: 'Manual notifications for loot',
      importance: Importance.max,
      sound: const RawResourceAndroidNotificationSound('sword_clash'),
      vibrationPattern: modifier.vibrationPattern,
      enableLights: true,
      ledColor: const Color.fromARGB(255, 255, 0, 0),
    ),
  );

  channels.add(
    AndroidNotificationChannel(
      'Manual life ${modifier.channelIdModifier}',
      'Manual life ${modifier.channelIdModifier}',
      description: 'Manual notifications for life',
      importance: Importance.max,
      sound: const RawResourceAndroidNotificationSound('slow_spring_board'),
      vibrationPattern: modifier.vibrationPattern,
      enableLights: true,
      ledColor: const Color.fromARGB(255, 255, 0, 0),
    ),
  );

  channels.add(
    AndroidNotificationChannel(
      'Alerts life ${modifier.channelIdModifier}',
      'Alerts life ${modifier.channelIdModifier}',
      description: 'Automatic alerts for life',
      importance: Importance.max,
      sound: const RawResourceAndroidNotificationSound('slow_spring_board'),
      vibrationPattern: modifier.vibrationPattern,
      enableLights: true,
      ledColor: const Color.fromARGB(255, 255, 0, 0),
    ),
  );

  channels.add(
    AndroidNotificationChannel(
      'Alerts medical ${modifier.channelIdModifier}',
      'Alerts medical ${modifier.channelIdModifier}',
      description: 'Automatic alerts for medical',
      importance: Importance.max,
      sound: const RawResourceAndroidNotificationSound('slow_spring_board'),
      vibrationPattern: modifier.vibrationPattern,
      enableLights: true,
      ledColor: const Color.fromARGB(255, 255, 0, 0),
    ),
  );

  channels.add(
    AndroidNotificationChannel(
      'Manual medical ${modifier.channelIdModifier}',
      'Manual medical ${modifier.channelIdModifier}',
      description: 'Manual notifications for medical',
      importance: Importance.max,
      sound: const RawResourceAndroidNotificationSound('slow_spring_board'),
      vibrationPattern: modifier.vibrationPattern,
      enableLights: true,
      ledColor: const Color.fromARGB(255, 255, 0, 0),
    ),
  );

  channels.add(
    AndroidNotificationChannel(
      'Alerts booster ${modifier.channelIdModifier}',
      'Alerts booster ${modifier.channelIdModifier}',
      description: 'Automatic alerts for booster',
      importance: Importance.max,
      sound: const RawResourceAndroidNotificationSound('slow_spring_board'),
      vibrationPattern: modifier.vibrationPattern,
      enableLights: true,
      ledColor: const Color.fromARGB(255, 255, 0, 0),
    ),
  );

  channels.add(
    AndroidNotificationChannel(
      'Manual booster ${modifier.channelIdModifier}',
      'Manual booster ${modifier.channelIdModifier}',
      description: 'Manual notifications for booster',
      importance: Importance.max,
      sound: const RawResourceAndroidNotificationSound('slow_spring_board'),
      vibrationPattern: modifier.vibrationPattern,
      enableLights: true,
      ledColor: const Color.fromARGB(255, 255, 0, 0),
    ),
  );

  channels.add(
    AndroidNotificationChannel(
      'Alerts stale user ${modifier.channelIdModifier}',
      'Alerts stale user ${modifier.channelIdModifier}',
      description: 'Automatic alerts for inactivity',
      importance: Importance.max,
      sound: const RawResourceAndroidNotificationSound('slow_spring_board'),
      vibrationPattern: modifier.vibrationPattern,
      enableLights: true,
      ledColor: const Color.fromARGB(255, 255, 0, 0),
    ),
  );

  channels.add(
    AndroidNotificationChannel(
      'Alerts refills ${modifier.channelIdModifier}',
      'Alerts refills ${modifier.channelIdModifier}',
      description: 'Automatic alerts for refills',
      importance: Importance.max,
      sound: const RawResourceAndroidNotificationSound('slow_spring_board'),
      vibrationPattern: modifier.vibrationPattern,
      enableLights: true,
      ledColor: const Color.fromARGB(255, 255, 0, 0),
    ),
  );

  channels.add(
    AndroidNotificationChannel(
      'Alerts stocks ${modifier.channelIdModifier}',
      'Alerts stocks ${modifier.channelIdModifier}',
      description: 'Automatic alerts for stocks',
      importance: Importance.max,
      sound: const RawResourceAndroidNotificationSound('slow_spring_board'),
      vibrationPattern: modifier.vibrationPattern,
      enableLights: true,
      ledColor: const Color.fromARGB(255, 255, 0, 0),
    ),
  );

  channels.add(
    AndroidNotificationChannel(
      'Alerts assists ${modifier.channelIdModifier} s',
      'Alerts assists ${modifier.channelIdModifier} s',
      description: 'Automatic alerts for assists',
      importance: Importance.max,
      sound: const RawResourceAndroidNotificationSound('sword_clash'),
      vibrationPattern: modifier.vibrationPattern,
      enableLights: true,
      ledColor: const Color.fromARGB(255, 255, 0, 0),
    ),
  );

  channels.add(
    AndroidNotificationChannel(
      'Alerts retals ${modifier.channelIdModifier} s',
      'Alerts retals ${modifier.channelIdModifier} s',
      description: 'Automatic alerts for retals',
      importance: Importance.max,
      sound: const RawResourceAndroidNotificationSound('sword_clash'),
      vibrationPattern: modifier.vibrationPattern,
      enableLights: true,
      ledColor: const Color.fromARGB(255, 255, 0, 0),
    ),
  );

  channels.add(
    AndroidNotificationChannel(
      'Alerts faction headlines ${modifier.channelIdModifier}',
      'Alerts faction headlines ${modifier.channelIdModifier}',
      description: 'Automatic alerts for urgent faction headlines',
      importance: Importance.max,
      sound: const RawResourceAndroidNotificationSound('slow_spring_board'),
      vibrationPattern: modifier.vibrationPattern,
      enableLights: true,
      ledColor: const Color.fromARGB(255, 255, 0, 0),
    ),
  );

  channels.add(
    AndroidNotificationChannel(
      'Manual chain ${modifier.channelIdModifier}',
      'Manual chain ${modifier.channelIdModifier}',
      description: 'Manual notifications for chain',
      importance: Importance.max,
      sound: const RawResourceAndroidNotificationSound('slow_spring_board'),
      vibrationPattern: modifier.vibrationPattern,
      enableLights: true,
      ledColor: const Color.fromARGB(255, 255, 0, 0),
    ),
  );

  channels.add(
    AndroidNotificationChannel(
      'Stakeouts ${modifier.channelIdModifier}',
      'Stakeouts ${modifier.channelIdModifier}',
      description: 'Stakeout alerts',
      importance: Importance.max,
      sound: const RawResourceAndroidNotificationSound('slow_spring_board'),
      vibrationPattern: modifier.vibrationPattern,
      enableLights: true,
      ledColor: const Color.fromARGB(255, 255, 0, 0),
    ),
  );

  channels.add(
    AndroidNotificationChannel(
      'Manual scripts ${modifier.channelIdModifier}',
      'Manual scripts ${modifier.channelIdModifier}',
      description: 'Manual notifications for scripts',
      importance: Importance.max,
      sound: const RawResourceAndroidNotificationSound('slow_spring_board'),
      vibrationPattern: modifier.vibrationPattern,
      enableLights: true,
      ledColor: const Color.fromARGB(255, 255, 0, 0),
    ),
  );

  channels.add(
    AndroidNotificationChannel(
      'Alerts forums ${modifier.channelIdModifier} s',
      'Alerts forums ${modifier.channelIdModifier}',
      description: 'Automatic alerts for forums',
      importance: Importance.max,
      sound: const RawResourceAndroidNotificationSound('slow_spring_board'),
      vibrationPattern: modifier.vibrationPattern,
      enableLights: true,
      ledColor: const Color.fromARGB(255, 255, 0, 0),
    ),
  );

  if (pdaChat().session.compiled) {
    // Sendbird era ids keep user customizations
    await flutterLocalNotificationsPlugin
        .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
        ?.createNotificationChannelGroup(
          const AndroidNotificationChannelGroup('sendbird', 'Torn chat', description: 'Torn chat notifications'),
        );
    channels.add(
      AndroidNotificationChannel(
        'Torn chat ${modifier.channelIdModifier} s',
        'Torn chat ${modifier.channelIdModifier} s',
        groupId: 'sendbird',
        description: 'Torn chat notifications',
        importance: Importance.max,
        sound: const RawResourceAndroidNotificationSound('keyboard'),
        vibrationPattern: modifier.vibrationPattern,
        enableLights: true,
        ledColor: const Color.fromARGB(255, 255, 0, 0),
      ),
    );
  }

  channels.add(
    AndroidNotificationChannel(
      'Manual scripts ${modifier.channelIdModifier}',
      'Manual scripts ${modifier.channelIdModifier}',
      description: 'Manual notifications for scripts',
      importance: Importance.max,
      sound: const RawResourceAndroidNotificationSound('slow_spring_board'),
      vibrationPattern: modifier.vibrationPattern,
      enableLights: true,
      ledColor: const Color.fromARGB(255, 255, 0, 0),
    ),
  );

  channels.add(
    AndroidNotificationChannel(
      'Manual webview ${modifier.channelIdModifier}',
      'Manual webview ${modifier.channelIdModifier}',
      description: 'Manual notifications from browser',
      importance: Importance.max,
      sound: const RawResourceAndroidNotificationSound('slow_spring_board'),
      vibrationPattern: modifier.vibrationPattern,
      enableLights: true,
      ledColor: const Color.fromARGB(255, 255, 0, 0),
    ),
  );

  channels.add(
    AndroidNotificationChannel(
      'Alerts information ${modifier.channelIdModifier} s',
      'Alerts information ${modifier.channelIdModifier} s',
      description: 'Information messages',
      importance: Importance.max,
      sound: const RawResourceAndroidNotificationSound('aircraft_seatbelt'),
      vibrationPattern: modifier.vibrationPattern,
      enableLights: true,
      ledColor: const Color.fromARGB(255, 255, 0, 0),
    ),
  );

  channels.add(
    AndroidNotificationChannel(
      'Alerts work stats ${modifier.channelIdModifier}',
      'Alerts work stats ${modifier.channelIdModifier}',
      description: 'Automatic alerts for work stats targets',
      importance: Importance.max,
      sound: const RawResourceAndroidNotificationSound('slow_spring_board'),
      vibrationPattern: modifier.vibrationPattern,
      enableLights: true,
      ledColor: const Color.fromARGB(255, 255, 0, 0),
    ),
  );

  // Topic alerts can't carry the vibration suffix
  channels.add(
    const AndroidNotificationChannel(
      territoryAlertsChannel,
      territoryAlertsChannel,
      description: 'Assaults and territory changes on the map',
      importance: Importance.max,
      enableLights: true,
      ledColor: Color.fromARGB(255, 255, 0, 0),
    ),
  );

  channels.add(
    const AndroidNotificationChannel(
      newItemsChannel,
      newItemsChannel,
      description: 'New items in foreign shops',
      importance: Importance.max,
      enableLights: true,
      ledColor: Color.fromARGB(255, 255, 0, 0),
    ),
  );

  for (final channel in channels) {
    await flutterLocalNotificationsPlugin
        .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
        ?.createNotificationChannel(channel);
  }
}

Future reconfigureNotificationChannels({String? mod}) async {
  if (Platform.isAndroid) {
    const platform = MethodChannel('tornpda.channel');
    platform.invokeMethod('deleteNotificationChannels');
    configureNotificationChannels(mod: mod);
  }
}

Future assessExactAlarmsPermissionsAndroid(BuildContext context, SettingsProvider settingsProvider) async {
  final androidImplementation = flutterLocalNotificationsPlugin
      .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()!;
  exactAlarmsPermissionAndroid = await androidImplementation.canScheduleExactNotifications() ?? false;

  if (!exactAlarmsPermissionAndroid) {
    // 0 > Never requested
    // 1 > Native permission requested
    // 2 > Torn PDA dialog shown
    int permissionLevel = settingsProvider.exactPermissionDialogShownAndroid;

    // If we never requested permission before, show the system dialog
    if (permissionLevel == 0) {
      exactAlarmsPermissionAndroid = await androidImplementation.requestExactAlarmsPermission() ?? false;
      settingsProvider.exactPermissionDialogShownAndroid = 1;
    }
    // If system dialog was shown, show own Torn PDA dialog
    else if (permissionLevel == 1) {
      await showDialog(
        useRootNavigator: false,
        context: context,
        barrierDismissible: false,
        builder: (context) {
          return AlarmPermissionsDialog();
        },
      );
    }
  }
}

/// Android alarm for targets the system clock cannot hold as SET_TIMER is capped at 86400 seconds
Future<void> scheduleAlarmGradeNotificationAndroid({
  required int notificationId,
  required String channelName,
  required String channelDescription,
  required String title,
  required String body,
  required DateTime targetTime,
  required String payload,
  required String sound,
  bool playSound = true,
  bool vibrate = true,
  String icon = 'notification_icon',
}) async {
  if (!Platform.isAndroid) return;

  final modifier = await getNotificationChannelsModifiers();
  final channelId = "$channelName ${modifier.channelIdModifier}";

  final androidPlatformChannelSpecifics = AndroidNotificationDetails(
    channelId,
    channelId,
    channelDescription: channelDescription,
    importance: Importance.max,
    priority: Priority.max,
    visibility: NotificationVisibility.public,
    category: AndroidNotificationCategory.alarm,
    audioAttributesUsage: AudioAttributesUsage.alarm,
    playSound: playSound,
    sound: playSound ? RawResourceAndroidNotificationSound(sound) : null,
    enableVibration: vibrate,
    vibrationPattern: vibrate ? modifier.vibrationPattern : null,
    // FLAG_INSISTENT, repeats until dismissed, bounded by timeoutAfter so that it cannot ring forever
    additionalFlags: Int32List.fromList([4]),
    timeoutAfter: 600000,
    icon: icon,
    color: Colors.grey,
    ledColor: const Color.fromARGB(255, 255, 0, 0),
    ledOnMs: 1000,
    ledOffMs: 500,
  );

  await flutterLocalNotificationsPlugin.zonedSchedule(
    id: notificationId,
    title: title,
    body: body,
    scheduledDate: tz.TZDateTime.from(targetTime, tz.local),
    notificationDetails: NotificationDetails(android: androidPlatformChannelSpecifics),
    payload: payload,
    androidScheduleMode: exactAlarmsPermissionAndroid
        ? AndroidScheduleMode.exactAllowWhileIdle
        : AndroidScheduleMode.inexactAllowWhileIdle,
  );
}

// Reached by name from the platforms
@pragma('vm:entry-point')
Future<void> tornChatBackgroundResponse(NotificationResponse response) => chatBackgroundResponse(response);

@pragma('vm:entry-point')
Future<void> tornChatReplyMain() => chatReplyMain();
