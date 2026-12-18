import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:squawk/squawk.dart';
import 'package:torn_pda/models/territory_map/squawk_access.dart';
import 'package:torn_pda/models/territory_map/squawk_quality.dart';
import 'package:torn_pda/models/territory_map/squawk_usage.dart';
import 'package:torn_pda/providers/territory_map_usage.dart';
import 'package:torn_pda/utils/squawk_badge_calls.dart';
import 'package:torn_pda/utils/squawk_remote_config.dart';
import 'package:torn_pda/utils/shared_prefs.dart';
import 'package:torn_pda/utils/user_helper.dart';

Future<SquawkGate?> _ownGate() async {
  try {
    final id = UserHelper.playerId;
    return id > 0 ? await fetchSquawkGate(id) : null;
  } catch (e) {
    debugPrint('squawk: gate list skipped: $e');
    return null;
  }
}

SessionDesk _sessionDesk() {
  final prefs = Prefs();
  return SessionDesk(
    call: callSquawkFunction,
    hasBasicBadge: () => hasSquawkBasicBadge(UserHelper.playerId),
    readOutbox: prefs.getSquawkOutbox,
    writeOutbox: prefs.setSquawkOutbox,
  );
}

class SquawkController extends ChangeNotifier {
  SquawkController({
    bool Function()? readOff,
    int Function()? readLevel,
    bool Function()? readBoardsOpen,
    Future<SquawkGate?> Function()? fetchListed,
    int Function()? readPlayerId,
    SessionDesk? desk,
    TerritoryMapUsage? usage,
  }) : _readOff = readOff ?? squawkRemoteOff,
       _readLevel = readLevel ?? squawkRemoteLevel,
       _readBoardsOpen = readBoardsOpen ?? squawkRemoteBoardsOpen,
       _fetchListed = fetchListed ?? _ownGate,
       _readPlayerId = readPlayerId ?? (() => UserHelper.playerId),
       usage = usage ?? TerritoryMapUsage(),
       desk = desk ?? _sessionDesk() {
    this.desk.addListener(notifyListeners);
  }

  final bool Function() _readOff;
  final int Function() _readLevel;
  final bool Function() _readBoardsOpen;
  final Future<SquawkGate?> Function() _fetchListed;
  final int Function() _readPlayerId;
  final _prefs = Prefs();

  final TerritoryMapUsage usage;
  SquawkStage? _sentStage;

  final SessionDesk desk;

  LobbyState _lobby = LobbyState.closed;
  LobbyState get lobby => _all ? LobbyState.open : _lobby;
  CrewBook book = const CrewBook();
  bool loaded = false;

  bool off = false;
  int level = 0;
  SquawkGate? _listed;
  bool _boardsOpen = false;
  bool _asking = false;
  int _mapsOpen = 0;
  bool _loading = false;
  bool _synced = false;

  bool get sessionFailed => desk.failed;
  List<String> get sessionMissing => desk.missing;
  bool get sessionSyncing => desk.syncing;
  bool get sessionWaiting => desk.waiting;
  String? sessionRefused([String? task]) => desk.refusedNote(task);

  SquawkQuality quality = SquawkQuality.auto;
  SquawkQuality? _judged;
  bool get flyLow => squawkFlyLow(quality, _judged);
  bool get judgesQuality => quality == SquawkQuality.auto && _judged == null;

  void setQuality(SquawkQuality value) {
    quality = value;
    unawaited(_write(() => _prefs.setSquawkQuality(value.name)));
    notifyListeners();
  }

  // Auto never climbs back by itself
  void qualityJudged(bool low) {
    final judged = _judged = low ? SquawkQuality.low : SquawkQuality.high;
    unawaited(_write(() => _prefs.setSquawkAutoQuality(judged.name)));
    notifyListeners();
  }

  bool get shown => !off && squawkOpen(level);

  bool get boardsShown => shown && boardsOpenFor(open: _boardsOpen, listed: _listed?.level);

  bool get _all => _listed?.all ?? false;

  void count(String feature) {
    if (shown) usage.count(feature);
  }

  bool get underWorks => !coursesOpen(level);

  bool get _online => coursesOpen(level) && _readPlayerId() > 0;

