// Dart imports:
import 'dart:async';
import 'dart:developer';
import 'dart:io';

// Package imports:
import 'package:flutter/widgets.dart';
import 'package:path_provider/path_provider.dart';
import 'package:sembast/sembast_io.dart';
import 'package:synchronized/synchronized.dart';
import 'package:torn_pda/utils/safe_file.dart';

class PrefsDatabase {
  static Database? _database;
  static bool _isInitialized = false;
  static final StoreRef<String, dynamic> _store = stringMapStoreFactory.store('app_preferences');
  static final Lock _dbInitLock = Lock();
  static final Lock _opLock = Lock();

  /// Ensure the database is initialized
  static Future<Database> get database async {
    if (_database != null && _isInitialized) return _database!;

    return await _dbInitLock.synchronized(() async {
      if (_database != null && _isInitialized) return _database!;

      try {
        final file = await _file();
        if (!await file.parent.exists()) {
          await file.parent.create(recursive: true);
        }
        final repair = await _repair(file);
        final db = await databaseFactoryIo.openDatabase(file.path);
        if (repair.isNotEmpty) await _store.record(repairKey).put(db, repair);
        _database = db;
        _isInitialized = true;
        if (!Platform.isWindows) {
          unawaited(flushFileToDisk(file).catchError((Object e) => log(name: 'PrefsDB', 'Flush failed: $e')));
        }
        log(name: 'PrefsDB', 'Preferences database initialized at ${file.path}');
        return db;
      } catch (e) {
        log(name: 'PrefsDB', 'CRITICAL: Failed to initialize preferences database: $e');
        rethrow;
      }
    });
  }

  /// Set at startup, cleared after loading scripts
  static const repairKey = 'pda_prefsRepair';

  static Future<File> _file() async =>
      File('${(await getApplicationDocumentsDirectory()).path}/database/torn_pda_preferences.db');

  // Only access errors stop the opening
  static Future<String> _repair(File file) async {
    try {
      // Sembast compacts here, then renames it
      final compacted = File('${file.parent.path}/~${file.uri.pathSegments.last}');
      final missing = !await file.exists();
      final damaged = await isDamagedJsonFile(missing ? compacted : file);
      if (missing && !damaged && await compacted.exists()) return '';
      if (await restoreFromCopy(file, _copyOf(file)) || await restoreFromCopy(file, compacted)) return 'restored';
      return damaged ? 'damaged' : '';
    } catch (e) {
      if (e is PathAccessException && e.path == file.path) rethrow;
      log(name: 'PrefsDB', 'Repair failed: $e');
      return '';
    }
  }

  static File _copyOf(File file) => File('${file.path}.copy');

  static Future<bool> _isReadable() async {
    try {
      final file = await _file();
      if (await file.exists()) await (await file.open()).close();
      return true;
    } on PathAccessException {
      return false;
    } catch (_) {
      return true;
    }
  }

  /// iOS locks files until the first unlock
  static Future<void> waitUntilReadable() async {
    if (!Platform.isIOS) return;
    var secondsInFront = 0;
    while (secondsInFront < 10 && !await _isReadable()) {
      await Future.delayed(const Duration(seconds: 1));
      if (WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed) secondsInFront++;
    }
  }

  static Future<bool> canOpen() async {
    try {
      await database;
      return true;
    } catch (_) {
      return false;
    }
  }

  static const _copyEvery = Duration(hours: 1);

  static Future<void> keepCopy() async {
    return _opLock.synchronized(() async {
      if (!_isInitialized) return;
      try {
        final file = await _file();
        await flushFileToDisk(file);
        final copy = _copyOf(file);
        if (await copy.exists() && DateTime.now().difference(await copy.lastModified()) < _copyEvery) return;
        final bytes = await file.readAsBytes();
        if (bytes.isEmpty || bytes.contains(0)) return;
        await writeFileSafely(copy, bytes);
      } catch (e) {
        log(name: 'PrefsDB', 'Error keeping a copy: $e');
      }
    });
  }

  /// ========== STRING Methods ==========
  static Future<String> getString(String key, String defaultValue) async {
    return await _opLock.synchronized(() async {
      try {
        final db = await database;
        final value = await _store.record(key).get(db);
        return value as String? ?? defaultValue;
      } catch (e) {
        log(name: 'PrefsDB', 'Error getting string for key "$key": $e');
        return defaultValue;
      }
    });
  }

  static Future<void> setString(String key, String value) async {
    return _opLock.synchronized(() async {
      try {
        final db = await database;
        await _store.record(key).put(db, value);
      } catch (e) {
        log(name: 'PrefsDB', 'Error setting string for key "$key": $e');
        rethrow;
      }
    });
  }

  /// ========== INT Methods ==========
  static Future<int> getInt(String key, int defaultValue) async {
    return await _opLock.synchronized(() async {
      try {
        final db = await database;
        final value = await _store.record(key).get(db);
        return value as int? ?? defaultValue;
      } catch (e) {
        log(name: 'PrefsDB', 'Error getting int for key "$key": $e');
        return defaultValue;
      }
    });
  }

  static Future<void> setInt(String key, int value) async {
    return _opLock.synchronized(() async {
      try {
        final db = await database;
        await _store.record(key).put(db, value);
      } catch (e) {
        log(name: 'PrefsDB', 'Error setting int for key "$key": $e');
        rethrow;
      }
    });
  }

  /// ========== DOUBLE Methods ==========
  static Future<double> getDouble(String key, double defaultValue) async {
    return await _opLock.synchronized(() async {
      try {
        final db = await database;
        final value = await _store.record(key).get(db);
        return value as double? ?? defaultValue;
      } catch (e) {
        log(name: 'PrefsDB', 'Error getting double for key "$key": $e');
        return defaultValue;
      }
    });
  }

