import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:torn_pda/utils/territory_map/offscreen_queue.dart';

const _quiet = Duration(milliseconds: 200);

// Still 3D city kept as one image
class StillCity extends ChangeNotifier {
  StillCity(this._queue);

  final OffscreenQueue _queue;
  ui.Image? _image;
  ui.Size _size = ui.Size.zero;
  ui.Picture? _waiting;
  Timer? _wait;
  Listenable? _changes;
  int _version = 0;
  int _drawn = -1;
  bool _disposed = false;

  // Whatever repaints the city
  void watch(Listenable changes) {
    _changes?.removeListener(outdate);
    _changes = changes..addListener(outdate);
  }

  void outdate() => _version++;

  ui.Image? imageFor(ui.Size size) => _drawn == _version && _size == size ? _image : null;

  // Takes the picture, waits for quiet
  void capture(ui.Picture picture, ui.Size size, int width, int height) {
    _wait?.cancel();
    _waiting?.dispose();
    _waiting = picture;
    final version = _version;
    _wait = Timer(_quiet, () {
      _waiting = null;
      _queue
          .imageIf(() => !_disposed && version == _version, picture, width, height)
          .then(
            (image) {
              if (image == null) return;
              if (_disposed || version != _version) return image.dispose();
              _image?.dispose();
              _image = image;
              _size = size;
              _drawn = version;
              notifyListeners();
            },
            onError: (Object e) {
              debugPrint('territory map: still city failed: $e');
            },
          );
    });
  }

  @override
  void dispose() {
    _disposed = true;
    _changes?.removeListener(outdate);
    _wait?.cancel();
    _waiting?.dispose();
    _image?.dispose();
    super.dispose();
  }
}
