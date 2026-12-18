import 'dart:async';
import 'dart:collection';
import 'dart:math';
import 'dart:ui' as ui;

// GPU jobs, one at a time
class OffscreenQueue {
  OffscreenQueue({this.stuckAfter = const Duration(seconds: 15), this.tileSide = 512});

  final Duration stuckAfter;

  // Bigger single jobs hang weak GPUs
  final int tileSide;
  final _waiting = ListQueue<Future<void> Function()>();
  bool _busy = false;

  // Urgent jobs skip the waiting ones
  Future<T> run<T>(Future<T> Function() job, {bool urgent = false}) {
    final done = Completer<T>();
    // A hung job fails, never waits forever
    Future<void> task() => Future.sync(job).timeout(stuckAfter).then(done.complete, onError: done.completeError);
    urgent ? _waiting.addFirst(task) : _waiting.addLast(task);
    if (!_busy) {
      _busy = true;
      scheduleMicrotask(_drain);
    }
    return done.future;
  }

  Future<void> _drain() async {
    while (_waiting.isNotEmpty) {
      await _waiting.removeFirst()();
    }
    _busy = false;
  }

  // Takes the picture and disposes it
  Future<ui.Image> image(ui.Picture picture, int width, int height) => run(() => _render(picture, width, height));

  // Map area drawn by tiles, then assembled
  Future<ui.Image> tiledImage(
    ui.Rect area,
    int width,
    void Function(ui.Canvas canvas, ui.Rect part) paint, {
    void Function()? onProgress,
  }) async {
    final scale = width / area.width;
    final height = (area.height * scale).ceil();
    // Strokes and trees reach past tiles
    final bleed = max(20.0, 4 / scale);

    ui.Picture record(ui.Rect tile) {
      final recorder = ui.PictureRecorder();
      final canvas = ui.Canvas(recorder)
        ..translate(-tile.left, -tile.top)
        ..scale(scale)
        ..translate(-area.left, -area.top);
      paint(
        canvas,
        ui.Rect.fromPoints(tile.topLeft / scale, tile.bottomRight / scale).shift(area.topLeft).inflate(bleed),
      );
      return recorder.endRecording();
    }

    final tiles = [
      for (var top = 0; top < height; top += tileSide)
        for (var left = 0; left < width; left += tileSide)
          ui.Rect.fromLTRB(
            left.toDouble(),
            top.toDouble(),
            min(left + tileSide, width).toDouble(),
            min(top + tileSide, height).toDouble(),
          ),
    ];
    if (tiles.length == 1) return image(record(tiles.single), width, height);

    Future<ui.Image> job(ui.Rect tile) async {
      final drawn = await image(record(tile), tile.width.toInt(), tile.height.toInt());
      onProgress?.call();
      return drawn;
    }

    // Small first job compiles the shaders
    final warmUp = ui.Rect.fromLTWH((width ~/ 2).toDouble(), (height ~/ 2).toDouble(), 64, 64);
    // Edges rasterize differently, trim a margin
    final all = ui.Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble());
    final padded = [for (final tile in tiles) tile.inflate(8).intersect(all)];
    // All recorded now, from the same data
    final drawn = await Future.wait([job(warmUp), for (final tile in padded) job(tile)], cleanUp: (i) => i.dispose());

    try {
      final recorder = ui.PictureRecorder();
      final canvas = ui.Canvas(recorder);
      final paint = ui.Paint()..filterQuality = ui.FilterQuality.none;
      for (final (i, tile) in tiles.indexed) {
        canvas.drawImageRect(drawn[i + 1], tile.shift(-padded[i].topLeft), tile, paint);
      }
      return await image(recorder.endRecording(), width, height);
    } finally {
      for (final tile in drawn) {
        tile.dispose();
      }
    }
  }

  // Skipped if outdated while queued
  Future<ui.Image?> imageIf(bool Function() wanted, ui.Picture picture, int width, int height) {
    return run(() async {
      if (wanted()) return _render(picture, width, height);
      picture.dispose();
      return null;
    });
  }

  Future<ui.Image> _render(ui.Picture picture, int width, int height) async {
    try {
      final image = await picture.toImage(width, height);
      await waitDrawn(image);
      return image;
    } finally {
      picture.dispose();
    }
  }

  // Reading a pixel waits for the GPU
  Future<void> waitDrawn(ui.Image image) async {
    const pixel = ui.Rect.fromLTWH(0, 0, 1, 1);
    final recorder = ui.PictureRecorder();
    ui.Canvas(recorder).drawImageRect(image, pixel, pixel, ui.Paint());
    final picture = recorder.endRecording();
    try {
      final read = await picture.toImage(1, 1);
      try {
        await read.toByteData();
      } finally {
        read.dispose();
      }
    } catch (_) {
      // The image is still usable
    } finally {
      picture.dispose();
    }
  }
}
