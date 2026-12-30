// Dart imports:
import 'dart:async';
import 'dart:collection';
import 'dart:convert';
import 'dart:math';

// Flutter imports:
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
// Package imports:
import 'package:http/http.dart' as http;
// Project imports:
import 'package:torn_pda/models/api_v2/torn_v2.enums.swagger.dart' as enums;
import 'package:torn_pda/models/chaining/attack_model.dart';
import 'package:torn_pda/models/chaining/targets_filters.dart';
import 'package:torn_pda/models/chaining/target_backup_model.dart';
import 'package:torn_pda/models/chaining/target_model.dart';
import 'package:torn_pda/models/chaining/target_sort.dart';
import 'package:torn_pda/models/chaining/yata/yata_distribution_models.dart';
import 'package:torn_pda/models/chaining/yata/yata_targets_export.dart';
import 'package:torn_pda/models/chaining/yata/yata_targets_import.dart';
import 'package:torn_pda/models/player_list_page.dart';
import 'package:torn_pda/models/profile/own_profile_basic.dart' show Status;
import 'package:torn_pda/providers/api/api_utils.dart';
import 'package:torn_pda/providers/api/api_v1_calls.dart';
import 'package:torn_pda/providers/api/api_v2_calls.dart';
import 'package:torn_pda/providers/ffscouter_cache_controller.dart';
import 'package:torn_pda/providers/player_notes_controller.dart';
import 'package:torn_pda/providers/user_controller.dart';
import 'package:torn_pda/utils/shared_prefs.dart';

class AddTargetResult {
  bool success;
  String? errorReason = "";
  String? targetId = "";
  String? targetName = "";

  AddTargetResult({required this.success, this.errorReason, this.targetId, this.targetName});
}

class UpdateTargetsResult {
  bool success;
  int numberErrors;
  int numberSuccessful;

  UpdateTargetsResult({required this.success, required this.numberErrors, required this.numberSuccessful});
}

class TornTargetsImportResult {
  final bool success;
  final int imported;
  final String? errorReason;

  TornTargetsImportResult({required this.success, required this.imported, this.errorReason});
}

class TargetsProvider extends ChangeNotifier {
  List<TargetModel> _targets = [];
  UnmodifiableListView<TargetModel> get allTargets => UnmodifiableListView(_targets);

  List<TargetModel> _oldTargetsList = [];

  final UserController _u = Get.find<UserController>();

  String _currentWordFilter = '';
  String get currentWordFilter => _currentWordFilter;

  List<String> _currentColorFilterOut = [];
  List<String> get currentColorFilterOut => _currentColorFilterOut;

  List<String> _favoriteSorts = [];
  List<String> get favoriteSorts => _favoriteSorts;

  TargetsFilters filters = TargetsFilters();

  bool hospitalOkayAtTop = false;
  TargetSortType secondarySortForOkay = TargetSortType.levelDes;

  TargetSortType? currentSort;

  bool _preferFFScouterOverEstimated = false;
  late final FFScouterCacheController _ffScouterCache = Get.find<FFScouterCacheController>();

  TargetsProvider() {
    restorePreferences();
  }

  double getEffectiveFairFight(TargetModel target) {
    if (target.fairFight != null && target.fairFight != -1) {
      return target.fairFight!;
    }
    if (_preferFFScouterOverEstimated && target.playerId != null) {
      final ffsEntry = _ffScouterCache.get(target.playerId!);
      if (ffsEntry != null && ffsEntry.fairFight != null) {
        return ffsEntry.fairFight!;
      }
    }
    return -1.0;
  }

  @override
  void dispose() {
    _targets.clear();
    _oldTargetsList.clear();
    super.dispose();
  }

  /// If providing [notes] or [notesColor], ensure that they are within 200
  /// chars and of an acceptable color (green, blue, red).
  Future<AddTargetResult> addTarget({
    required String? targetId,
    required dynamic attacks,
    String? notes = '',
    String? notesColor = '',
  }) async {
    try {
      // Validate target doesn't exist
      if (_targets.any((tar) => tar.playerId.toString() == targetId)) {
        return AddTargetResult(
          success: false,
          errorReason: 'Target already exists!',
        );
      }

      final dynamic myNewTargetModel = await ApiCallsV1.getTarget(playerId: targetId);

      if (myNewTargetModel is TargetModel) {
        _getRespectFF(attacks, myNewTargetModel);
        _getTargetFaction(myNewTargetModel);

        // Save to centralized notes
        if (notes != null && notes.isNotEmpty) {
          final notesController = Get.find<PlayerNotesController>();
          await notesController.setPlayerNote(
            playerId: targetId!,
            note: notes,
            color: notesColor ?? '',
            playerName: myNewTargetModel.name ?? 'Unknown Player',
          );
        }

        myNewTargetModel.hospitalSort = targetsSortHospitalTime(myNewTargetModel);
        myNewTargetModel.timeAdded = DateTime.now().millisecondsSinceEpoch;

        // Parse bounty ammount if it exists
        if (myNewTargetModel.basicicons?.icon13 != null) {
          myNewTargetModel.bountyAmount = _getBountyAmount(myNewTargetModel);
        }

        if (_preferFFScouterOverEstimated && myNewTargetModel.playerId != null) {
          await _ffScouterCache.ensureFresh([myNewTargetModel.playerId!]);
        }

        _targets.add(myNewTargetModel);
        await await _saveTargetsSharedPrefs();
        sortTargets(currentSort);
        notifyListeners();

        return AddTargetResult(
          success: true,
          targetId: myNewTargetModel.playerId.toString(),
          targetName: myNewTargetModel.name,
        );
      } else {
        // myNewTargetModel is ApiError
        final myError = myNewTargetModel as ApiError;
        notifyListeners();
        return AddTargetResult(
          success: false,
          errorReason: myError.errorReason,
        );
      }
    } catch (e) {
      notifyListeners();
      return AddTargetResult(
        success: false,
        errorReason: e.toString(),
      );
    }
  }

