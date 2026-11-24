import 'package:material_ui/material_ui.dart';
import 'package:torn_flight/torn_flight.dart';
import 'package:torn_pda/models/territory_map/flight_usage.dart';
import 'package:torn_pda/providers/flight_host_controller.dart';
import 'package:torn_pda/utils/user_helper.dart';
import 'package:torn_pda/widgets/territory_map/closes_with_flight.dart';

Future<void> _card(BuildContext context, FlightHostController host, Widget Function(BuildContext dialog) card) =>
    showDialog<void>(
      context: context,
      builder: (dialog) => ClosesWithFlight(
        host: host,
        child: Dialog(
          backgroundColor: Colors.transparent,
          elevation: 0,
          child: ListenableBuilder(listenable: host.progress, builder: (_, _) => card(dialog)),
        ),
      ),
    );

// Nothing unless today's spin is owed
Future<void> spinWheel(BuildContext context, FlightHostController host) async {
  final now = DateTime.now(), progress = host.progress;
  final spun = spinFor(progress.book, day: utcDay(now), pilot: UserHelper.playerId, at: now.millisecondsSinceEpoch);
  if (spun == null) return;
  progress.usage.count(flightWheelFeature(spun.$2.slice));
  progress.saveBook(spun.$1);
  await _card(context, host, (dialog) => LeslieWheelView(spin: spun.$2, onClose: () => Navigator.of(dialog).pop()));
}

Future<void> showLocker(BuildContext context, FlightHostController host) {
  final progress = host.progress;
  void keep(Locker locker) => progress.saveBook(progress.book.withLocker(locker));
  return _card(
    context,
    host,
    (dialog) => LockerList(
      book: progress.book,
      onLocker: keep,
      onSpin: () => spinWheel(dialog, host),
      onPrize: () => _card(
        dialog,
        host,
        (prize) => CosmeticChooser(book: progress.book, onChoose: keep, onClose: () => Navigator.of(prize).pop()),
      ),
      onClose: () => Navigator.of(dialog).pop(),
    ),
  );
}
