import 'package:material_ui/material_ui.dart';
import 'package:squawk/squawk.dart';
import 'package:torn_pda/models/territory_map/squawk_usage.dart';
import 'package:torn_pda/providers/squawk_host_controller.dart';
import 'package:torn_pda/utils/user_helper.dart';
import 'package:torn_pda/widgets/territory_map/closes_with_squawk.dart';

Future<void> _card(BuildContext context, SquawkHostController host, Widget Function(BuildContext dialog) card) =>
    showDialog<void>(
      context: context,
      builder: (dialog) => ClosesWithSquawk(
        host: host,
        child: Dialog(
          backgroundColor: Colors.transparent,
          elevation: 0,
          child: ListenableBuilder(
            listenable: Listenable.merge([host.progress, host.loader]),
            builder: (_, _) => card(dialog),
          ),
        ),
      ),
    );

// Nothing unless today's spin is owed
Future<void> spinWheel(BuildContext context, SquawkHostController host) async {
  final now = DateTime.now(), progress = host.progress;
  final spun = spinFor(progress.book, day: utcDay(now), player: UserHelper.playerId, at: now.millisecondsSinceEpoch);
  if (spun == null) return;
  progress.usage.count(squawkWheelFeature(spun.$2.slice));
  progress.saveBook(spun.$1);
  await _card(context, host, (dialog) => WheelView(spin: spun.$2, onClose: () => Navigator.of(dialog).pop()));
}

Future<void> showLocker(BuildContext context, SquawkHostController host) {
  final progress = host.progress;
  void keep(Locker locker) => progress.saveBook(progress.book.withLocker(locker));
  return _card(
    context,
    host,
    (dialog) => LockerList(
      book: progress.book,
      stage: host.loader.scene,
      world: host.loader.world,
      onLocker: keep,
      onSpin: () => spinWheel(dialog, host),
      onPrize: () => _card(
        dialog,
        host,
        (prize) => CosmeticChooser(
          book: progress.book,
          onChoose: keep,
          onClose: () => Navigator.of(prize).pop(),
          stage: host.loader.scene,
          world: host.loader.world,
        ),
      ),
      onClose: () => Navigator.of(dialog).pop(),
    ),
  );
}