  /// The result of this needs to be passed to several functions, so that we don't need
  /// to call several times if looping. Example: we can loop the addTarget method 100 times, but
  /// the attack variable we provide is the same and we only requested it once.
  dynamic getAttacks() async {
    return await ApiCallsV1.getAttacks();
  }

  Future<int> addTargets(List<String> ids, {void Function(String id, AddTargetResult result)? onProgress}) async {
    final dynamic attacks = await getAttacks();
    var added = 0;
    for (final id in ids) {
      final result = await addTarget(targetId: id, attacks: attacks);
      if (result.success) added++;
      onProgress?.call(id, result);
      // Avoid issues with API limits
      if (ids.length > 60) await Future.delayed(const Duration(seconds: 1));
    }
    return added;
  }

  void _getTargetFaction(TargetModel myNewTargetModel) {
    if (myNewTargetModel.faction!.factionId != 0) {
      myNewTargetModel.hasFaction = true;
    } else {
      myNewTargetModel.hasFaction = false;
    }
  }

  void _getRespectFF(
    AttackModel attackModel,
    TargetModel myNewTargetModel, {
    double? oldRespect = -1,
    double? oldFF = -1,
  }) {
    double respect = -1;
    double? fairFight = -1; // Unknown
    List<bool> userWonOrDefended = <bool>[];
    attackModel.attacks!.forEach((key, value) {
      // We look for the our target in the the attacks list
      if (myNewTargetModel.playerId == value.defenderId || myNewTargetModel.playerId == value.attackerId) {
        // Only update if we have still not found a positive value (because
        // we lost or we have no records)
        if (value.respectGain > 0) {
          fairFight = value.modifiers!.fairFight;
          respect = fairFight! * 0.25 * (log(myNewTargetModel.level!) + 1);
        } else if (respect == -1) {
          respect = 0;
          fairFight = 1.00;
        }

        if (myNewTargetModel.playerId == value.defenderId) {
          if (value.result == Result.LOST || value.result == Result.STALEMATE) {
            // If we attacked and lost
            userWonOrDefended.add(false);
          } else {
            userWonOrDefended.add(true);
          }
        } else if (myNewTargetModel.playerId == value.attackerId) {
          if (value.result == Result.LOST || value.result == Result.STALEMATE) {
            // If we were attacked and the attacker lost
            userWonOrDefended.add(true);
          } else {
            userWonOrDefended.add(false);
          }
        }
      }
    });

    // Respect and fair fight should only update if they are not unknown (-1), which means we have a value
    // Otherwise, they default to -1 upon class instantiation
    if (respect != -1) {
      myNewTargetModel.respectGain = respect;
    } else if (respect == -1 && oldRespect != -1) {
      // If it is unknown BUT we have a previously recorded value, we need to provide it for the new target (or
      // otherwise it will default to -1). This can happen when the last attack on this target is not within the
      // last 100 total attacks and therefore it's not returned in the attackModel.
      myNewTargetModel.respectGain = oldRespect;
    }

    // Same as above
    if (fairFight != -1) {
      myNewTargetModel.fairFight = fairFight;
    } else if (fairFight == -1 && oldFF != -1) {
      myNewTargetModel.fairFight = oldFF;
    }

    if (userWonOrDefended.isNotEmpty) {
      myNewTargetModel.userWonOrDefended = userWonOrDefended.first;
    } else {
      myNewTargetModel.userWonOrDefended = true; // Placeholder
    }
  }

  Future<bool> updateTarget({
    required TargetModel targetToUpdate,
    required dynamic attacks,
  }) async {
    targetToUpdate.isUpdating = true;
    notifyListeners();

    if (_preferFFScouterOverEstimated && targetToUpdate.playerId != null) {
      await _ffScouterCache.ensureFresh([targetToUpdate.playerId!]);
    }

    try {
      final dynamic myUpdatedTargetModel = await ApiCallsV1.getTarget(playerId: targetToUpdate.playerId.toString());
      if (myUpdatedTargetModel is TargetModel) {
        _getRespectFF(
          attacks,
          myUpdatedTargetModel,
          oldRespect: targetToUpdate.respectGain,
          oldFF: targetToUpdate.fairFight,
        );
        _getTargetFaction(myUpdatedTargetModel);
        _targets[_targets.indexOf(targetToUpdate)] = myUpdatedTargetModel;
        final newTarget = _targets[_targets.indexOf(myUpdatedTargetModel)];
        _updateResultAnimation(newTarget, true);
        newTarget.lastUpdated = DateTime.now();
        newTarget.hospitalSort = targetsSortHospitalTime(targetToUpdate);

        // Parse bounty ammount if it exists
        if (myUpdatedTargetModel.basicicons?.icon13 != null) {
          newTarget.bountyAmount = _getBountyAmount(myUpdatedTargetModel);
        }

        await _saveTargetsSharedPrefs();
        return true;
      } else {
        // myUpdatedTargetModel is ApiError
        targetToUpdate.isUpdating = false;
        _updateResultAnimation(targetToUpdate, false);
        return false;
      }
    } catch (e) {
      targetToUpdate.isUpdating = false;
      _updateResultAnimation(targetToUpdate, false);
      return false;
    }
  }

  // _saveTargetsSharedPrefs() writes the whole list, so saving after every target made a full update
  // quadratic. During updateAllTargets we save at most once per interval and always once at the end.
  static const Duration _updateAllSaveInterval = Duration(seconds: 10);
  DateTime _lastUpdateAllSave = DateTime.fromMillisecondsSinceEpoch(0);
  bool _updateAllSavePending = false;

  Future<UpdateTargetsResult> updateAllTargets() async {
    _lastUpdateAllSave = DateTime.now();
    try {
      return await _updateAllTargets();
    } finally {
      if (_updateAllSavePending) {
        _updateAllSavePending = false;
        await _saveTargetsSharedPrefs();
      }
    }
  }

  Future<void> _saveAfterUpdateAllTarget() async {
    final now = DateTime.now();
    if (now.difference(_lastUpdateAllSave) < _updateAllSaveInterval) {
      _updateAllSavePending = true;
      return;
    }
    _lastUpdateAllSave = now;
    _updateAllSavePending = false;
    await _saveTargetsSharedPrefs();
  }

