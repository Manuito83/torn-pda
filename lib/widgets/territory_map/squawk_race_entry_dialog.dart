import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:squawk/squawk.dart';
import 'package:torn_pda/models/territory_map/squawk_board_labels.dart';
import 'package:torn_pda/models/territory_map/squawk_boards.dart';
import 'package:torn_pda/models/territory_map/squawk_replay.dart';
import 'package:torn_pda/models/territory_map/squawk_usage.dart';
import 'package:torn_pda/providers/squawk_boards_controller.dart';
import 'package:torn_pda/providers/squawk_host_controller.dart';
import 'package:torn_pda/providers/squawk_scene_loader.dart';
import 'package:torn_pda/utils/squawk_badge_calls.dart';

typedef RaceReplayCall = void Function(String race, Uint8List replay, String racer);

enum _Step { details, reasons, sending, fetching, done }

class RaceEntryDialog extends StatefulWidget {
  const RaceEntryDialog({
    super.key,
    required this.host,
    required this.boards,
    required this.race,
    required this.era,
    required this.entry,
    required this.mine,
    this.onRace,
  });

  final SquawkHostController host;
  final SquawkBoardsController boards;
  final String race;
  final int era;
  final RaceEntry entry;
  final bool mine;

  final RaceReplayCall? onRace;

  @override
  State<RaceEntryDialog> createState() => _RaceEntryDialogState();
}

class _RaceEntryDialogState extends State<RaceEntryDialog> {
  _Step _step = _Step.details;
  String _result = '';
  String _reason = '';
  bool _canRetry = false;
  bool _replayFailed = false;

  Future<void> _report(String reason) async {
    if (_step == _Step.sending) return;
    setState(() {
      _step = _Step.sending;
      _reason = reason;
    });
    String result;
    var retry = false;
    try {
      await reportEntry(race: widget.race, format: widget.era, playerId: widget.entry.id, reason: reason);
      widget.host.progress.count(squawkReportFeature);
      result = 'Reported';
    } on SessionCallFailed catch (e) {
      result = reportErrorText(e.code, e.reason);
      retry = reportCanRetry(e.code, e.reason);
    } catch (_) {
      result = reportErrorText('', null);
      retry = true;
    }
    if (mounted) {
      setState(() {
        _result = result;
        _canRetry = retry;
        _step = _Step.done;
      });
    }
  }

  Future<void> _race() async {
    if (_step == _Step.fetching) return;
    setState(() => _step = _Step.fetching);
    final replay = await widget.boards.loadReplay(widget.race, widget.era, widget.entry.id);
    if (!mounted) return;
    final bytes = replay.bytes;
    if (bytes == null) {
      widget.host.progress.count(squawkReplayFailFeature);
      setState(() {
        _replayFailed = true;
        _result = replayProblemText(replay.problem ?? ReplayProblem.failed);
        _canRetry = replay.problem == ReplayProblem.failed;
        _step = _Step.done;
      });
      return;
    }
    widget.host.progress.count(squawkReplayRaceFeature);
    Navigator.of(context).pop();
    widget.onRace?.call(widget.race, bytes, widget.entry.name);
  }

  @override
  Widget build(BuildContext context) {
    final entry = widget.entry;
    final close = TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Close'));
    return ListenableBuilder(
      listenable: widget.host,
      builder: (_, _) => AlertDialog(
        title: Text(entry.tag.isEmpty ? entry.name : '${entry.name} ${entry.tag}'),
        content: switch (_step) {
          _Step.details => Text('#${entry.place} - ${lapTimeText(entry.net)}'),
          _Step.reasons => const Text('Report'),
          _Step.sending ||
          _Step.fetching => const SizedBox.square(dimension: 24, child: CircularProgressIndicator(strokeWidth: 2)),
          _Step.done => Text(_result),
        },
        actions: switch (_step) {
          _Step.details => [
            if (widget.onRace != null)
              TextButton(
                onPressed: widget.host.sceneReady ? _race : null,
                child: Text(widget.host.loader.prep == SquawkPrep.failed ? 'Could not load' : 'Race this ghost'),
              ),
            if (!widget.mine)
              TextButton(onPressed: () => setState(() => _step = _Step.reasons), child: const Text('Report')),
            close,
          ],
          _Step.reasons => [
            TextButton(onPressed: () => _report('impossible'), child: const Text('Impossible flight')),
            TextButton(onPressed: () => _report('other'), child: const Text('Other')),
            close,
          ],
          _Step.done => [
            if (_canRetry)
              TextButton(onPressed: () => _replayFailed ? _race() : _report(_reason), child: const Text('Retry')),
            close,
          ],
          _ => [close],
        },
      ),
    );
  }
}
