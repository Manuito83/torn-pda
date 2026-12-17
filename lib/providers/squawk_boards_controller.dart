import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:torn_pda/models/friends/friend_model.dart';
import 'package:torn_pda/models/territory_map/squawk_board_factions.dart';
import 'package:torn_pda/models/territory_map/squawk_board_filters.dart';
import 'package:torn_pda/models/territory_map/squawk_boards.dart';
import 'package:torn_pda/models/territory_map/squawk_replay.dart';
import 'package:torn_pda/providers/friends_provider.dart';
import 'package:torn_pda/utils/remote_files.dart';
import 'package:torn_pda/utils/user_helper.dart';

const _deadline = Duration(seconds: 20);

enum BoardState { idle, loading, ready, empty }

enum BoardError { missing, failed }

class BoardLoad<T> {
  const BoardLoad({this.state = BoardState.idle, this.data, this.error});

  final BoardState state;
  final T? data;
  final BoardError? error;
}

// Null if missing, no bytes on 304
typedef BoardDownload = Future<({Uint8List? bytes, String etag})?> Function(String path, String etag);

Future<({Uint8List? bytes, String etag})?> _remoteDownload(String path, String etag) async {
  try {
    return await RemoteFiles().download(path, etag: etag);
  } on HttpStatusException catch (e) {
    if (e.status == 404) return null;
    rethrow;
  }
}

Set<int> _friendIds(FriendsProvider? friends) => {
  for (final friend in friends?.allFriends ?? const <FriendModel>[])
    if (friend.playerId != null) friend.playerId!,
};

class SquawkBoardsController extends ChangeNotifier {
  SquawkBoardsController({
    FriendsProvider? friends,
    BoardDownload? download,
    Set<int> Function()? readFriendIds,
    int Function()? readPlayerId,
    int Function()? readFactionId,
    this.deadline = _deadline,
  }) : _download = download ?? _remoteDownload,
       _readFriendIds = readFriendIds ?? (() => _friendIds(friends)),
       _readPlayerId = readPlayerId ?? (() => UserHelper.playerId),
       _readFactionId = readFactionId ?? (() => UserHelper.factionId);

  final BoardDownload _download;
  final Set<int> Function() _readFriendIds;
  final int Function() _readPlayerId;
  final int Function() _readFactionId;
  final Duration deadline;
  final _loads = <String, Object>{};
  final _etags = <String, String>{};
  final _sortedRacers = <PointsPeriod, List<BoardRacer>>{};
  bool _disposed = false;

  BoardLoad<T> _read<T>(String path) {
    final load = _loads[path];
    return load is BoardLoad<T> ? load : BoardLoad<T>();
  }

  BoardLoad<RacersFile> get racers => _read(squawkRacersPath);
  BoardLoad<HoursFile> get hours => _read(squawkHoursPath);
  BoardLoad<FactionsFile> get factions => _read(squawkFactionsPath);
  BoardLoad<StatsFile> get stats => _read(squawkStatsPath);

  BoardLoad<RaceBoard> race(String race, int era) => _read(squawkRacePath(race, era));

  int? currentEra(String race) => stats.data?.races[race]?.era;

  Future<void> loadRacers() => _load(squawkRacersPath, racersFromGzip);

  Future<void> loadHours() => _load(squawkHoursPath, hoursFromGzip);

  Future<void> loadFactions() => _load(squawkFactionsPath, factionsFromGzip);

  Future<void> loadStats() => _load(squawkStatsPath, statsFromGzip);

  Future<void> loadRace(String race, int era) => _load(squawkRacePath(race, era), raceBoardFromGzip);