  Future<UpdateTargetsResult> _updateAllTargets() async {
    bool wasSuccessful = true;
    int numberOfErrors = 0;
    int numberSuccessful = 0;
    // Activate every single update icon
    for (final tar in _targets) {
      tar.isUpdating = true;
    }
    notifyListeners();

    _preferFFScouterOverEstimated = await Prefs().getPreferFFScouterOverEstimated();
    if (_preferFFScouterOverEstimated) {
      final allIds = _targets.where((t) => t.playerId != null).map((t) => t.playerId!).toList();
      await _ffScouterCache.ensureFresh(allIds);
    }

    // Then start the real update
    final dynamic attacks = await getAttacks();
    for (var i = 0; i < _targets.length; i++) {
      try {
        final dynamic myUpdatedTargetModel = await ApiCallsV1.getTarget(playerId: _targets[i].playerId.toString());
        if (myUpdatedTargetModel is TargetModel) {
          _getRespectFF(
            attacks,
            myUpdatedTargetModel,
            oldRespect: _targets[i].respectGain,
            oldFF: _targets[i].fairFight,
          );
          _getTargetFaction(myUpdatedTargetModel);
          _targets[i] = myUpdatedTargetModel;
          _updateResultAnimation(_targets[i], true);
          _targets[i].lastUpdated = DateTime.now();
          _targets[i].hospitalSort = targetsSortHospitalTime(_targets[i]);

          // Parse bounty amount if it exists
          if (myUpdatedTargetModel.basicicons?.icon13 != null) {
            _targets[i].bountyAmount = _getBountyAmount(myUpdatedTargetModel);
          }

          await _saveAfterUpdateAllTarget();
          numberSuccessful++;
        } else {
          // myUpdatedTargetModel is ApiError
          _updateResultAnimation(_targets[i], false);
          _targets[i].isUpdating = false;
          numberOfErrors++;
          wasSuccessful = false;
        }
        // Wait for the API limit (100 calls/minute)
        if (_targets.length > 75) {
          await Future.delayed(const Duration(seconds: 1), () {});
        }
      } catch (e) {
        _updateResultAnimation(_targets[i], false);
        _targets[i].isUpdating = false;
        numberOfErrors++;
        wasSuccessful = false;
      }
    }
    return UpdateTargetsResult(
      success: wasSuccessful,
      numberErrors: numberOfErrors,
      numberSuccessful: numberSuccessful,
    );
  }

  Future<void> updateTargetsAfterAttacks({required List<String> lastAttackedTargets}) async {
    // Copies the list locally, as it will be erased by the webview after it has been sent
    // so that other attacks are possible
    List<String> lastAttackedCopy = List<String>.from(lastAttackedTargets);
    await Future.delayed(const Duration(seconds: 15));

    if (_preferFFScouterOverEstimated) {
      final List<int> idsToUpdate =
          lastAttackedCopy.map((idStr) => int.tryParse(idStr)).where((id) => id != null).cast<int>().toList();
      await _ffScouterCache.ensureFresh(idsToUpdate);
    }

    // Get attacks full to use later
    final dynamic attacks = await getAttacks();

    // Local function for the update of several targets after attacking
    // Local function for the update of several targets after attacking
    for (final tar in _targets) {
      for (var i = 0; i < lastAttackedCopy.length; i++) {
        if (tar.playerId.toString() == lastAttackedCopy[i]) {
          tar.isUpdating = true;
          notifyListeners();
          try {
            final dynamic attackedTarget = await ApiCallsV1.getTarget(playerId: tar.playerId.toString());
            if (attackedTarget is TargetModel) {
              final targetIndex = _targets.indexOf(tar);
              _getRespectFF(
                attacks,
                attackedTarget,
                oldRespect: _targets[targetIndex].respectGain,
                oldFF: _targets[targetIndex].fairFight,
              );
              _getTargetFaction(attackedTarget);

              // Update the existing target directly
              _targets[targetIndex] = attackedTarget;
              _targets[targetIndex].lastUpdated = DateTime.now();
              _targets[targetIndex].hospitalSort = targetsSortHospitalTime(attackedTarget);

              // Parse bounty ammount if it exists
              if (attackedTarget.basicicons?.icon13 != null) {
                _targets[targetIndex].bountyAmount = _getBountyAmount(attackedTarget);
              }

              _updateResultAnimation(_targets[targetIndex], true);
              await _saveTargetsSharedPrefs();
            } else {
              tar.isUpdating = false;
              _updateResultAnimation(tar, false);
            }
          } catch (e) {
            tar.isUpdating = false;
            _updateResultAnimation(tar, false);
          }
          if (lastAttackedCopy.length > 40) {
            await Future.delayed(const Duration(seconds: 1), () {});
          }
        }
      }
    }
  }

  Future<void> _updateResultAnimation(TargetModel target, bool success) async {
    if (success) {
      target.justUpdatedWithSuccess = true;
      notifyListeners();
      await Future.delayed(const Duration(seconds: 5), () {});
      target.justUpdatedWithSuccess = false;
      notifyListeners();
    } else {
      target.justUpdatedWithError = true;
      notifyListeners();
      await Future.delayed(const Duration(seconds: 15), () {});
      target.justUpdatedWithError = false;
      notifyListeners();
    }
  }

  Future deleteTarget(TargetModel target) async {
    _oldTargetsList = List.from(_targets);
    final wasRemoved = _targets.remove(target);

    if (wasRemoved) {
      await await _saveTargetsSharedPrefs();
      notifyListeners();
      return true;
    } else {
      _oldTargetsList.clear();
      return false;
    }
  }

  void deleteTargetById(String? removedId) async {
    _oldTargetsList = List<TargetModel>.from(_targets);
    for (final tar in _targets) {
      if (tar.playerId.toString() == removedId) {
        _targets.remove(tar);
        break;
      }
    }
    notifyListeners();
    await _saveTargetsSharedPrefs();
  }

