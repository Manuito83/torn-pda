import 'dart:typed_data';

import 'package:torn_flight/torn_flight.dart';

enum GhostProblem { missing, failed }

String flightGhostPath(String race, int era, int playerId) => 'flight/ghosts/$race/p$era/$playerId.bin';

bool ghostRaceShown({
  required int era,
  required bool hasGhost,
  required int entryId,
  required int myId,
  required AircraftKind? aircraft,
}) => era == physicsVersion && hasGhost && entryId != myId && aircraft != null;

bool ghostBytesFit(Uint8List? bytes) => bytes != null && bytes.isNotEmpty && bytes.length <= maxRecordingBytes;

String ghostProblemText(GhostProblem problem) =>
    problem == GhostProblem.missing ? 'Ghost not available' : 'Could not load the ghost';
