import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:material_ui/material_ui.dart';
import 'package:torn_pda/providers/api/api_caller.dart';
import 'package:torn_pda/providers/api/api_utils.dart';
import 'package:torn_pda/providers/player_search_controller.dart';
import 'package:torn_pda/widgets/player_search/player_id_or_name_field.dart';

class SearchApiCaller extends ApiCallerController {
  final calls = <ApiSelection_v2>[];
  dynamic answer;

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
    dynamic apiCall,
    String? forcedApiKey = '',
  }) async {
    calls.add(apiSelection_v2!);
    return answer;
  }
}

void main() {
  late SearchApiCaller api;
  late TextEditingController controller;
  final formKey = GlobalKey<FormState>();

  setUp(() {
    api = SearchApiCaller();
    Get.put<ApiCallerController>(api);
    Get.put(PlayerSearchController());
    controller = TextEditingController();
  });

  tearDown(Get.reset);

  Future<void> pumpDialog(WidgetTester tester, {String? Function(String id)? idValidator}) => tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: AlertDialog(
          content: Form(
            key: formKey,
            child: PlayerIdOrNameField(controller: controller, idValidator: idValidator),
          ),
        ),
      ),
    ),
  );

  testWidgets('picking a result fills the id', (tester) async {
    api.answer = {
      '_metadata': {
        'links': {'prev': null, 'next': 'https://api.torn.com/v2/user/search?&name=owl&offset=25&sort=asc'},
        'total': 340,
      },
      'search': [
        {'id': 1000001, 'name': 'Owl', 'level': 12, 'online': 'Offline', 'faction_id': 0, 'icons': []},
        {
          'id': 1000002,
          'name': 'Owlet',
          'level': 40,
          'online': 'Online',
          'faction_id': 501,
          'icons': [
            {'id': 9, 'title': 'Faction', 'description': 'Leader of Night Owls'},
          ],
        },
      ],
    };
    await pumpDialog(tester);

    await tester.enterText(find.byType(TextFormField), 'owl');
    await tester.pump();
    expect(formKey.currentState!.validate(), isFalse);

    await tester.tap(find.byIcon(Icons.search));
    await tester.pumpAndSettle();
    expect(api.calls, [ApiSelection_v2.userSearch]);

    await tester.tap(find.text('Owlet [1000002]'));
    await tester.pumpAndSettle();
    expect(controller.text, '1000002');
    expect(formKey.currentState!.validate(), isTrue);
  });

  testWidgets('an id passes as before without searching', (tester) async {
    await pumpDialog(tester);
    await tester.enterText(find.byType(TextFormField), ' 1000001 ');
    await tester.pump();
    expect(formKey.currentState!.validate(), isTrue);
    expect(controller.text, '1000001');

    for (final notAnId in ['1.5', '1e5', '-3']) {
      await tester.enterText(find.byType(TextFormField), notAnId);
      await tester.pump();
      expect(formKey.currentState!.validate(), isFalse, reason: notAnId);
    }
    expect(api.calls, isEmpty);
  });

  testWidgets("the dialog's own checks still apply to ids", (tester) async {
    await pumpDialog(tester, idValidator: (id) => id == '1000001' ? 'Already in the list!' : null);
    await tester.enterText(find.byType(TextFormField), '1000001');
    await tester.pump();
    expect(formKey.currentState!.validate(), isFalse);
  });

  testWidgets('after Torn answers error 5 the next search stays local', (tester) async {
    api.answer = ApiError(errorId: 5);
    await pumpDialog(tester);

    await tester.enterText(find.byType(TextFormField), 'owl');
    await tester.pump();
    await tester.tap(find.byIcon(Icons.search));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.search));
    await tester.pumpAndSettle();

    expect(api.calls, hasLength(1));
    expect(find.textContaining('Search limit reached'), findsOneWidget);
  });
}
