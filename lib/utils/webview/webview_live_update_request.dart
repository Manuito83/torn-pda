import 'dart:convert';

import 'package:crypto/crypto.dart';

/// Validated arguments of the `startLiveUpdate` JavaScript handler
class WebviewLiveUpdateRequest {
  static const int maxTitleLength = 40;
  static const int maxBodyLength = 80;
  static const int maxChipTextLength = 7;
  static const int maxUrlLength = 2048;
  static const Duration maxLeadTime = Duration(hours: 24);

  final String title;
  final String? body;
  final int targetTimestampMillis;

  /// Null leaves the default (local clock time of the target) to the native side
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

  /// Throws a [FormatException] whose message is meant for the script author
  factory WebviewLiveUpdateRequest.parse(Object? params, {required int nowMillis}) {
    if (params is! Map) {
      throw const FormatException('No arguments provided for startLiveUpdate');
    }

    final missing = [if (params['title'] == null) 'title', if (params['targetTimestamp'] == null) 'targetTimestamp'];
    if (missing.isNotEmpty) {
      throw FormatException('Missing required parameter(s): ${missing.join(', ')}');
    }

    final title = params['title'];
    if (title is! String || title.trim().isEmpty || title.length > maxTitleLength) {
      throw const FormatException('Parameter "title" must be a string of 1 to $maxTitleLength characters');
    }

    final body = _optionalString(params, 'body', maxBodyLength);
    final chipText = _optionalString(params, 'chipText', maxChipTextLength);

    final target = params['targetTimestamp'];
    if (target is! int || target <= nowMillis || target > nowMillis + maxLeadTime.inMilliseconds) {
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

  /// Identifies the content, so that native can skip re-posting an identical card
  String get stateIdentifier {
    final content = jsonEncode([title, body, targetTimestampMillis, chipText, urlCallback]);
    return sha1.convert(utf8.encode(content)).toString();
  }

  /// Arguments of the `startScriptActivity` method channel call
  Map<String, dynamic> toNativeArguments() {
    return {
      'stateIdentifier': stateIdentifier,
      'titleText': title,
      if (body != null) 'bodyText': body,
      // Unix seconds, as for racing. Rounded up so the card never goes before the target
      'targetTimeTimestamp': (targetTimestampMillis + 999) ~/ 1000,
      if (chipText != null) 'chipText': chipText,
      if (urlCallback != null) 'urlCallback': urlCallback,
    };
  }

  static String? _optionalString(Map params, String name, int maxLength) {
    final value = params[name];
    if (value == null) return null;
    if (value is! String || value.length > maxLength) {
      throw FormatException('Parameter "$name" must be a string of at most $maxLength characters');
    }
    return value.trim().isEmpty ? null : value;
  }

  static final RegExp _unsafeUrlChars = RegExp(r'[\x00-\x20\x7f]');

  /// The link is opened through the app's `tornpda://` deep link handling, which gives a meaning of its own to
  /// dotless hosts (`travel`, `settings`, `map`) and to file links, so only plain web addresses are let through
  static String? _optionalUrl(Object? value) {
    if (value == null || (value is String && value.isEmpty)) return null;
    final uri = value is String && value.length <= maxUrlLength && !_unsafeUrlChars.hasMatch(value)
        ? Uri.tryParse(value)
        : null;
    if (uri == null ||
        !(uri.scheme == 'http' || uri.scheme == 'https') ||
        !uri.host.contains('.') ||
        uri.userInfo.isNotEmpty ||
        value.toString().contains('content://') ||
        value.toString().contains('file://')) {
      throw const FormatException(
        'Parameter "urlCallback" must be a valid http or https URL of at most $maxUrlLength characters',
      );
    }
    return uri.replace(scheme: 'https').toString();
  }
}
