import 'package:material_ui/material_ui.dart';
import 'package:squawk/squawk.dart';
import 'package:torn_pda/models/territory_map/squawk_usage.dart';
import 'package:torn_pda/providers/squawk_host_controller.dart';
import 'package:torn_pda/widgets/territory_map/closes_with_squawk.dart';

// The daily has no id
typedef CoursePick = ({CourseRun kind, String id});

Future<CoursePick?> showCourse(BuildContext context, SquawkHostController host) => showDialog<CoursePick>(
  context: context,
  builder: (dialog) => ClosesWithSquawk(
    host: host,
    child: Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      child: ListenableBuilder(
        listenable: host.progress,
        builder: (_, _) => CourseList(
          book: host.progress.book,
          level: host.progress.level,
          again: host.progress.sessionMissing,
          note: host.progress.sessionSyncing ? 'Syncing' : (host.progress.sessionFailed ? 'Not saved' : null),
          onPick: (id) => Navigator.of(dialog).pop((kind: CourseRun.lesson, id: id)),
          onRace: (id) => Navigator.of(dialog).pop((kind: CourseRun.race, id: id)),
          onContract: (id) => Navigator.of(dialog).pop((kind: CourseRun.contract, id: id)),
          onJob: (id) => Navigator.of(dialog).pop((kind: CourseRun.job, id: id)),
          onDaily: () => Navigator.of(dialog).pop((kind: CourseRun.daily, id: '')),
          onClose: () => Navigator.of(dialog).pop(),
        ),
      ),
    ),
  ),
);