  static Future<void> setDouble(String key, double value) async {
    return _opLock.synchronized(() async {
      try {
        final db = await database;
        await _store.record(key).put(db, value);
      } catch (e) {
        log(name: 'PrefsDB', 'Error setting double for key "$key": $e');
        rethrow;
      }
    });
  }

  /// ========== BOOL Methods ==========
  static Future<bool> getBool(String key, bool defaultValue) async {
    return await _opLock.synchronized(() async {
      try {
        final db = await database;
        final value = await _store.record(key).get(db);
        return value as bool? ?? defaultValue;
      } catch (e) {
        log(name: 'PrefsDB', 'Error getting bool for key "$key": $e');
        return defaultValue;
      }
    });
  }

  static Future<void> setBool(String key, bool value) async {
    return _opLock.synchronized(() async {
      try {
        final db = await database;
        await _store.record(key).put(db, value);
      } catch (e) {
        log(name: 'PrefsDB', 'Error setting bool for key "$key": $e');
        rethrow;
      }
    });
  }

  /// ========== STRING LIST Methods ==========
  static Future<List<String>> getStringList(String key, List<String> defaultValue) async {
    return await _opLock.synchronized(() async {
      try {
        final db = await database;
        final value = await _store.record(key).get(db);
        if (value == null) return defaultValue;
        if (value is List) {
          return List<String>.from(value);
        }
        return defaultValue;
      } catch (e) {
        log(name: 'PrefsDB', 'Error getting string list for key "$key": $e');
        return defaultValue;
      }
    });
  }

  static Future<void> setStringList(String key, List<String> value) async {
    return _opLock.synchronized(() async {
      try {
        final db = await database;
        await _store.record(key).put(db, value);
      } catch (e) {
        log(name: 'PrefsDB', 'Error setting string list for key "$key": $e');
        rethrow;
      }
    });
  }

  /// ========== UTILITY Methods ==========

  /// Remove a specific key
  static Future<void> remove(String key) async {
    return _opLock.synchronized(() async {
      try {
        final db = await database;
        await _store.record(key).delete(db);
      } catch (e) {
        log(name: 'PrefsDB', 'Error removing key "$key": $e');
      }
    });
  }

  /// Check if a key exists
  static Future<bool> containsKey(String key) async {
    return await _opLock.synchronized(() async {
      try {
        final db = await database;
        final value = await _store.record(key).get(db);
        return value != null;
      } catch (e) {
        log(name: 'PrefsDB', 'Error checking key "$key": $e');
        return false;
      }
    });
  }

  /// Get all keys in the database
  static Future<List<String>> getKeys() async {
    return await _opLock.synchronized(() async {
      try {
        final db = await database;
        final records = await _store.find(db);
        return records.map((r) => r.key).toList();
      } catch (e) {
        log(name: 'PrefsDB', 'Error getting all keys: $e');
        return [];
      }
    });
  }

  /// Clear all preferences (use with caution!)
  static Future<void> clear() async {
    return _opLock.synchronized(() async {
      try {
        final db = await database;
        await _store.delete(db);
        log(name: 'PrefsDB', 'All preferences cleared');
      } catch (e) {
        log(name: 'PrefsDB', 'Error clearing all preferences: $e');
        rethrow;
      }
    });
  }

  /// Get database stats for debugging
  static Future<Map<String, dynamic>> getStats() async {
    return await _opLock.synchronized(() async {
      try {
        final db = await database;
        final records = await _store.find(db);
        return {
          'total_keys': records.length,
          'database_path': _database?.path ?? 'unknown',
          'is_initialized': _isInitialized,
        };
      } catch (e) {
        log(name: 'PrefsDB', 'Error getting stats: $e');
        return {'error': e.toString()};
      }
    });
  }

  /// Close the database connection (for cleanup)
  static Future<void> close() async {
    return _opLock.synchronized(() async {
      if (_database != null) {
        await _database!.close();
        _database = null;
        _isInitialized = false;
        log(name: 'PrefsDB', 'Preferences database closed');
      }
    });
  }

  /// ========== BACKUP/RESTORE Methods ==========

  /// Get all preferences as a Map (for backup export)
  static Future<Map<String, dynamic>> getAll() async {
    return await _opLock.synchronized(() async {
      try {
        final db = await database;
        final records = await _store.find(db);
        final Map<String, dynamic> result = {};

        for (final record in records) {
          result[record.key] = record.value;
        }

        log(name: 'PrefsDB', 'Exported ${result.length} keys for backup');
        return result;
      } catch (e) {
        log(name: 'PrefsDB', 'Error exporting all preferences: $e');
        return {};
      }
    });
  }

  /// Restore all preferences from a Map (for backup import)
  /// Uses a transaction to ensure all-or-nothing
  static Future<void> restoreAll(Map<String, dynamic> data) async {
    return _opLock.synchronized(() async {
      try {
        final db = await database;

        await db.transaction((txn) async {
          for (final entry in data.entries) {
            await _store.record(entry.key).put(txn, entry.value);
          }
        });

        log(name: 'PrefsDB', 'Restored ${data.length} keys from backup');
      } catch (e) {
        log(name: 'PrefsDB', 'CRITICAL: Error restoring preferences: $e');
        rethrow;
      }
    });
  }

  /// Clear all preferences (danger!)
  static Future<void> clearAll() async {
    return _opLock.synchronized(() async {
      try {
        final db = await database;
        await _store.delete(db);
        log(name: 'PrefsDB', 'All preferences cleared');
      } catch (e) {
        log(name: 'PrefsDB', 'Error clearing all preferences: $e');
        rethrow;
      }
    });
  }
}
