// Path and received type, never the value
typedef BadFieldCallback = void Function(String field, String type);

int? asInt(dynamic value) {
  final number = value is String ? num.tryParse(value.trim()) : value;
  return number is num && number.isFinite ? number.round() : null;
}

double? asDouble(dynamic value) {
  final number = value is String ? num.tryParse(value.trim()) : value;
  return number is num && number.isFinite ? number.toDouble() : null;
}

String? asText(dynamic value) => value is String || value is num ? value.toString() : null;

bool? asBool(dynamic value) => switch (value) {
  bool() => value,
  1 || '1' || 'true' => true,
  0 || '0' || 'false' => false,
  _ => null,
};

String jsonTypeName(dynamic value) => switch (value) {
  null => 'null',
  bool() => 'bool',
  int() => 'int',
  double() => 'double',
  String() => 'String',
  List() => 'List',
  Map() => 'Map',
  _ => 'other',
};

/// Null for what can't be converted
class JsonReader {
  JsonReader(this._json, {this.onBadField, String path = ''}) : _path = path;

  final Map _json;
  final BadFieldCallback? onBadField;
  final String _path;

  dynamic operator [](String key) => _json[key];

  Iterable<String> get keys => _json.keys.map((key) => '$key');

  int? integer(String key, {int? missing, bool required = false}) => _read(key, asInt, missing, required);

  double? decimal(String key, {double? missing, bool required = false}) => _read(key, asDouble, missing, required);

  String? text(String key, {String? missing, bool required = false}) => _read(key, asText, missing, required);

  bool? flag(String key) => _read(key, asBool, null, false);

  T? block<T>(String key, T? Function(JsonReader json) build) {
    final value = _json[key];
    if (value is Map) return build(_inside(key, value));
    if (value != null) _report(key, value);
    return null;
  }

  /// Torn sends empty maps as []
  Map<String, T>? entries<T>(String key, T? Function(JsonReader json) build) {
    return _collect(key, (value) {
      if (value is Map) return build(_inside(key, value));
      _report(key, value);
      return null;
    });
  }

  List<T>? list<T>(String key, T? Function(JsonReader json) build) => entries(key, build)?.values.toList();

  /// Same as [list] for plain values
  List<T>? values<T>(String key, T? Function(dynamic value) convert) {
    return _collect(key, (value) {
      final result = convert(value);
      if (result == null) _report(key, value);
      return result;
    })?.values.toList();
  }

  Map<String, T>? _collect<T>(String key, T? Function(dynamic value) convert) {
    final value = _json[key];
    final source = value is List ? value.asMap() : value;
    if (source is Map) {
      final result = {for (final entry in source.entries) '${entry.key}': ?convert(entry.value)};
      // All entries broken, not empty
      return result.isEmpty && source.isNotEmpty ? null : result;
    }
    if (value != null) _report(key, value);
    return null;
  }

  T? _read<T>(String key, T? Function(dynamic value) convert, T? missing, bool required) {
    final value = _json[key];
    if (value == null) {
      if (required) _report(key, value);
      return missing;
    }
    final result = convert(value);
    // Other numeric conversions are normal in Torn
    if (result == null || (value is String && result is! String)) _report(key, value);
    return result;
  }

  JsonReader _inside(String key, Map value) => JsonReader(value, onBadField: onBadField, path: '$_path$key.');

  void _report(String key, dynamic value) => onBadField?.call('$_path$key', jsonTypeName(value));
}
