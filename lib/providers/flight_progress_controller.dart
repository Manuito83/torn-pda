import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:torn_flight/torn_flight.dart';
import 'package:torn_pda/models/territory_map/flight_access.dart';
import 'package:torn_pda/models/territory_map/flight_usage.dart';
import 'package:torn_pda/providers/territory_map_usage.dart';
import 'package:torn_pda/utils/flight_badge_calls.dart';
import 'package:torn_pda/utils/flight_remote_config.dart';
import 'package:torn_pda/utils/shared_prefs.dart';
import 'package:torn_pda/utils/user_helper.dart';

Future<int?> _ownListedLevel() async {
  try {
    final id = UserHelper.playerId;
    return id > 0 ? await fetchListedFlightLevel(id) : null;
  } catch (e) {
    debugPrint('flight: gate list skipped: $e');
    return null;
  }
}

SessionDesk _sessionDesk() {
  final prefs = Prefs();
  return SessionDesk(
    call: callFlightFunction,
    hasBasicBadge: () => hasFlightBasicBadge(UserHelper.playerId),
    readOutbox: prefs.getFlightOutbox,
    writeOutbox: prefs.setFlightOutbox,
  );
}

class FlightProgressController extends ChangeNotifier {
  FlightProgressController({
    bool Function()? readOff,
    int Function()? readLevel,
    bool Function()? readBoardsOpen,
    Future<int?> Function()? fetchListed,
    int Function()? readPlayerId,
    SessionDesk? desk,
    TerritoryMapUsage? usage,
  }) : _readOff = readOff ?? flightRemoteOff,
       _readLevel = readLevel ?? flightRemoteLevel,
       _readBoardsOpen = readBoardsOpen ?? flightRemoteBoardsOpen,
       _fetchListed = fetchListed ?? _ownListedLevel,
       _readPlayerId = readPlayerId ?? (() => UserHelper.playerId),
       usage = usage ?? TerritoryMapUsage(),
       desk = desk ?? _sessionDesk() {
    this.desk.addListener(notifyListeners);
  }

  final bool Function() _readOff;
  final int Function() _readLevel;
  final bool Function() _readBoardsOpen;
  final Future<int?> Function() _fetchListed;
  final int Function() _readPlayerId;
  final _prefs = Prefs();

  final TerritoryMapUsage usage;
  FlightStage? _sentStage;

  final SessionDesk desk;

  HangarState hangar = HangarState.closed;
  PilotBook book = const PilotBook();
  bool loaded = false;

  bool off = false;
  int level = 0;
  int? _listed;
  bool _boardsOpen = false;
  bool _asking = false;
  int _mapsOpen = 0;
  bool _loading = false;
  bool _synced = false;

  bool get sessionFailed => desk.failed;
  List<String> get sessionMissing => desk.missing;
  bool get sessionSyncing => desk.syncing;

  bool get shown => !off && flightOpen(level);

  bool get boardsShown => shown && boardsOpenFor(open: _boardsOpen, listed: _listed);

  void count(String feature) {
    if (shown) usage.count(feature);
  }

  bool get underWorks => !schoolOpen(level);

  bool get _online => schoolOpen(level) && _readPlayerId() > 0;

  Future<void> reportStartStage() async {
    if (!_readOff() && flightOpen(_readLevel())) await usage.flightStageAtStart();
  }

  void _reportStage() {
    if (off || !loaded) return;
    final stage = flightStageOf(off: off, level: level, hangar: hangar, book: book);
    if (stage == _sentStage) return;
    _sentStage = stage;
    unawaited(usage.flightStage(stage));
  }

  Future<void> loadLevel() async {
    final before = level, boardsBefore = boardsShown;
    _boardsOpen = _readBoardsOpen();
    level = openFlightLevel(_readLevel(), _listed);
    if (_listed == null && !_asking) {
      _asking = true;
      _listed = await _fetchListed();
      _asking = false;
      level = openFlightLevel(_readLevel(), _listed);
    }
    // Never during a build
    await Future<void>.value();
    if (level != before || boardsShown != boardsBefore) notifyListeners();
    _reportStage();
    _syncOnce();
  }

  Future<void> mapOpened() {
    _mapsOpen++;
    return load();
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
      hangar = hangarStateFrom(await _prefs.getFlightHangar());
      book = PilotBook.fromJson(await _prefs.getFlightBook());
      await desk.load();
      loaded = true;
    } catch (e) {
      debugPrint('flight: progress not read: $e');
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

  // Free flight needs no school level
  Future<SessionTicket> freeTicket() => desk.ticket(freeTask, online: shown && _readPlayerId() > 0);

  Future<void> sessionTaken(SessionTicket ticket, SessionTake take) async {
    await desk.queue(ticket, take);
    await syncSession();
    if (desk.failed) usage.count(flightSentFailFeature);
  }

  void _syncOnce() {
    if (_synced || !loaded || !_online) return;
    _synced = true;
    unawaited(syncSession());
  }

  Future<void> syncSession() async {
    if (!_online) return;
    final held = await desk.sync(book);
    final next = held.fold(book, (b, id) => b.withBadge(id));
    if (!identical(next, book)) saveBook(next);
  }

  void step(HangarStep step) {
    final next = advanceHangar(hangar, step);
    if (next == hangar) return;
    hangar = next;
    if (step == HangarStep.tookKey) usage.count(flightKeyTakenFeature);
    if (step == HangarStep.opened) usage.count(flightHangarOpenedFeature);
    unawaited(_write(() => _prefs.setFlightHangar(next.name)));
    saveBook(book.withNews(hangarFact(step), DateTime.now().millisecondsSinceEpoch ~/ 1000));
  }

  void saveBook(PilotBook value) {
    book = value;
    unawaited(_write(() => _prefs.setFlightBook(value.toJson())));
    notifyListeners();
    _reportStage();
  }

  Future<void> _write(Future Function() save) async {
    try {
      await save();
    } catch (e) {
      debugPrint('flight: progress not saved: $e');
    }
  }

  @override
  void dispose() {
    desk.removeListener(notifyListeners);
    desk.dispose();
    super.dispose();
  }
}
