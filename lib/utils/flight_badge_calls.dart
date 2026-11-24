import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:torn_flight/torn_flight.dart';
import 'package:torn_pda/models/territory_map/flight_access.dart';
import 'package:torn_pda/utils/firebase_functions.dart';

const flightBadgeTimeout = Duration(seconds: 10);

Future<Map<String, Object?>> callFlightFunction(String name, Map<String, Object?> data) async {
  try {
    final answer = await firebaseFunctions.callFlightFunction(name, data);
    return answer is Map ? Map<String, Object?>.from(answer) : const {};
  } on FirebaseFunctionsException catch (e) {
    final details = e.details;
    throw SessionCallFailed(e.code, details is Map ? details['reason'] as String? : null);
  }
}

Future<void> reportEntry({
  required String race,
  required int format,
  required int playerId,
  String reason = 'impossible',
}) async {
  await callFlightFunction('reportEntry', {'race': race, 'format': format, 'playerId': playerId, 'reason': reason});
}

Future<bool> hasFlightBasicBadge(int playerId) async {
  final doc = await FirebaseFirestore.instance.collection('badges').doc('$playerId').get().timeout(flightBadgeTimeout);
  return doc.data()?['basic'] != null;
}

Future<int> fetchListedFlightLevel(int playerId) async {
  final doc = await FirebaseFirestore.instance
      .collection(flightGateCollection)
      .doc('$playerId')
      .get()
      .timeout(flightGateTimeout);
  return flightLevelOf(doc.data()?['level']);
}
