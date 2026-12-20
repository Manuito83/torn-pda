import 'package:flutter_test/flutter_test.dart';
import 'package:torn_pda/models/tabsave_model.dart';

void main() {
  test('heading line breaks and indentation are removed', () {
    expect(cleanTabTitle('\n\t\t\n          Job   Listing\n\t'), 'Job Listing');
  });

  test('saved tabs with broken titles are restored clean', () {
    expect(TabsSave.fromJson({'pageTitle': '\n\n   People'}).pageTitle, 'People');
    expect(TabsSave.fromJson({}).pageTitle, isNull);
  });
}
