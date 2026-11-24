import 'package:flutter_test/flutter_test.dart';
import 'package:torn_pda/models/items_model.dart';

void main() {
  test('coverage accepts numbers and numeric text', () {
    final coverage = Coverage.fromJson({
      "Full Body Coverage": "2.67",
      "Heart Coverage": 10,
      "Chest Coverage": 52.21,
      "Arm Coverage": "n/a",
    });
    expect(coverage.fullBodyCoverage, 2.67);
    expect(coverage.heartCoverage, 10.0);
    expect(coverage.chestCoverage, 52.21);
    expect(coverage.armCoverage, 0.0);
    expect(coverage.legCoverage, 0.0);
  });

  test('items list with a Spectre piece parses', () {
    final model = ItemsModel.fromJson({
      "items": {
        "1558": {
          "name": "Spectre Helmet",
          "type": "Defensive",
          "coverage": {"Full Body Coverage": "2.67", "Head Coverage": 10.14},
        },
      },
    });
    expect(model.items!["1558"]!.coverage!.fullBodyCoverage, 2.67);
  });
}
