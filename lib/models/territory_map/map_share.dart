import 'dart:ui';

import 'package:torn_chat_core/map_link.dart';
import 'package:torn_pda/models/territory_map/map_dates.dart';
import 'package:torn_pda/models/territory_map/map_views.dart';
import 'package:torn_pda/providers/settings_provider.dart';

export 'package:torn_chat_core/map_link.dart' show mapLinkScheme, mapLinkHost;

const layerLocks = 'locks';
const layerNames = 'names';
const layerCity = 'city';
const _allLayers = {layerLocks, layerNames, layerCity};

class SharedMapView {
  const SharedMapView({
    required this.camera,
    this.view = MapView.normal,
    this.span = ActivitySpan.week,
    this.territory,
    this.warId,
    this.layers = const {},
  });

  // Visible area in scene units
  final Rect camera;
  final MapView view;

  // Only matters in the activity view
  final ActivitySpan span;
  final String? territory;
  final int? warId;
  final Set<String> layers;
}

String buildMapLink(SharedMapView view) {
  final center = view.camera.center;
  final params = <String, String>{
    'x': '${center.dx.round()}',
    'y': '${center.dy.round()}',
    'w': '${view.camera.width.round()}',
    'h': '${view.camera.height.round()}',
    if (view.view != MapView.normal) 'v': view.view.name,
    if (view.view == MapView.activity) 'span': view.span.name,
    if (view.territory != null) 't': view.territory!,
    if (view.warId != null) 'war': '${view.warId}',
    if (view.layers.isNotEmpty) 'l': (view.layers.toList()..sort()).join(','),
  };
  return Uri(scheme: 'https', host: 'tornpda.com', path: '/map/', queryParameters: params).toString();
}

// Null for a bad link
SharedMapView? readMapLink(String link) {
  final place = readMapLinkPlace(link);
  if (place == null) return null;
  final query = place.query;
  final war = int.tryParse(query['war'] ?? '');
  return SharedMapView(
    camera: place.camera,
    view: MapView.values.asNameMap()[query['v']] ?? MapView.normal,
    span: ActivitySpan.values.asNameMap()[query['span']] ?? ActivitySpan.week,
    territory: place.territory,
    warId: war != null && war > 0 ? war : null,
    layers: {...(query['l'] ?? '').split(',').where(_allLayers.contains)},
  );
}

// Text sent along with the link
String mapShareMessage(SharedMapView view) =>
    'Torn PDA map${view.territory == null ? '' : ' (${view.territory})'}\n${buildMapLink(view)}';

// Torn time, whoever reads it
String mapPictureCaption({required DateTime now, DateTime? pastDay}) {
  const zone = TimeZoneSetting.tornTime;
  if (pastDay != null) return 'Map - as of ${mapDate(pastDay, zone)}';
  return 'Map - ${mapDate(now, zone, pattern: 'd MMM y HH:mm')} TCT';
}
