import 'package:material_ui/material_ui.dart';
import 'package:torn_pda/providers/territory_map_3d_controller.dart';
import 'package:torn_pda/widgets/territory_map/map_load_note.dart';

class BuildingsNote extends StatelessWidget {
  const BuildingsNote(this.scene, {super.key});

  final TerritoryMap3dController scene;

  @override
  Widget build(BuildContext context) {
    final failed = scene.buildingsFailed;
    return MapLoadChip(
      loading: scene.buildingsLoading && !failed,
      label: 'Loading buildings',
      error: failed ? 'Could not load the buildings' : null,
      onRetry: scene.retryBuildings,
    );
  }
}
