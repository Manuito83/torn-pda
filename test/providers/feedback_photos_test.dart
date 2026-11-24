import 'package:flutter_test/flutter_test.dart';
import 'package:torn_pda/providers/feedback_photos.dart';

void main() {
  test('reads each author once', () async {
    final asked = <int>[];
    final photos = FeedbackPhotos(
      fetch: (id) async {
        asked.add(id);
        return 'https://profileimages.torn.com/$id.png';
      },
    );
    await Future.wait([photos.ensure(7), photos.ensure(7), photos.ensure(8)]);
    await photos.ensure(7);
    expect(asked, [7, 8]);
    expect(photos.photoOf(7), 'https://profileimages.torn.com/7.png');
    expect(photos.photoOf(null), isNull);
  });

  test('a failed read is not retried', () async {
    var calls = 0;
    final photos = FeedbackPhotos(
      fetch: (id) async {
        calls++;
        if (id == 1) throw Exception('offline');
        return null;
      },
    );
    await photos.ensure(1);
    await photos.ensure(2);
    await photos.ensure(1);
    expect((photos.photoOf(1), photos.photoOf(2), calls), (null, null, 2));
  });

  test('notifies on a photo, not after dispose', () async {
    var heard = 0;
    final photos = FeedbackPhotos(fetch: (id) async => 'https://profileimages.torn.com/$id.png')
      ..addListener(() => heard++);
    await photos.ensure(1);
    expect(heard, 1);
    final closed = FeedbackPhotos(fetch: (id) async => 'https://profileimages.torn.com/$id.png');
    final pending = closed.ensure(5);
    closed.dispose();
    await pending;
    expect(closed.photoOf(5), isNull);
  });
}
