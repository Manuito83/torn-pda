import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:torn_pda/utils/safe_file.dart';
import 'package:torn_pda/utils/sembast_db.dart';

void main() {
  late Directory dir;
  late File file;
  late File copy;

  setUp(() {
    dir = Directory.systemTemp.createTempSync('safe_file');
    file = File('${dir.path}/a.json');
    copy = File('${dir.path}/a.json.copy');
    TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (_) async => dir.path,
    );
  });

  tearDown(() => dir.deleteSync(recursive: true));

  test('empty and zeroed files are damaged', () async {
    expect(await isDamagedJsonFile(file), isFalse);
    file.writeAsStringSync('');
    expect(await isDamagedJsonFile(file), isTrue);
    file.writeAsBytesSync(List.filled(5000, 0));
    expect(await isDamagedJsonFile(file), isTrue);
    file.writeAsStringSync('[{"name":"a"}]');
    expect(await isDamagedJsonFile(file), isFalse);
  });

  test('a healthy file is never replaced', () async {
    copy.writeAsStringSync('{"version":1}\n{"key":"a"}\n');
    file.writeAsStringSync('{"version":1}\n');
    expect(await restoreFromCopy(file, copy), isFalse);
    expect(file.readAsStringSync(), '{"version":1}\n');
  });

  test('a damaged copy is not used', () async {
    file.writeAsStringSync('');
    copy.writeAsBytesSync([0, 0]);
    expect(await restoreFromCopy(file, copy), isFalse);
  });

  test('settings survive a zeroed file', () async {
    await PrefsDatabase.setString('theme', 'dark');
    await PrefsDatabase.keepCopy();
    await PrefsDatabase.close();

    final db = File('${dir.path}/database/torn_pda_preferences.db');
    db.writeAsBytesSync(List.filled(db.lengthSync(), 0));
    expect(await PrefsDatabase.getString('theme', 'light'), 'dark');
    expect(await PrefsDatabase.getString(PrefsDatabase.repairKey, ''), 'restored');
    await PrefsDatabase.close();

    db.deleteSync();
    expect(await PrefsDatabase.getString('theme', 'light'), 'dark');
    await PrefsDatabase.close();

    // Turned off while sembast was renaming
    db.deleteSync();
    File('${dir.path}/database/~torn_pda_preferences.db').writeAsBytesSync(List.filled(200, 0));
    expect(await PrefsDatabase.getString('theme', 'light'), 'dark');
    await PrefsDatabase.close();
  });

  test('old lines never win over the copy', () async {
    const start = '{"version":1}\n{"key":"a","value":1}\n';
    copy.writeAsStringSync('$start{"key":"a","value":2}\n');
    file.writeAsBytesSync([...start.codeUnits, ...List.filled(100, 0)]);
    expect(await restoreFromCopy(file, copy), isTrue);
    expect(file.readAsStringSync(), copy.readAsStringSync());
  });

  test('what was saved after the copy survives too', () async {
    await PrefsDatabase.setString('old', 'kept');
    await PrefsDatabase.setString('theme', 'dark');
    final db = File('${dir.path}/database/torn_pda_preferences.db');
    await PrefsDatabase.keepCopy();
    await PrefsDatabase.setString('theme', 'light');
    await PrefsDatabase.setString('new', 'kept');
    await PrefsDatabase.close();

    // Cut short while compacting
    final lines = db.readAsLinesSync();
    final left = [lines.first, ...lines.where((l) => l.contains('light') || l.contains('"new"'))];
    db.writeAsBytesSync([...'${left.join('\n')}\n'.codeUnits, ...List.filled(300, 0)]);

    expect(await PrefsDatabase.getString('old', ''), 'kept');
    expect(await PrefsDatabase.getString('new', ''), 'kept');
    expect(await PrefsDatabase.getString('theme', ''), 'light');
    await PrefsDatabase.close();
  });
}
