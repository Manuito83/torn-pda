import 'package:flutter_test/flutter_test.dart';
import 'package:torn_pda/models/territory_map/flight_boarding.dart';

void main() {
  test('a lap shows every line once', () {
    final lap = [for (var i = 0; i < boardingLines.length; i++) boardingLine(boardingLineEvery * i, 7)];
    expect(lap.toSet(), boardingLines.toSet());
    expect(boardingLine(boardingLineEvery * boardingLines.length, 7), lap.first);
  });

  test('a line stays for its turn', () {
    final first = boardingLine(Duration.zero, 7);
    expect(boardingLine(boardingLineEvery - const Duration(milliseconds: 1), 7), first);
    expect(boardingLine(boardingLineEvery, 7), isNot(first));
  });
}
