import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:squawk/squawk.dart';
import 'package:torn_pda/models/territory_map/squawk_access.dart';
import 'package:torn_pda/utils/firebase_functions.dart';

const squawkBadgeTimeout = Duration(seconds: 10);

Future<Map<String, Object?>> callSquawkFunction(String name, Map<String, Object?> data) async {
  try {
    final answer = await firebaseFunctions.callSquawkFunction(name, data);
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
  await callSquawkFunction('reportEntry', {'race': race, 'format': format, 'playerId': playerId, 'reason': reason});
}

Future<bool> hasSquawkBasicBadge(int playerId) async {
  final doc = await FirebaseFirestore.instance.collection('badges').doc('$playerId').get().timeout(squawkBadgeTimeout);
  return doc.data()?['basic'] != null;
}

Future<SquawkGate> fetchSquawkGate(int playerId) async {
  final doc = await FirebaseFirestore.instance
      .collection(squawkGateCollection)
      .doc('$playerId')
      .get()
      .timeout(squawkGateTimeout);
  return squawkGateOf(doc.data());
}