  Future<void> reportStartStage() async {
    if (!_readOff() && squawkOpen(_readLevel())) await usage.squawkStageAtStart();
  }

  void _reportStage() {
    if (off || !loaded) return;
    final stage = squawkStageOf(off: off, level: level, lobby: _lobby, book: book);
    if (stage == _sentStage) return;
    _sentStage = stage;
    unawaited(usage.squawkStage(stage));
  }

  Future<void> loadLevel() async {
    final before = level, boardsBefore = boardsShown, openBefore = book.open;
    _boardsOpen = _readBoardsOpen();
    level = openSquawkLevel(_readLevel(), _listed?.level);
    if (_listed == null && !_asking) {
      _asking = true;
      _listed = await _fetchListed();
      _asking = false;
      level = openSquawkLevel(_readLevel(), _listed?.level);
      book = book.withOpen(_all);
    }
    // Never during a build
    await Future<void>.value();
    if (level != before || boardsShown != boardsBefore || book.open != openBefore) notifyListeners();
    _reportStage();
    _syncOnce();
  }

  Future<void> mapOpened() async {
    _mapsOpen++;
    await load();
    retrySession();
  }

  void mapClosed() => _mapsOpen--;

  Future<void> refresh() async {
    if (_mapsOpen > 0) await load();
  }

  Future<void> load() async {
    final wasShown = shown;
    off = _readOff();
    if (shown != wasShown) {
      await Future<void>.value();
      notifyListeners();
    }
    if (off) return;
    unawaited(loadLevel());
    if (loaded || _loading) return;
    _loading = true;
    try {
      quality = squawkQualityFrom(await _prefs.getSquawkQuality()) ?? SquawkQuality.auto;
      _judged = squawkQualityFrom(await _prefs.getSquawkAutoQuality());
      _lobby = lobbyStateFrom(await _prefs.getSquawkLobby());
      book = CrewBook.fromJson(await _prefs.getSquawkBook()).withOpen(_all);
      await desk.load();
      loaded = true;
    } catch (e) {
      debugPrint('squawk: progress not read: $e');
    }
    _loading = false;
    notifyListeners();
    _reportStage();
    _syncOnce();
  }

  // A valid PPL flies its lessons offline
  Future<SessionTicket> sessionTicket(String task, {BoardSpot? board}) => desk.ticket(
    task,
    online: _online && !(book.basic == BadgeState.valid && basicTasks.contains(task)),
    turn: ticketTurn(task, book),
    board: board,
  );

  // Free runs need no course level
  Future<SessionTicket> freeTicket() => desk.ticket(freeTask, online: shown && _readPlayerId() > 0);

  Future<void> sessionTaken(SessionTicket ticket, SessionTake take) async {
    await desk.queue(ticket, take);
    await syncSession();
    if (desk.failed) usage.count(squawkSentFailFeature);
  }

  void _syncOnce() {
    if (_synced || !loaded || !_online) return;
    _synced = true;
    unawaited(syncSession());
  }

  void retrySession() {
    if (!off && desk.waiting) unawaited(syncSession());
  }

  Future<void> syncSession() async {
    if (!_online) return;
    final held = await desk.sync(book);
    final next = held.fold(book, (b, id) => b.withBadge(id));
    if (!identical(next, book)) saveBook(next);
  }

  void step(LobbyStep step) {
    final next = advanceLobby(_lobby, step);
    if (next == _lobby) return;
    _lobby = next;
    if (step == LobbyStep.tookKey) usage.count(squawkKeyTakenFeature);
    if (step == LobbyStep.opened) usage.count(squawkLobbyOpenedFeature);
    unawaited(_write(() => _prefs.setSquawkLobby(next.name)));
    saveBook(book.withNews(lobbyFact(step), DateTime.now().millisecondsSinceEpoch ~/ 1000));
  }

  void saveBook(CrewBook value) {
    book = value.withOpen(_all);
    unawaited(_write(() => _prefs.setSquawkBook(value.toJson())));
    notifyListeners();
    _reportStage();
  }

  Future<void> _write(Future Function() save) async {
    try {
      await save();
    } catch (e) {
      debugPrint('squawk: progress not saved: $e');
    }
  }

  @override
  void dispose() {
    desk.removeListener(notifyListeners);
    desk.dispose();
    super.dispose();
  }
}
