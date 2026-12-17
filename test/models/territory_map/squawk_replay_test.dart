import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:squawk/squawk.dart';
import 'package:torn_pda/models/territory_map/squawk_replay.dart';

bool _shown({
  int era = physicsVersion,
  bool hasReplay = true,
  int entryId = 200,
  int myId = 100,
  RigKind? rig = RigKind.sparrow,
}) => replayRaceShown(era: era, hasReplay: hasReplay, entryId: entryId, myId: myId, rig: rig);

void main() {
  test('only a rival lap on this physics can be raced', () {
    expect(_shown(), isTrue);
    expect(_shown(entryId: 100), isFalse);
    expect(_shown(era: physicsVersion + 1), isFalse);
    expect(_shown(hasReplay: false), isFalse);
    expect(_shown(rig: RigKind.dragonfly), isTrue);
    expect(_shown(rig: RigKind.jet), isTrue);
    expect(_shown(rig: null), isFalse);
  });

  test('a replay file must fit the recording limit', () {
    expect(replayBytesFit(Uint8List(10)), isTrue);
    expect(replayBytesFit(Uint8List(maxRecordingBytes)), isTrue);
    expect(replayBytesFit(Uint8List(maxRecordingBytes + 1)), isFalse);
    expect(replayBytesFit(Uint8List(0)), isFalse);
    expect(replayBytesFit(null), isFalse);
  });
}
