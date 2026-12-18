import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/services.dart' show MethodChannel, Uint8List;
import 'package:flutter/widgets.dart' show Color, Size, TransformationController, VoidCallback;
import 'package:flutter_test/flutter_test.dart';
import 'package:torn_pda/models/territory_map/territory_file.dart';
import 'package:torn_pda/providers/territory_map_controller.dart';
import 'package:torn_pda/utils/shared_prefs.dart';
import 'package:torn_pda/utils/territory_map/offscreen_queue.dart';
import 'package:torn_pda/utils/territory_map/territory_map_files.dart';
import 'package:torn_pda/widgets/territory_map/territory_base_painter.dart';
import 'package:torn_pda/widgets/territory_map/territory_map_raster.dart';

import '../../models/territory_map/sample_data.dart';

class _Files extends TerritoryMapFiles {
  @override
  Future<Uint8List?> readCached(String name) async => null;

  @override
  Future<Uint8List> readBundledTerritories() async =>
      utf8.encode(readGzip('test/models/territory_map/fixtures/territories-sectors-1-2.json.gz'));

  @override
  Future<TerritoryFile> decodeTerritories(Uint8List bytes) async => parseTerritoryFile(utf8.decode(bytes));
}

class _Queue extends OffscreenQueue {
  Completer<ui.Image>? stuck;
  bool brokenViews = false;
  Duration slow = Duration.zero;

  @override
  Future<void> waitDrawn(ui.Image image) async {
    await Future<void>.delayed(slow);
    return super.waitDrawn(image);
  }

  @override
  Future<ui.Image> image(ui.Picture picture, int width, int height) {
    final held = stuck;
    if (held == null) return super.image(picture, width, height);
    picture.dispose();
    return held.future;
  }

  @override
  Future<ui.Image?> imageIf(bool Function() wanted, ui.Picture picture, int width, int height) {
    if (!brokenViews) return super.imageIf(wanted, picture, width, height);
    picture.dispose();
    return Future.error(StateError('no GPU'));
  }
}

class _Controller extends TerritoryMapController {
  _Controller({super.files});

  final _queue = _Queue();

  @override
  _Queue get offscreen => _queue;
}

Future<void> _until(bool Function() done) async {
  while (!done()) {
    await Future<void>.delayed(const Duration(milliseconds: 10));
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory tempDir;
  const paths = MethodChannel('plugins.flutter.io/path_provider');

  setUpAll(() {
    tempDir = Directory.systemTemp.createTempSync('territory_map_raster');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      paths,
      (call) async => tempDir.path,
    );
  });

  tearDownAll(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(paths, null);
    tempDir.deleteSync(recursive: true);
  });

  TerritoryPaints newPaints() =>
      TerritoryPaints(lightTheme: true, background: const Color(0xFFFFFFFF), ground: null, strip: null);

  Future<TerritoryMapRaster> openRaster(
    TransformationController transform,
    VoidCallback onChange, {
    _Controller? withController,
    Duration wait = const Duration(seconds: 20),
  }) async {
    await Prefs().setTerritoryMapStateSavedAt(DateTime.now().millisecondsSinceEpoch);
    final files = _Files();
    final controller = withController ?? _Controller(files: files);
    await controller.open(files, myFactionId: 0);
    controller.close(files);

    final raster = TerritoryMapRaster(controller, transform, onChange, farImageWait: wait)
      ..size = const Size(400, 800)
      ..paints = newPaints()
      ..holdStill = true;
    addTearDown(raster.dispose);
    return raster;
  }

  TransformationController zoomedTo(double scale) =>
      TransformationController()..value.scaleByDouble(scale, scale, 1, 1);

  test('zoomed reopening sharpens in the background', () async {
    final raster = await openRaster(zoomedTo(1), () {});
    raster.drawFarImage(100);
    raster.keepStill();
    expect(raster.sharpening, isFalse);
    await _until(() => raster.farImage != null);

    raster.keepStill();
    expect(raster.sharpening, isTrue);
    expect(raster.snapshot, isNull);
    expect(raster.standIn, isTrue);

    await _until(() => !raster.sharpening);
    expect(raster.still, isTrue);
  });

  test('a gesture up close keeps the vectors until sharp', () async {
    final transform = zoomedTo(3);
    final seen = <({bool sharpening, bool standIn})>[];
    late final TerritoryMapRaster raster;
    raster = await openRaster(transform, () => seen.add((sharpening: raster.sharpening, standIn: raster.standIn)));
    raster.drawFarImage(100);
    await _until(() => raster.farImage != null);
    raster.keepStill();
    await _until(() => raster.still);
    seen.clear();

    transform.value = transform.value.clone()..translateByDouble(-10, 0, 0, 1);
    raster.onMove();
    raster.keepStill();
    expect(raster.sharpening, isFalse);

    await _until(() => raster.still);
    expect(seen.first, (sharpening: true, standIn: false));
  });

  test('a silent city image gives up, then retries on new colors', () async {
    final controller = _Controller(files: _Files());
    final answer = controller.offscreen.stuck = Completer<ui.Image>();
    final raster = await openRaster(
      zoomedTo(1),
      () {},
      withController: controller,
      wait: const Duration(milliseconds: 500),
    );
    raster.drawFarImage(100);
    await _until(() => raster.farImageFailed);

    final recorder = ui.PictureRecorder();
    ui.Canvas(recorder);
    final lateImage = await recorder.endRecording().toImage(1, 1);
    answer.complete(lateImage);
    await Future<void>.delayed(Duration.zero);
    expect(lateImage.debugDisposed, isTrue);
    expect(raster.farImage, isNull);

    controller.offscreen.stuck = null;
    raster.drawFarImage(100);
    expect(raster.busy, isFalse);
    raster.paints = newPaints();
    raster.drawFarImage(100);
    await _until(() => raster.farImage != null);
    expect(raster.farImageFailed, isFalse);
  });

  test('a city image slower than the wait in total still arrives', () async {
    final controller = _Controller(files: _Files());
    controller.offscreen.slow = const Duration(milliseconds: 200);
    final raster = await openRaster(zoomedTo(1), () {}, withController: controller, wait: const Duration(seconds: 1));
    // Wide enough for several tiles
    raster.drawFarImage(1200);
    await _until(() => raster.farImage != null || raster.farImageFailed);
    expect(raster.farImage, isNotNull);
  });

  test('a failed sharp view waits for the camera to move', () async {
    final controller = _Controller(files: _Files());
    final transform = zoomedTo(1);
    var changes = 0;
    final raster = await openRaster(transform, () => changes++, withController: controller);
    raster.drawFarImage(100);
    await _until(() => raster.farImage != null);

    controller.offscreen.brokenViews = true;
    changes = 0;
    raster.keepStill();
    await _until(() => changes == 1);
    raster.keepStill();
    expect(raster.sharpening, isFalse);

    transform.value = transform.value.clone()..translateByDouble(-10, 0, 0, 1);
    raster.keepStill();
    expect(raster.sharpening, isTrue);
  });
}