  Future<void> restoreTarget(TargetModel target) async {
    if (_targets.any((t) => t.playerId == target.playerId)) return;
    _targets.add(target);
    sortTargets(currentSort);
    notifyListeners();
    await _saveTargetsSharedPrefs();
  }

  void restoredDeleted() {
    _targets = List<TargetModel>.from(_oldTargetsList);
    _oldTargetsList.clear();
    notifyListeners();
  }

  /// CAREFUL!
  void wipeAllTargets() async {
    _targets.clear();
    await _saveTargetsSharedPrefs();
    notifyListeners();
  }

  void setFilterText(String newFilter) {
    _currentWordFilter = newFilter;
    notifyListeners();
  }

  void setFilterColorsOut(List<String> newFilter) {
    _currentColorFilterOut = newFilter;
    Prefs().setTargetsColorFilter(_currentColorFilterOut);
    notifyListeners();
  }

  void setFilters(TargetsFilters newFilters) {
    filters = newFilters;
    Prefs().setTargetsFilters(jsonEncode(filters.toJson()));
    notifyListeners();
  }

  Future<void> setHospitalOkayAtTop(bool value) async {
    hospitalOkayAtTop = value;
    await Prefs().setTargetsHospitalOkayAtTop(value);
    notifyListeners();
  }

  Future<void> setSecondarySortForOkay(TargetSortType type) async {
    secondarySortForOkay = type;
    await Prefs().setTargetsSecondarySortForOkay(type.index);
    notifyListeners();
  }

  void toggleFavoriteSort(TargetSortType type) {
    final key = type.toString();
    if (_favoriteSorts.contains(key)) {
      _favoriteSorts.remove(key);
    } else {
      _favoriteSorts.add(key);
    }
    Prefs().setTargetsSortFavorites(_favoriteSorts);
    notifyListeners();
  }

  void sortTargets(TargetSortType? sortType) async {
    currentSort = sortType ?? TargetSortType.nameAsc;
    switch (currentSort!) {
      case TargetSortType.levelDes:
        _targets.sort((a, b) => b.level!.compareTo(a.level!));
      case TargetSortType.levelAsc:
        _targets.sort((a, b) => a.level!.compareTo(b.level!));
      case TargetSortType.respectDes:
        _targets.sort((a, b) => b.respectGain!.compareTo(a.respectGain!));
      case TargetSortType.respectAsc:
        _targets.sort((a, b) => a.respectGain!.compareTo(b.respectGain!));
      case TargetSortType.ffDes:
        _targets.sort((a, b) => getEffectiveFairFight(b).compareTo(getEffectiveFairFight(a)));
      case TargetSortType.ffAsc:
        _targets.sort((a, b) => getEffectiveFairFight(a).compareTo(getEffectiveFairFight(b)));
      case TargetSortType.nameDes:
        _targets.sort((a, b) => b.name!.toLowerCase().compareTo(a.name!.toLowerCase()));
      case TargetSortType.nameAsc:
        _targets.sort((a, b) => a.name!.toLowerCase().compareTo(b.name!.toLowerCase()));
      case TargetSortType.lifeDes:
        _targets.sort((a, b) => b.life!.current!.compareTo(a.life!.current!));
      case TargetSortType.lifeAsc:
        _targets.sort((a, b) => a.life!.current!.compareTo(b.life!.current!));
      case TargetSortType.hospitalDes:
        _targets.sort((a, b) {
          final aOkay = (a.status?.state ?? 'Okay') == 'Okay';
          final bOkay = (b.status?.state ?? 'Okay') == 'Okay';

          if (hospitalOkayAtTop) {
            if (aOkay && !bOkay) return -1;
            if (!aOkay && bOkay) return 1;
          }

          if (aOkay && bOkay && hospitalOkayAtTop) {
            return _compareForSecondary(a, b, secondarySortForOkay);
          }

          return (b.hospitalSort ?? 0).compareTo(a.hospitalSort ?? 0);
        });
      case TargetSortType.hospitalAsc:
        _targets.sort((a, b) {
          final aOkay = (a.status?.state ?? 'Okay') == 'Okay';
          final bOkay = (b.status?.state ?? 'Okay') == 'Okay';

          if (hospitalOkayAtTop) {
            if (aOkay && !bOkay) return -1;
            if (!aOkay && bOkay) return 1;
          } else {
            if (aOkay && !bOkay) return 1;
            if (!aOkay && bOkay) return -1;
          }

          if (aOkay && bOkay) {
            return _compareForSecondary(a, b, secondarySortForOkay);
          }

          if ((a.hospitalSort ?? 0) > 0 && (b.hospitalSort ?? 0) > 0) {
            return (a.hospitalSort ?? 0).compareTo(b.hospitalSort ?? 0);
          } else if ((a.hospitalSort ?? 0) > 0) {
            return -1;
          } else if ((b.hospitalSort ?? 0) > 0) {
            return 1;
          } else {
            return (a.name ?? '').toLowerCase().compareTo((b.name ?? '').toLowerCase());
          }
        });
      case TargetSortType.colorDes:
        _targets.sort((a, b) {
          final notesController = Get.find<PlayerNotesController>();
          final aNote = notesController.getNoteForPlayer(a.playerId.toString());
          final bNote = notesController.getNoteForPlayer(b.playerId.toString());
          return (bNote?.color ?? '').toLowerCase().compareTo((aNote?.color ?? '').toLowerCase());
        });
      case TargetSortType.colorAsc:
        _targets.sort((a, b) {
          final notesController = Get.find<PlayerNotesController>();
          final aNote = notesController.getNoteForPlayer(a.playerId.toString());
          final bNote = notesController.getNoteForPlayer(b.playerId.toString());
          return (aNote?.color ?? '').toLowerCase().compareTo((bNote?.color ?? '').toLowerCase());
        });
      case TargetSortType.onlineDes:
        _targets.sort((a, b) => b.lastAction!.timestamp!.compareTo(a.lastAction!.timestamp!));
      case TargetSortType.onlineAsc:
        _targets.sort((a, b) => a.lastAction!.timestamp!.compareTo(b.lastAction!.timestamp!));
      case TargetSortType.notesDes:
        _targets.sort((a, b) {
          final notesController = Get.find<PlayerNotesController>();
          final aNote = notesController.getNoteForPlayer(a.playerId.toString());
          final bNote = notesController.getNoteForPlayer(b.playerId.toString());
          return (bNote?.note ?? '').toLowerCase().compareTo((aNote?.note ?? '').toLowerCase());
        });
      case TargetSortType.notesAsc:
        _targets.sort((a, b) {
          final notesController = Get.find<PlayerNotesController>();
          final aNote = notesController.getNoteForPlayer(a.playerId.toString());
          final bNote = notesController.getNoteForPlayer(b.playerId.toString());
          final aText = aNote?.note ?? '';
          final bText = bNote?.note ?? '';

          if (aText.isEmpty && bText.isNotEmpty) {
            return 1;
          } else if (aText.isNotEmpty && bText.isEmpty) {
            return -1;
          } else if (aText.isEmpty && bText.isEmpty) {
            return 0;
          } else {
            return aText.toLowerCase().compareTo(bText.toLowerCase());
          }
        });
      case TargetSortType.bounty:
        for (var t in _targets) {
          t.bountyAmount ??= 0;
        }
        _targets.sort((a, b) {
          return b.bountyAmount!.compareTo(a.bountyAmount!);
        });
      case TargetSortType.timeAddedDes:
        _targets.sort((a, b) {
          return b.timeAdded.compareTo(a.timeAdded);
        });
      case TargetSortType.timeAddedAsc:
        _targets.sort((a, b) {
          return a.timeAdded.compareTo(b.timeAdded);
        });
    }
    _saveSortSharedPrefs();
    await _saveTargetsSharedPrefs();
    notifyListeners();
  }

