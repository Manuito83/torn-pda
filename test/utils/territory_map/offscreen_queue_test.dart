import 'dart:async';
import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:torn_pda/utils/territory_map/offscreen_queue.dart';

void main() {
  test('jobs never overlap, even after one fails', () async {
    final queue = OffscreenQueue();
    final first = Completer<void>();
    final events = <String>[];

    final failing = queue.run(() async {
      events.add('first starts');
      await first.future;
      throw StateError('gpu');
    });
    final second = queue.run(() async => events.add('second starts'));

    await Future<void>.delayed(Duration.zero);
    expect(events, ['first starts']);

    first.complete();
    await expectLater(failing, throwsStateError);
    await second;
    expect(events, ['first starts', 'second starts']);
  });

  test('an urgent job goes before the waiting ones', () async {
    final queue = OffscreenQueue();
    final hold = Completer<void>();
    final events = <String>[];

    final running = queue.run(() => hold.future);
    await Future<void>.delayed(Duration.zero);
    final waiting = queue.run(() async => events.add('waiting'));
    final urgent = queue.run(() async => events.add('urgent'), urgent: true);
    hold.complete();
    await Future.wait([running, waiting, urgent]);
    expect(events, ['urgent', 'waiting']);
  });

  test('a tiled image matches one drawn whole', () async {
    Future<Uint8List> pixels(int tileSide) async {
      final image = await OffscreenQueue(tileSide: tileSide).tiledImage(const Rect.fromLTWH(100, 50, 200, 120), 300, (
        canvas,
        part,
      ) {
        for (var x = 0.0; x < 400; x += 23) {
          for (var y = 0.0; y < 240; y += 17) {
            final block = Rect.fromLTWH(x, y, 14, 10);
            if (block.overlaps(part)) canvas.drawRect(block, Paint()..color = Color(0xFF000000 + (x * y).toInt()));
          }
        }
      });
      expect((image.width, image.height), (300, 180));
      return (await image.toByteData())!.buffer.asUint8List();
    }

    expect(await pixels(64), await pixels(1024));
  });

  test('a hung job does not stall the rest', () async {
    final queue = OffscreenQueue(stuckAfter: const Duration(milliseconds: 20));
    final hung = expectLater(queue.run(() => Completer<void>().future), throwsA(isA<TimeoutException>()));

    expect(await queue.run(() async => true).timeout(const Duration(seconds: 2)), isTrue);
    await hung;
  });
}
