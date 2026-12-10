import 'package:torn_pda/models/map_hosts.dart';

class MapHostsController {
  MapHostsController({DateTime Function() now = DateTime.now}) : _now = now;

  final DateTime Function() _now;
  var _hosts = defaultMapHosts;
  MapHostFallback? _fallback;

  List<String> get order => mapHostOrder(_hosts, _fallback, _now());

  void setList(String raw) => _hosts = parseMapHosts(raw);

  void answered(String host) {
    if (host == _hosts.first) {
      _fallback = null;
    } else if (order.first != host) {
      // Not renewed, so first gets retried
      _fallback = (host: host, since: _now());
    }
  }
}