  int getTargetNumber() {
    return _targets.length;
  }

  String exportTargets() {
    final output = <TargetBackup>[];

    for (final tar in _targets) {
      final notesController = Get.find<PlayerNotesController>();
      final centralizedNote = notesController.getNoteForPlayer(tar.playerId.toString());
      tar.noteBackup = centralizedNote?.note ?? "";
      tar.colorBackup = centralizedNote?.color ?? "";

      final export = TargetBackup();
      export.id = tar.playerId;
      export.notes = tar.noteBackup;
      export.notesColor = tar.colorBackup;

      output.add(export);
    }
    return targetsBackupModelToJson(TargetsBackupModel(targetBackup: output));
  }

  Future _saveTargetsSharedPrefs() async {
    List<String> newPrefs = <String>[];
    for (final tar in _targets) {
      newPrefs.add(targetModelToJson(tar));
    }
    await Prefs().setTargetsList(newPrefs);
  }

  void _saveSortSharedPrefs() {
    late String sortToSave;
    switch (currentSort!) {
      case TargetSortType.levelDes:
        sortToSave = 'levelDes';
      case TargetSortType.levelAsc:
        sortToSave = 'levelAsc';
      case TargetSortType.respectDes:
        sortToSave = 'respectDes';
      case TargetSortType.respectAsc:
        sortToSave = 'respectAsc';
      case TargetSortType.ffDes:
        sortToSave = 'ffDes';
      case TargetSortType.ffAsc:
        sortToSave = 'ffAsc';
      case TargetSortType.nameDes:
        sortToSave = 'nameDes';
      case TargetSortType.nameAsc:
        sortToSave = 'nameAsc';
      case TargetSortType.lifeDes:
        sortToSave = 'lifeDes';
      case TargetSortType.lifeAsc:
        sortToSave = 'lifeAsc';
      case TargetSortType.hospitalDes:
        sortToSave = 'hospitalDes';
      case TargetSortType.hospitalAsc:
        sortToSave = 'hospitalAsc';
      case TargetSortType.colorDes:
        sortToSave = 'colorDes';
      case TargetSortType.colorAsc:
        sortToSave = 'colorAsc';
      case TargetSortType.onlineDes:
        sortToSave = 'onlineDes';
      case TargetSortType.onlineAsc:
        sortToSave = 'onlineAsc';
      case TargetSortType.notesDes:
        sortToSave = 'notesDes';
      case TargetSortType.notesAsc:
        sortToSave = 'notesAsc';
      case TargetSortType.bounty:
        sortToSave = 'bounty';
      case TargetSortType.timeAddedDes:
        sortToSave = 'timeAddedDes';
      case TargetSortType.timeAddedAsc:
        sortToSave = 'timeAddedAsc';
    }
    Prefs().setTargetsSort(sortToSave);
  }

