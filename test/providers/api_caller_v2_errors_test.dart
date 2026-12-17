// ignore_for_file: depend_on_referenced_packages, non_constant_identifier_names

import 'dart:convert';

import 'package:chopper/chopper.dart' as chopper;
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:torn_pda/providers/api/api_caller.dart';
import 'package:torn_pda/providers/api/api_utils.dart';

Future<dynamic> _call(ApiCallerController caller) {
  return caller.enqueueApiCall<dynamic>(
    apiSelection_v2: ApiSelection_v2.otherUserProfile,
    forcedApiKey: 'testKey',
    apiCall: (client, apiKey) => client.client.send<dynamic, dynamic>(
      chopper.Request('GET', Uri.parse('/user/1'), client.client.baseUrl, parameters: {'selections': 'profile'}),
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('v2 calls send the key and ask for real status codes', () async {
    late http.BaseRequest sent;
    final caller = ApiCallerController(
      httpClient: MockClient((request) async {
        sent = request;
        return http.Response('{"ok":1}', 200);
      }),
    );

    await _call(caller);

    expect(sent.headers['Authorization'], 'ApiKey testKey');
    expect(sent.headers['X-Http-Status-Codes'], 'true');
  });

  group('Torn error body is kept with every HTTP status', () {
    final cases = <(int status, int code, String text)>[
      (401, 2, 'Incorrect key'),
      (403, 16, 'Access level of this key is not high enough'),
      (404, 6, 'Incorrect ID'),
      (429, 5, 'Too many requests'),
      (503, 9, 'API disabled'),
      (200, 6, 'Incorrect ID'),
    ];

    for (final (status, code, text) in cases) {
      test('HTTP $status with Torn code $code', () async {
        final caller = ApiCallerController(
          httpClient: MockClient(
            (_) async => http.Response(
              jsonEncode({
                'error': {'code': code, 'error': text},
              }),
              status,
            ),
          ),
        );

        final result = await _call(caller);

        expect(result, isA<ApiError>());
        expect((result as ApiError).errorId, code);
      });
    }
  });

  test('error status without a Torn body is an error, not a null result', () async {
    final caller = ApiCallerController(httpClient: MockClient((_) async => http.Response('{"message":"bad"}', 500)));

    final result = await _call(caller);

    expect(result, isA<ApiError>());
    expect((result as ApiError).pdaErrorDetails, contains('HTTP 500'));
  });

  test('error status with an HTML body is an error', () async {
    final caller = ApiCallerController(
      httpClient: MockClient((_) async => http.Response('<html>Bad gateway</html>', 502)),
    );

    final result = await _call(caller);

    expect(result, isA<ApiError>());
    expect((result as ApiError).pdaErrorDetails, startsWith('API CALL ERROR'));
  });

  test('successful reply returns the decoded body', () async {
    final caller = ApiCallerController(httpClient: MockClient((_) async => http.Response('{"profile":{"id":1}}', 200)));

    final result = await _call(caller);

    expect(result, {
      'profile': {'id': 1},
    });
  });
}
