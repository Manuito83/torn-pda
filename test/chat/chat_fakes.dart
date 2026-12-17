import 'dart:convert';

// ignore: depend_on_referenced_packages
import 'package:chopper/chopper.dart' as chopper;
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:torn_chat_ui/testing/chat_fakes.dart' as shared;
import 'package:torn_pda/models/api_v2/torn_v2.swagger.dart';
import 'package:torn_pda/providers/api/api_caller.dart';
import 'package:torn_pda/providers/api/api_utils.dart';
import 'package:torn_pda/providers/chat/chat_prefs_store.dart';
import 'package:torn_pda/utils/app_icon_menu.dart';
import 'package:torn_pda/widgets/chat/native_chat.dart';

export 'package:torn_chat_ui/testing/chat_fakes.dart' hide resetTestChat;

NativeChat resetTestChat([NativeChat? chat]) =>
    shared.resetTestChat(chat ?? NativeChat(prefsStore: MemoryChatPrefsStore())) as NativeChat;

void useTempPathProvider() {
  final temp = shared.FakeTempPathDir();
  setUpAll(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    temp.create();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      shared.FakeTempPathDir.channel,
      temp.answer,
    );
  });
  setUp(() => Get.put(AppIconMenuController(setItems: (_) async {})));
  tearDownAll(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      shared.FakeTempPathDir.channel,
      null,
    );
    temp.delete();
    Get.delete<AppIconMenuController>();
  });
}

class FakeApiCaller extends ApiCallerController {
  FakeApiCaller(this.answer);

  final Object? Function(Uri url) answer;
  final List<Uri> urls = [];

  @override
  // ignore: must_call_super
  Future<void> onInit() async {}

  @override
  Future<dynamic> enqueueApiCall<T>({
    ApiSelection_v1? apiSelection,
    String? prefix = '',
    int limit = 100,
    int? from,
    // ignore: non_constant_identifier_names
    ApiSelection_v2? apiSelection_v2,
    Future<chopper.Response<T>> Function(TornV2 client, String apiKey)? apiCall,
    String? forcedApiKey = '',
  }) async {
    if (apiCall == null) {
      final url = Uri.parse('https://api.torn.com/${apiSelection?.name}');
      urls.add(url);
      return answer(url);
    }
    final client = TornV2.create(
      baseUrl: Uri.parse('https://api.torn.com/v2'),
      httpClient: MockClient((request) async {
        urls.add(request.url);
        return http.Response(jsonEncode(answer(request.url) ?? {}), 200);
      }),
    );
    return (await apiCall(client, 'key')).body;
  }
}
