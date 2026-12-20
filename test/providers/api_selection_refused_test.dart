import 'package:flutter_test/flutter_test.dart';
import 'package:torn_pda/providers/api/api_utils.dart';

void main() {
  test('only a refused or unreadable call is split', () {
    expect(selectionRefused(null), isTrue);
    expect(selectionRefused(ApiError(errorId: 4)), isTrue);
    expect(selectionRefused(ApiError(errorId: 16)), isTrue);

    for (final passing in [0, 5, 8, 9, 14, 17, 100]) {
      expect(selectionRefused(ApiError(errorId: passing)), isFalse, reason: 'error $passing');
    }
    expect(selectionRefused({'messages': []}), isFalse);
  });
}