  int _compareForSecondary(TargetModel a, TargetModel b, TargetSortType sortType) {
    switch (sortType) {
      case TargetSortType.levelDes:
        return (b.level ?? 0).compareTo(a.level ?? 0);
      case TargetSortType.levelAsc:
        return (a.level ?? 0).compareTo(b.level ?? 0);
      case TargetSortType.respectDes:
        return (b.respectGain ?? -1).compareTo(a.respectGain ?? -1);
      case TargetSortType.respectAsc:
        return (a.respectGain ?? -1).compareTo(b.respectGain ?? -1);
      case TargetSortType.ffDes:
        return getEffectiveFairFight(b).compareTo(getEffectiveFairFight(a));
      case TargetSortType.ffAsc:
        return getEffectiveFairFight(a).compareTo(getEffectiveFairFight(b));
      case TargetSortType.nameDes:
        return (b.name ?? '').toLowerCase().compareTo((a.name ?? '').toLowerCase());
      case TargetSortType.nameAsc:
        return (a.name ?? '').toLowerCase().compareTo((b.name ?? '').toLowerCase());
      case TargetSortType.lifeDes:
        return (b.life?.current ?? 0).compareTo(a.life?.current ?? 0);
      case TargetSortType.lifeAsc:
        return (a.life?.current ?? 0).compareTo(b.life?.current ?? 0);
      case TargetSortType.hospitalDes:
        return (b.hospitalSort ?? 0).compareTo(a.hospitalSort ?? 0);
      case TargetSortType.hospitalAsc:
        return (a.hospitalSort ?? 0).compareTo(b.hospitalSort ?? 0);
      case TargetSortType.colorDes:
        final notesController = Get.find<PlayerNotesController>();
        final aNote = notesController.getNoteForPlayer(a.playerId.toString());
        final bNote = notesController.getNoteForPlayer(b.playerId.toString());
        return (bNote?.color ?? '').toLowerCase().compareTo((aNote?.color ?? '').toLowerCase());
      case TargetSortType.colorAsc:
        final notesController = Get.find<PlayerNotesController>();
        final aNote = notesController.getNoteForPlayer(a.playerId.toString());
        final bNote = notesController.getNoteForPlayer(b.playerId.toString());
        return (aNote?.color ?? '').toLowerCase().compareTo((bNote?.color ?? '').toLowerCase());
      case TargetSortType.onlineDes:
        return (b.lastAction?.timestamp ?? 0).compareTo(a.lastAction?.timestamp ?? 0);
      case TargetSortType.onlineAsc:
        return (a.lastAction?.timestamp ?? 0).compareTo(b.lastAction?.timestamp ?? 0);
      case TargetSortType.notesDes:
        final notesController = Get.find<PlayerNotesController>();
        final aNote = notesController.getNoteForPlayer(a.playerId.toString());
        final bNote = notesController.getNoteForPlayer(b.playerId.toString());
        return (bNote?.note ?? '').toLowerCase().compareTo((aNote?.note ?? '').toLowerCase());
      case TargetSortType.notesAsc:
        final notesController = Get.find<PlayerNotesController>();
        final aNote = notesController.getNoteForPlayer(a.playerId.toString());
        final bNote = notesController.getNoteForPlayer(b.playerId.toString());
        final aText = aNote?.note ?? '';
        final bText = bNote?.note ?? '';
        if (aText.isEmpty && bText.isNotEmpty) return 1;
        if (aText.isNotEmpty && bText.isEmpty) return -1;
        if (aText.isEmpty && bText.isEmpty) return 0;
        return aText.toLowerCase().compareTo(bText.toLowerCase());
      case TargetSortType.bounty:
        return (b.bountyAmount ?? 0).compareTo(a.bountyAmount ?? 0);
      case TargetSortType.timeAddedDes:
        return b.timeAdded.compareTo(a.timeAdded);
      case TargetSortType.timeAddedAsc:
        return a.timeAdded.compareTo(b.timeAdded);
    }
  }

  bool targetPassesFilters(TargetModel t) {
    if (!filters.enabled) return true;

    // Level
    if (filters.levelRange != null) {
      final lvl = t.level;
      if (lvl == null || lvl < filters.levelRange!.start || lvl > filters.levelRange!.end) return false;
    }

    // Life current
    if (filters.lifeRange != null) {
      final life = t.life?.current;
      if (life == null || life < filters.lifeRange!.start || life > filters.lifeRange!.end) return false;
    }

    // Fair fight
    if (filters.fairFightRange != null) {
      final ff = getEffectiveFairFight(t);
      if (ff < filters.fairFightRange!.start || ff > filters.fairFightRange!.end) return false;
    }

    // Hospital time (minutes). hospitalSort stores epoch seconds when hospital ends.
    if (filters.hospitalTimeRange != null) {
      int now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
      if (t.status?.state == 'Hospital' && t.status?.until != null) {
        final remainingMinutes = ((t.status!.until! - now).clamp(0, double.maxFinite) / 60).toDouble();
        if (remainingMinutes < filters.hospitalTimeRange!.start || remainingMinutes > filters.hospitalTimeRange!.end) {
          return false;
        }
      } else {
        // Not in hospital; only include if range covers 0 minutes
        if (!(filters.hospitalTimeRange!.start <= 0 && filters.hospitalTimeRange!.end >= 0)) {
          return false;
        }
      }
    }

    return true;
  }

  Future<void> restorePreferences() async {
    _preferFFScouterOverEstimated = await Prefs().getPreferFFScouterOverEstimated();

    // Target list
    List<String> jsonTargets = await Prefs().getTargetsList();
    for (final jTar in jsonTargets) {
      final thisTarget = targetModelFromJson(jTar);
      _targets.add(thisTarget);
    }

    if (_preferFFScouterOverEstimated && _targets.isNotEmpty) {
      final allIds = _targets.where((t) => t.playerId != null).map((t) => t.playerId!).toList();
      _ffScouterCache.ensureFresh(allIds).then((fetched) {
        if (fetched > 0) notifyListeners();
      });
    }

    // Target sort
    final String targetSort = await Prefs().getTargetsSort();
    switch (targetSort) {
      case '':
        currentSort = TargetSortType.levelDes;
      case 'levelDes':
        currentSort = TargetSortType.levelDes;
      case 'levelAsc':
        currentSort = TargetSortType.levelAsc;
      case 'respectDes':
        currentSort = TargetSortType.respectDes;
      case 'respectAsc':
        currentSort = TargetSortType.respectAsc;
      case 'ffDes':
        currentSort = TargetSortType.ffDes;
      case 'ffAsc':
        currentSort = TargetSortType.ffAsc;
      case 'nameDes':
        currentSort = TargetSortType.nameDes;
      case 'nameAsc':
        currentSort = TargetSortType.nameAsc;
      case 'colorAsc':
        currentSort = TargetSortType.colorAsc;
      case 'colorDes':
        currentSort = TargetSortType.colorDes;
      case 'onlineDes':
        currentSort = TargetSortType.onlineDes;
      case 'onlineAsc':
        currentSort = TargetSortType.onlineAsc;
      case 'bounty':
        currentSort = TargetSortType.bounty;
      case 'timeAddedDes':
        currentSort = TargetSortType.timeAddedDes;
      case 'timeAddedAsc':
        currentSort = TargetSortType.timeAddedAsc;
    }

    // Targets color filter
    _currentColorFilterOut = await Prefs().getTargetsColorFilter();

    // Favorite sorts
    _favoriteSorts = await Prefs().getTargetsSortFavorites();

    // Filters
    final filtersJson = await Prefs().getTargetsFilters();
    if (filtersJson.isNotEmpty) {
      try {
        filters = TargetsFilters.fromJson(jsonDecode(filtersJson));
      } catch (_) {
        filters = TargetsFilters();
      }
    }

    hospitalOkayAtTop = await Prefs().getTargetsHospitalOkayAtTop();
    final secondaryIndex = await Prefs().getTargetsSecondarySortForOkay();
    if (secondaryIndex >= 0 && secondaryIndex < TargetSortType.values.length) {
      secondarySortForOkay = TargetSortType.values[secondaryIndex];
    }

    // Apply the restored sort if we have targets
    if (_targets.isNotEmpty && currentSort != null) {
      sortTargets(currentSort);
    } else {
      // Notification only if we didn't call sortTargets (which already calls notifyListeners)
      notifyListeners();
    }
  }