  Future<void> _load<T>(String path, T Function(Uint8List bytes) decode) async {
    final old = _read<T>(path);
    if (_disposed || old.state == BoardState.loading) return;
    _loads[path] = BoardLoad<T>(state: BoardState.loading, data: old.data);
    // Sheets start loads while building
    await null;
    if (_disposed) return;
    notifyListeners();
    final kept = old.data == null ? BoardState.empty : BoardState.ready;
    BoardLoad<T> result;
    try {
      final answer = await _fetch(path, decode).timeout(deadline);
      if (answer == null) {
        _etags.remove(path);
        result = const BoardLoad(state: BoardState.empty, error: BoardError.missing);
      } else {
        if (answer.etag != null) _etags[path] = answer.etag!;
        final data = answer.data ?? old.data;
        result = BoardLoad<T>(state: data == null ? BoardState.empty : BoardState.ready, data: data);
      }
    } catch (e) {
      debugPrint('squawk boards: $path failed: $e');
      result = BoardLoad<T>(state: kept, data: old.data, error: BoardError.failed);
    }
    if (_disposed) return;
    _loads[path] = result;
    if (path == squawkRacersPath) _sortedRacers.clear();
    notifyListeners();
  }

  Future<({T? data, String? etag})?> _fetch<T>(String path, T Function(Uint8List bytes) decode) async {
    final download = await _download(path, _etags[path] ?? '');
    if (download == null) return null;
    final bytes = download.bytes;
    final data = bytes == null ? null : await compute(decode, bytes);
    return (data: data, etag: bytes == null ? null : download.etag);
  }

  Future<({Uint8List? bytes, ReplayProblem? problem})> loadReplay(String race, int era, int playerId) async {
    final path = squawkReplayPath(race, era, playerId);
    try {
      final bytes = (await _download(path, '').timeout(deadline))?.bytes;
      return replayBytesFit(bytes) ? (bytes: bytes, problem: null) : (bytes: null, problem: ReplayProblem.missing);
    } catch (e) {
      debugPrint('squawk boards: $path failed: $e');
      return (bytes: null, problem: ReplayProblem.failed);
    }
  }

  BoardFilter filterFor(BoardScope scope, {String query = ''}) => BoardFilter(
    scope: scope,
    myId: _readPlayerId(),
    myFaction: _readFactionId(),
    friendIds: _readFriendIds(),
    query: query,
  );

  List<BoardRacer> racerRows(PointsPeriod period, {BoardScope scope = BoardScope.everyone, String query = ''}) {
    final all = _sortedRacers.putIfAbsent(
      period,
      () => [...?racers.data?.racers]..sort((a, b) => a.placeIn(period).compareTo(b.placeIn(period))),
    );
    return filterBoard(all, filterFor(scope, query: query));
  }

  BoardStanding<BoardRacer> racerStanding(PointsPeriod period) =>
      standingOf(racers.data?.racers ?? const [], _readPlayerId(), (p) => p.placeIn(period));

  List<HoursRacer> hourRows({BoardScope scope = BoardScope.everyone, String query = ''}) =>
      filterBoard(hours.data?.racers ?? const [], filterFor(scope, query: query));

  BoardStanding<HoursRacer> hoursStanding() =>
      standingOf(hours.data?.racers ?? const [], _readPlayerId(), (p) => p.rank);

  List<RaceEntry> raceRows(String race, int era, {BoardScope scope = BoardScope.everyone, String query = ''}) =>
      filterBoard(this.race(race, era).data?.entries ?? const [], filterFor(scope, query: query));

  BoardStanding<RaceEntry> raceStanding(String race, int era, {bool? hasLap}) {
    final board = this.race(race, era).data;
    return standingOf(
      board?.entries ?? const [],
      _readPlayerId(),
      (e) => e.place,
      capped: board?.capped ?? false,
      hasEntry: hasLap,
    );
  }

  List<BoardFaction> factionRows(FactionSort sort, {String classId = '', String query = ''}) => sortedFactions(
    listedFactions(factions.data?.factions ?? const [], _readFactionId(), query: query),
    sort,
    classId: classId,
  );

  BoardFaction? get myFaction => factionById(factions.data?.factions ?? const [], _readFactionId());

  BoardFaction? get defaultRival => rivalOf(factions.data?.factions ?? const [], _readFactionId());

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
