import 'dart:convert';

import 'package:crypto/crypto.dart';

const liveUpdateMaxTitleLength = 40;
const liveUpdateMaxBodyLength = 80;
const liveUpdateMaxChipTextLength = 7;
const liveUpdateMaxUrlLength = 2048;
const liveUpdateMaxLeadTime = Duration(hours: 24);

final _unsafeUrlChars = RegExp(r'[\x00-\x20\x7f]');

class WebviewLiveUpdateRequest {
  final String title;
  final String? body;
  final int targetTimestampMillis;

  /// Null shows the target time
  final String? chipText;

  /// Always https
  final String? urlCallback;

  const WebviewLiveUpdateRequest._({
    required this.title,
    required this.body,
    required this.targetTimestampMillis,
    required this.chipText,
    required this.urlCallback,
  });

  String get stateIdentifier {
    final content = jsonEncode([title, body, targetTimestampMillis, chipText, urlCallback]);
    return sha1.convert(utf8.encode(content)).toString();
  }

  Map<String, dynamic> toNativeArguments() {
    return {
      'stateIdentifier': stateIdentifier,
      'titleText': title,
      if (body != null) 'bodyText': body,
      // Unix seconds, rounded up
      'targetTimeTimestamp': (targetTimestampMillis + 999) ~/ 1000,
      if (chipText != null) 'chipText': chipText,
      if (urlCallback != null) 'urlCallback': urlCallback,
    };
  }
}

/// Throws a [FormatException] for the script author
WebviewLiveUpdateRequest parseWebviewLiveUpdateRequest(Object? params, {required int nowMillis}) {
  if (params is! Map) {
    throw const FormatException('No arguments provided for startLiveUpdate');
  }

  final missing = [if (params['title'] == null) 'title', if (params['targetTimestamp'] == null) 'targetTimestamp'];
  if (missing.isNotEmpty) {
    throw FormatException('Missing required parameter(s): ${missing.join(', ')}');
  }

  final title = params['title'];
  if (title is! String || title.trim().isEmpty || title.length > liveUpdateMaxTitleLength) {
    throw const FormatException('Parameter "title" must be a string of 1 to $liveUpdateMaxTitleLength characters');
  }

  final body = _optionalString(params, 'body', liveUpdateMaxBodyLength);
  final chipText = _optionalString(params, 'chipText', liveUpdateMaxChipTextLength);

  final target = params['targetTimestamp'];
  if (target is! int || target <= nowMillis || target > nowMillis + liveUpdateMaxLeadTime.inMilliseconds) {
    throw const FormatException(
      'Parameter "targetTimestamp" must be a future Unix timestamp in milliseconds, at most 24 hours ahead',
    );
  }

  return WebviewLiveUpdateRequest._(
    title: title,
    body: body,
    targetTimestampMillis: target,
    chipText: chipText,
    urlCallback: _optionalUrl(params['urlCallback']),
  );
}

String? _optionalString(Map params, String name, int maxLength) {
  final value = params[name];
  if (value == null) return null;
  if (value is! String || value.length > maxLength) {
    throw FormatException('Parameter "$name" must be a string of at most $maxLength characters');
  }
  return value.trim().isEmpty ? null : value;
}

// Dotless hosts and files are routes
String? _optionalUrl(Object? value) {
  if (value == null || (value is String && value.isEmpty)) return null;
  final uri = value is String && value.length <= liveUpdateMaxUrlLength && !_unsafeUrlChars.hasMatch(value)
      ? Uri.tryParse(value)
      : null;
  if (uri == null ||
      !(uri.scheme == 'http' || uri.scheme == 'https') ||
      !uri.host.contains('.') ||
      uri.userInfo.isNotEmpty ||
      value.toString().contains('content://') ||
      value.toString().contains('file://')) {
    throw const FormatException(
      'Parameter "urlCallback" must be a valid http or https URL of at most $liveUpdateMaxUrlLength characters',
    );
  }
  return uri.replace(scheme: 'https').toString();
}