  // SERVER BACKUP RESTORE
  Future<void> restoreTargetsFromServerSave({required List<String> backup, required bool overwritte}) async {
    if (overwritte) {
      _targets.clear();
    }

    var filteredBackup = backup.where((bTar) {
      var backupTarget = targetModelFromJson(bTar);
      return !_targets.any((local) => local.playerId == backupTarget.playerId);
    }).toList();

    for (var lala in filteredBackup) {
      final target = targetModelFromJson(lala);
      _targets.add(target);

      // Also restore notes to centralized repository
      if (target.noteBackup != null && target.noteBackup!.isNotEmpty) {
        final notesController = Get.find<PlayerNotesController>();
        await notesController.setPlayerNote(
          playerId: target.playerId.toString(),
          note: target.noteBackup!,
          color: target.colorBackup ?? '',
          playerName: target.name ?? 'Unknown Player',
        );
      }
    }

    await _saveTargetsSharedPrefs();

    // Apply current sort to the restored targets
    if (_targets.isNotEmpty && currentSort != null) {
      sortTargets(currentSort);
    } else {
      notifyListeners();
    }
  }

  // Bounty calculation
  int? _getBountyAmount(TargetModel myUpdatedTargetModel) {
    RegExp amountRegex = RegExp(r"\$\d{1,3}(?:,\d{3})*(?:\.\d{2})?");
    Match? match = amountRegex.firstMatch(myUpdatedTargetModel.basicicons!.icon13!);
    if (match != null) {
      String amountStr = match.group(0)!;
      amountStr = amountStr.replaceAll(",", "").replaceAll("\$", "");
      return int.tryParse(amountStr);
    }
    return null;
  }

  Future<TornTargetsImportResult> importTargetsFromTorn({
    int maxTargets = 500,
    void Function(int fetched)? onProgress,
  }) async {
    const int pageSize = 50;
    final int cappedMax = maxTargets.clamp(pageSize, 500).toInt();
    final List<TargetModel> fetchedTargets = [];

    int offset = 0;
    while (fetchedTargets.length < cappedMax) {
      final dynamic apiResponse = await ApiCallsV2.getUserTargetsList_v2(
        limit: pageSize,
        offset: offset,
        sort: enums.ApiSortAsc.asc,
      );

      if (apiResponse is ApiError) {
        return TornTargetsImportResult(
          success: false,
          imported: fetchedTargets.length,
          errorReason: apiResponse.errorReason,
        );
      }

      if (apiResponse is! PlayerListPage) {
        return TornTargetsImportResult(
          success: false,
          imported: fetchedTargets.length,
          errorReason: 'Unexpected response while fetching Torn targets.',
        );
      }

      if (apiResponse.players.isEmpty) {
        break;
      }

      final int now = DateTime.now().millisecondsSinceEpoch;
      for (var i = 0; i < apiResponse.players.length; i++) {
        final user = apiResponse.players[i];
        final mappedTarget = _mapPlayerListToTargetModel(
          user,
          now + fetchedTargets.length + i,
        );
        fetchedTargets.add(mappedTarget);
      }

      onProgress?.call(fetchedTargets.length);

      if (fetchedTargets.length >= cappedMax) {
        break;
      }

      if (apiResponse.rows < pageSize || !apiResponse.hasNext) {
        break;
      }

      offset += pageSize;
    }

    if (fetchedTargets.isEmpty) {
      return TornTargetsImportResult(
        success: false,
        imported: 0,
        errorReason: 'No targets returned by Torn.',
      );
    }

    // Merge fetched targets
    final Map<String, TargetModel> existingById = {
      for (final t in _targets)
        if (t.playerId != null) t.playerId.toString(): t,
    };

    final List<TargetModel> merged = [];
    for (final fetched in fetchedTargets) {
      final existing = existingById.remove(fetched.playerId?.toString());
      if (existing != null) {
        merged.add(_mergeTargetFromTorn(existing, fetched));
      } else {
        merged.add(fetched);
      }
    }

    // Keep local-only targets that are not in Torn
    merged.addAll(existingById.values);

    _targets = merged;
    sortTargets(currentSort ?? TargetSortType.nameAsc);

    if (_preferFFScouterOverEstimated) {
      final allIds = _targets.where((t) => t.playerId != null).map((t) => t.playerId!).toList();
      _ffScouterCache.ensureFresh(allIds).then((fetched) {
        if (fetched > 0) notifyListeners();
      });
    }

    return TornTargetsImportResult(
      success: true,
      imported: fetchedTargets.length,
      errorReason: null,
    );
  }

  /// Returns how many targets Torn reports without mutating local state.
  Future<int?> countTargetsInTorn({int maxTargets = 500}) async {
    const int pageSize = 50;
    final int cappedMax = maxTargets.clamp(pageSize, 500).toInt();
    int total = 0;
    int offset = 0;

    try {
      while (total < cappedMax) {
        final dynamic apiResponse = await ApiCallsV2.getUserTargetsList_v2(
          limit: pageSize,
          offset: offset,
          sort: enums.ApiSortAsc.asc,
        );

        if (apiResponse is ApiError) {
          return null;
        }

        if (apiResponse is! PlayerListPage) {
          return null;
        }

        if (apiResponse.players.isEmpty) {
          break;
        }

        total += apiResponse.players.length;

        if (total >= cappedMax || apiResponse.rows < pageSize || !apiResponse.hasNext) {
          break;
        }

        offset += pageSize;
      }

      return total;
    } catch (_) {
      return null;
    }
  }

