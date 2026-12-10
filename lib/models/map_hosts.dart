const defaultMapHosts = ['map.tornpda.com', 'map.manuito.com'];
const mapHostRetryFirst = Duration(minutes: 10);

final _hostName = RegExp(r'^([a-z0-9]([a-z0-9-]*[a-z0-9])?\.)+[a-z]([a-z0-9-]*[a-z0-9])?$');

typedef MapHostFallback = ({String host, DateTime since});

// Comma separated, bare host names only
List<String> parseMapHosts(String raw) {
  final hosts = {
    for (final part in raw.split(','))
      if (_hostName.hasMatch(part.trim().toLowerCase())) part.trim().toLowerCase(),
  }.toList();
  return hosts.isEmpty ? defaultMapHosts : hosts;
}

List<String> mapHostOrder(List<String> hosts, MapHostFallback? fallback, DateTime now) {
  if (fallback == null || !hosts.contains(fallback.host) || now.difference(fallback.since) >= mapHostRetryFirst) {
    return hosts;
  }
  return [fallback.host, ...hosts.where((host) => host != fallback.host)];
}
