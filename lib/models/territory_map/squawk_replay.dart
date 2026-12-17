import 'dart:typed_data';

import 'package:squawk/squawk.dart';

enum ReplayProblem { missing, failed }

String squawkReplayPath(String race, int era, int playerId) => 'squawk/replays/$race/p$era/$playerId.bin';

bool replayRaceShown({
  required int era,
  required bool hasReplay,
  required int entryId,
  required int myId,
  required RigKind? rig,
}) => era == physicsVersion && hasReplay && entryId != myId && rig != null;

bool replayBytesFit(Uint8List? bytes) => bytes != null && bytes.isNotEmpty && bytes.length <= maxRecordingBytes;

String replayProblemText(ReplayProblem problem) =>
    problem == ReplayProblem.missing ? 'Ghost not available' : 'Could not load the ghost';