  TargetModel _mapPlayerListToTargetModel(PlayerListEntry user, int timeAddedSeed) {
    final status = Status(
      description: user.status.description,
      details: user.status.details?.toString(),
      state: user.status.state,
      until: _coerceInt(user.status.until) ?? 0,
    );

    final lastAction = LastAction(
      status: user.lastAction.status,
      timestamp: user.lastAction.timestamp,
      relative: user.lastAction.relative,
    );

    final int factionId = user.factionId ?? 0;
    final faction = Faction(
      factionId: factionId,
      factionName: '',
      position: '',
      daysInFaction: null,
    );

    final job = Job(
      job: '',
      position: '',
      companyId: 0,
      companyName: '',
      companyType: 0,
    );

    final married = Married(
      spouseId: 0,
      spouseName: '',
      duration: 0,
    );

    final states = States(
      hospitalTimestamp: null,
      jailTimestamp: null,
    );

    final signupDate = DateTime.fromMillisecondsSinceEpoch(0);

    return TargetModel(
      respectGain: -1,
      fairFight: -1,
      userWonOrDefended: true,
      lastUpdated: DateTime.now(),
      hasFaction: factionId != 0,
      hospitalSort: status.state == 'Hospital' ? status.until ?? 0 : 0,
      timeAdded: timeAddedSeed,
      signup: signupDate,
      level: user.level,
      playerId: user.id,
      name: user.name,
      status: status,
      lastAction: lastAction,
      faction: faction,
      job: job,
      married: married,
      states: states,
      life: Life(current: 0, maximum: 0, increment: 0, interval: 0, ticktime: 0, fulltime: 0),
    );
  }

  TargetModel _mergeTargetFromTorn(TargetModel existing, TargetModel fetched) {
    existing
      ..level = fetched.level ?? existing.level
      ..name = fetched.name ?? existing.name
      ..status = fetched.status ?? existing.status
      ..lastAction = fetched.lastAction ?? existing.lastAction
      ..faction = fetched.faction ?? existing.faction
      ..hasFaction = fetched.hasFaction ?? existing.hasFaction
      ..hospitalSort = fetched.hospitalSort ?? existing.hospitalSort
      ..life = fetched.life ?? existing.life
      ..states = fetched.states ?? existing.states
      ..lastUpdated = DateTime.now();
    return existing;
  }

  int? _coerceInt(dynamic value) {
    if (value == null) return null;
    if (value is int) return value;
    if (value is double) return value.floor();
    if (value is String) return int.tryParse(value);
    return null;
  }

  // YATA SYNC
  Future<YataTargetsImportModel> getTargetsFromYata() async {
    try {
      final response = await http.get(
        Uri.parse('https://yata.yt/api/v1/targets/export/?key=${_u.alternativeYataKey}'),
        headers: <String, String>{
          'Content-Type': 'application/json; charset=UTF-8',
        },
      ).timeout(const Duration(seconds: 30));

      if (response.statusCode == 200) {
        return yataTargetsImportModelFromJson(response.body);
      } else {
        if (response.body.contains("Player not found")) {
          return YataTargetsImportModel()..errorPlayer = true;
        } else {
          return YataTargetsImportModel()
            ..errorConnection = true
            ..errorReason = response.statusCode.toString();
        }
      }
    } catch (e) {
      return YataTargetsImportModel()..errorConnection = true;
    }
  }

  Future<String> postTargetsToYata({
    required List<TargetsOnlyLocal> onlyLocal,
    required List<TargetsBothSides> bothSides,
  }) async {
    final modelOut = YataTargetsExportModel();
    modelOut.key = _u.alternativeYataKey;
    //modelOut.user = "Torn PDA $appVersion";

    final targets = <String?, YataExportTarget>{};
    for (final localTarget in onlyLocal) {
      // Max chars in Yata notes is 128
      if (localTarget.noteLocal!.length > 128) {
        localTarget.noteLocal = localTarget.noteLocal!.substring(0, 127);
      }
      final exportDetails = YataExportTarget()
        ..note = localTarget.noteLocal
        ..color = localTarget.colorLocal;
      targets.addAll({localTarget.id: exportDetails});
    }
    for (final bothSidesTarget in bothSides) {
      // Max chars in Yata notes is 128
      if (bothSidesTarget.noteLocal!.length > 128) {
        bothSidesTarget.noteLocal = bothSidesTarget.noteLocal!.substring(0, 127);
      }
      final exportDetails = YataExportTarget()
        ..note = bothSidesTarget.noteLocal
        ..color = bothSidesTarget.colorLocal;
      targets.addAll({bothSidesTarget.id: exportDetails});
    }
    modelOut.targets = targets;

    final bodyOut = yataTargetsExportModelToJson(modelOut);

    try {
      final response = await http
          .post(
            Uri.parse('https://yata.yt/api/v1/targets/import/'),
            headers: <String, String>{
              'Content-Type': 'application/json; charset=UTF-8',
            },
            body: bodyOut,
          )
          .timeout(const Duration(seconds: 15));

      if (response.statusCode == 200) {
        Map<String, dynamic> result = json.decode(response.body);
        var answer = result.values.first;
        if (answer.contains("No new targets added") || answer.contains("You added")) {
          answer += ". Any existing notes and colors have been exported and overwritten in YATA";
        }

        return answer;
      } else {
        //return "";
        return "Error: $e"; // Returns full error to player (in case YATA is down, etc.)
      }
    } catch (e) {
      //return "";
      return "Error: $e"; // Returns full error to player (in case YATA is down, etc.)
    }
  }

  int targetsSortHospitalTime(TargetModel myNewTargetModel) {
    if (myNewTargetModel.status!.state == "Hospital") {
      return myNewTargetModel.status!.until!;
    }
    return 0;
  }

  /// Check if a player ID is in the targets list
  bool isPlayerInTargets(String playerId) {
    return _targets.any((target) => target.playerId.toString() == playerId);
  }
}
