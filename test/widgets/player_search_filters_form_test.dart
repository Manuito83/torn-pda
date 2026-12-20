import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:torn_pda/models/player_search/player_search_filters.dart';
import 'package:torn_pda/providers/theme_provider.dart';
import 'package:torn_pda/widgets/player_search/player_search_filters_form.dart';

void main() {
  testWidgets('every filter lays out inside a scroll view and searches', (tester) async {
    SharedPreferences.setMockInitialValues({});
    PlayerSearchFilters? sent;
    await tester.pumpWidget(
      ChangeNotifierProvider<ThemeProvider>(
        create: (_) => ThemeProvider(),
        child: MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(child: PlayerSearchFiltersForm(onSearch: (f) => sent = f)),
          ),
        ),
      ),
    );

    await tester.tap(find.text('No faction'));
    await tester.tap(find.text('Search'));

    expect(tester.takeException(), isNull);
    expect(sent?.status, PlayerSearchStatus.noFaction);
  });
}
