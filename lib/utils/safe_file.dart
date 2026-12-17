import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

/// Sudden shutdowns leave files empty or zeroed
Future<bool> isDamagedJsonFile(File file) async {
  if (!await file.exists()) return false;
  final reader = await file.open();
  try {
    final start = await reader.read(64);
    await reader.setPosition(max(0, await reader.length() - 64));
    return !_startsAsJson(start) || (await reader.read(64)).contains(0);
  } finally {
    await reader.close();
  }
}

bool _startsAsJson(List<int> bytes) {
  final start = String.fromCharCodes(bytes.take(64)).trimLeft();
  return start.startsWith('{') || start.startsWith('[');
}

/// Keeps the old file until done
Future<void> writeFileSafely(File file, List<int> bytes) async {
  final temp = File('${file.path}.new');
  await temp.writeAsBytes(bytes, flush: true);
  await temp.rename(file.path);
}

Future<void> flushFileToDisk(File file) async {
  final writer = await file.open(mode: FileMode.append);
  try {
    await writer.flush();
  } finally {
    await writer.close();
  }
}

/// True if the copy was used
Future<bool> restoreFromCopy(File file, File copy) async {
  if (!await copy.exists() || await isDamagedJsonFile(copy)) return false;
  final saved = _wholeLines(await copy.readAsBytes());
  if (saved.isEmpty) return false;
  var left = Uint8List(0);
  if (await file.exists()) {
    if (!await isDamagedJsonFile(file)) return false;
    left = _goodLines(await file.readAsBytes());
  }
  await writeFileSafely(file, _join(saved, left));
  return true;
}

Uint8List _wholeLines(Uint8List bytes) => Uint8List.sublistView(bytes, 0, bytes.lastIndexOf(10) + 1);

Uint8List _goodLines(Uint8List bytes) {
  if (!_startsAsJson(bytes)) return Uint8List(0);
  final zeros = bytes.indexOf(0);
  return _wholeLines(zeros < 0 ? bytes : Uint8List.sublistView(bytes, 0, zeros));
}

// Later lines replace earlier ones
Uint8List _join(Uint8List saved, Uint8List left) {
  if (_startsWith(saved, left)) return saved;
  if (_startsWith(left, saved)) return left;
  final afterHeader = Uint8List.sublistView(left, left.indexOf(10) + 1);
  return (BytesBuilder(copy: false)
        ..add(saved)
        ..add(afterHeader))
      .takeBytes();
}

bool _startsWith(Uint8List bytes, Uint8List start) {
  if (start.length > bytes.length) return false;
  for (var i = 0; i < start.length; i++) {
    if (bytes[i] != start[i]) return false;
  }
  return true;
}
