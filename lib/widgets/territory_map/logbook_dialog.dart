import 'package:material_ui/material_ui.dart';
import 'package:torn_flight/torn_flight.dart';
import 'package:torn_pda/models/territory_map/flight_board_labels.dart';
import 'package:torn_pda/models/territory_map/flight_boards.dart';
import 'package:torn_pda/providers/flight_host_controller.dart';
import 'package:torn_pda/widgets/territory_map/closes_with_flight.dart';

Future<void> showLogbook(BuildContext context, FlightHostController host, {BoardPilot? me}) {
  final book = host.progress.book;
  return showDialog<void>(
    context: context,
    builder: (dialog) => ClosesWithFlight(
      host: host,
      child: AlertDialog(
        title: const Text('Logbook'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _Row('Flights', '${book.flights}'),
              _Row('Landings', '${book.landings}'),
              _Row('Best landing', book.landings == 0 ? '-' : '${book.bestScore}'),
              _Row('Air time', airTimeText(book.airSeconds)),
              for (final lesson in lessons.where((l) => book.done(l.id)))
                _Row(lesson.title, book.takes[lesson.id]?.score.toString() ?? 'Done'),
              if (book.basicDone > 0) _Row('PPL', book.basicText),
              for (final line in licenceOrderLines(me))
                Padding(padding: const EdgeInsets.symmetric(vertical: 3), child: Text(line)),
              if (me != null && me.secrets > 0) _Row('Secrets found', '${me.secrets}'),
              const Padding(
                padding: EdgeInsets.only(top: 14, bottom: 6),
                child: Text('Torn City Times', style: TextStyle(fontWeight: FontWeight.w800)),
              ),
              NewsClippings(book: book),
            ],
          ),
        ),
        actions: [TextButton(onPressed: () => Navigator.of(dialog).pop(), child: const Text('Close'))],
      ),
    ),
  );
}

class _Row extends StatelessWidget {
  const _Row(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 3),
    child: Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label),
        Text(value, style: const TextStyle(fontWeight: FontWeight.w600)),
      ],
    ),
  );
}
