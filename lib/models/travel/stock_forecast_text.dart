import 'package:intl/intl.dart';
import 'package:torn_pda/models/travel/arrival_forecast.dart';

String marginText(Duration margin) => margin > const Duration(minutes: 120)
    ? "${(margin.inSeconds / 3600).round()}h"
    : "${(margin.inSeconds / 60).round()}m";

String durationText(Duration duration) =>
    "${duration.inHours.toString().padLeft(2, "0")}h ${duration.inMinutes.remainder(60).toString().padLeft(2, "0")}m";

int averageSeconds(List<int> elapsed) => elapsed.isEmpty ? 0 : elapsed.reduce((a, b) => a + b) ~/ elapsed.length;

String? arrivalAmountText(ArrivalStock? arrival) {
  if (arrival == null) return null;
  if (arrivesEmpty(arrival)) return "Empty";
  final number = NumberFormat("#,##0", "en_US");
  final (:low, :high) = arrivalRange(arrival);
  if (low != high) return "${number.format(low)} to ${number.format(high)}";
  return number.format(high);
}
