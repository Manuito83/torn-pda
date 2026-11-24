import 'dart:convert';

import 'package:torn_pda/models/appwidget/appwidget_api_model.dart';
import 'package:torn_pda/utils/country_check.dart';

/// Widget store keys, times in epoch seconds
Map<String, Object> appWidgetStoreValues(AppWidgetApiModel user, {required int now}) {
  final serverTime = user.serverTime ?? now;
  int endTime(int? secondsLeft) => secondsLeft != null && secondsLeft > 0 ? serverTime + secondsLeft : 0;

  final drugEnd = endTime(user.cooldowns?.drug);
  final boosterEnd = endTime(user.cooldowns?.booster);
  final medicalEnd = endTime(user.cooldowns?.medical);
  final bankEnd = endTime(user.cityBank?.timeLeft);

  final state = user.status?.state;
  var travelState = 'none';
  if (isTraveling(state: state)) {
    travelState = 'traveling';
  } else if (state == 'Abroad' || isInForeignHospital(state: state, description: user.status?.description)) {
    travelState = 'abroad';
  }

  final icons = <Map<String, Object>>[];
  (user.icons?.toJson() ?? {}).forEach((id, text) {
    if (text == null) return;
    if (id == 'icon12' && (user.life?.current ?? 0) > (user.life?.maximum ?? 0) / 4) return;
    final number = int.tryParse(id.replaceFirst('icon', '')) ?? 0;
    var until = 0;
    if (number == 15 || number == 16) {
      until = user.status?.until ?? 0;
    } else if (number == 29) {
      until = bankEnd;
    } else if (number >= 39 && number <= 43) {
      until = boosterEnd;
    } else if (number >= 44 && number <= 48) {
      until = medicalEnd;
    } else if (number >= 49 && number <= 53) {
      until = drugEnd;
    }
    icons.add({'id': id, 'until': until});
  });

  return {
    'drug_end': drugEnd,
    'booster_end': boosterEnd,
    'medical_end': medicalEnd,
    'bank_end': bankEnd,
    'energy_full_at': endTime(user.energy?.fulltime),
    'nerve_full_at': endTime(user.nerve?.fulltime),
    'happy_full_at': endTime(user.happy?.fulltime),
    'life_full_at': endTime(user.life?.fulltime),
    'travel_state': travelState,
    'travel_destination': user.travel?.destination ?? '',
    'travel_departure': travelState == 'none' ? 0 : user.travel?.departed ?? 0,
    'travel_arrival': travelState == 'none' ? 0 : user.travel?.timestamp ?? 0,
    'chain_timeout_end': endTime(user.chain?.timeout),
    'chain_cooldown_end': endTime(user.chain?.cooldown),
    'status_icons': jsonEncode(icons),
  };
}
