// Dart imports:
import 'dart:async';
import 'dart:collection';
import 'dart:convert';
import 'dart:developer';
import 'dart:io';

// Flutter imports:
import 'package:bot_toast/bot_toast.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:material_ui/material_ui.dart';

// Package imports:
// ignore: depend_on_referenced_packages
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:path_provider/path_provider.dart';
import 'package:synchronized/synchronized.dart';
import 'package:torn_pda/main.dart';

// Project imports:
import 'package:torn_pda/models/userscript_model.dart';
import 'package:torn_pda/torn-pda-native/stats/app_settings_daily.dart';
import 'package:torn_pda/utils/js_snippets/js_handlers.dart';
import 'package:torn_pda/utils/safe_file.dart';
import 'package:torn_pda/utils/script_storage.dart';
import 'package:torn_pda/utils/sembast_db.dart';
import 'package:torn_pda/utils/shared_prefs.dart';
import 'package:torn_pda/utils/webview_dialog_helper.dart';
import 'package:uuid/uuid.dart';
// import 'package:torn_pda/utils/userscript_examples.dart';

/// Reviewable entry for the bulk update dialog
class BulkUpdateReviewItem {
  BulkUpdateReviewItem({required this.script, this.remote, this.fetchError, this.newGrants = const []});

  final UserScriptModel script;
  final UserScriptModel? remote;
  final String? fetchError;

  // Grants declared by the remote version but not by the installed source
  final List<String> newGrants;

  bool selected = false;

  // Items with new grants can only be selected after the user has expanded them
  bool reviewed = false;
}

class UserScriptsProvider extends ChangeNotifier {
  final _initializationCompleter = Completer<void>();
  Future<void> get onInitialized => _initializationCompleter.future;

  final List<UserScriptModel> _userScriptList = <UserScriptModel>[];
  List<UserScriptModel> get userScriptList => _userScriptList;

  final Set<String> _hashMatchReported = {};

  // Safety lock to prevent overwriting data with empty lists if load fails
  bool _isSafeToSave = false;
  bool get isInSafeMode => !_isSafeToSave;

  List<UserScriptModel> exampleScripts = <UserScriptModel>[];

  bool _scriptsSectionNeverVisited = true;
  bool get scriptsFirstTime => _scriptsSectionNeverVisited;
  set changeScriptsFirstTime(bool value) {
    _scriptsSectionNeverVisited = value;
    Prefs().setUserScriptsSectionNeverVisited(value);
  }

  var _userScriptsEnabled = true;
  bool get userScriptsEnabled => _userScriptsEnabled;
  set setUserScriptsEnabled(bool enabled) {
    _userScriptsEnabled = enabled;
    Prefs().setUserScriptsEnabled(enabled);
    _saveUserScriptsToStorage();
    notifyListeners();
  }

  // Remote Config: scripts_early_http_allowed
  bool earlyHttpAllowedRC = true;

  var _userScriptsNotifyUpdates = true;
  bool get userScriptsNotifyUpdates => _userScriptsNotifyUpdates;
  set setUserScriptsNotifyUpdates(bool enabled) {
    _userScriptsNotifyUpdates = enabled;
    Prefs().setUserScriptsNotifyUpdates(enabled);
    notifyListeners();
  }

  var _scriptCatalogEnabled = true;
  bool get scriptCatalogEnabled => _scriptCatalogEnabled;
  set setScriptCatalogEnabled(bool enabled) {
    _scriptCatalogEnabled = enabled;
    Prefs().setScriptCatalogEnabled(enabled);
    notifyListeners();
  }

  // Sorting and searching
  var _sortOrder = UserScriptSort.name;
  UserScriptSort get sortOrder => _sortOrder;
  set setSortOrder(UserScriptSort value) {
    _sortOrder = value;
    Prefs().setUserScriptsSortOrder(value.name);
    _sort();
    notifyListeners();
  }

  var _updatesFirst = false;
  bool get updatesFirst => _updatesFirst;
  set setUpdatesFirst(bool value) {
    _updatesFirst = value;
    Prefs().setUserScriptsUpdatesFirst(value);
    _sort();
    notifyListeners();
  }

  var _searchInSource = false;
  bool get searchInSource => _searchInSource;
  set setSearchInSource(bool value) {
    _searchInSource = value;
    Prefs().setUserScriptsSearchInSource(value);
    notifyListeners();
  }

  var _warShortcutsEnabled = true;
  bool get warShortcutsEnabled => _warShortcutsEnabled;
  set setWarShortcutsEnabled(bool value) {
    _warShortcutsEnabled = value;
    Prefs().setUserScriptsWarShortcutsEnabled(value);
    notifyListeners();
  }

  // Bulk update banner
  Set<String> _bulkUpdateDismissedPairs = {};

  int get pendingUpdatesCount =>
      _userScriptList.where((s) => s.updateStatus == UserScriptUpdateStatus.updateAvailable).length;

  List<String> get _pendingUpdatePairs => _userScriptList
      .where((s) => s.updateStatus == UserScriptUpdateStatus.updateAvailable)
      .map((s) => "${s.name}|${s.version}")
      .toList();

  bool get showBulkUpdateBanner => _pendingUpdatePairs.any((p) => !_bulkUpdateDismissedPairs.contains(p));

  void dismissBulkUpdateBanner() {
    _bulkUpdateDismissedPairs = _pendingUpdatePairs.toSet();
    Prefs().setUserScriptsBulkUpdateDismissed(json.encode(_bulkUpdateDismissedPairs.toList()));
    notifyListeners();
  }

  // Called on manual update
  void resetBulkUpdateBannerDismiss() {
    if (_bulkUpdateDismissedPairs.isEmpty) return;
    _bulkUpdateDismissedPairs = {};
    Prefs().setUserScriptsBulkUpdateDismissed("");
    notifyListeners();
  }

  ScriptsBulkMode _bulkMode = ScriptsBulkMode.none;
  String _activeModeId = warModeId;
  List<UserScriptMode> _customModes = [];

  bool get isGlobalDisableActive => _bulkMode == ScriptsBulkMode.globalDisable;
  List<UserScriptMode> get customModes => _customModes;
  List<UserScriptMode> get allModes => [UserScriptMode.war, ..._customModes];

  UserScriptMode? get activeMode {
    if (_bulkMode != ScriptsBulkMode.scriptMode) return null;
    return allModes.where((m) => m.id == _activeModeId).firstOrNull;
  }

  // Old disable settings by script name, used after the scripts are loaded
  Map<String, bool>? _legacyGlobalDisableByName;

  int modeScriptCount(UserScriptMode mode) => _userScriptList.where((s) => s.alwaysActive || s.modes.contains(mode.id)).length;

  /// Whether a script runs right now, which depends on the active mode and not only on its own switch
  bool isActive(UserScriptModel script) {
    switch (_bulkMode) {
      case ScriptsBulkMode.none:
        return script.enabled;
      case ScriptsBulkMode.globalDisable:
        return false;
      case ScriptsBulkMode.scriptMode:
        return script.alwaysActive || script.modes.contains(_activeModeId);
    }
  }

  void toggleGlobalDisable() {
    _bulkMode = isGlobalDisableActive ? ScriptsBulkMode.none : ScriptsBulkMode.globalDisable;
    _saveBulkMode();
  }

  // Null leaves any mode
  void setMode(String? id) {
    final UserScriptMode? previous = activeMode;
    final UserScriptMode? mode = allModes.where((m) => m.id == id).firstOrNull;
    _bulkMode = mode == null ? ScriptsBulkMode.none : ScriptsBulkMode.scriptMode;
    if (mode != null) _activeModeId = mode.id;
    _saveBulkMode();

    final int count = _userScriptList.where(isActive).length;
    final String name = (mode ?? previous)?.name ?? "Scripts mode";
    final String text = mode == null
        ? "$name off"
        : count == 0
        ? "$name on, but no script is selected for it yet. Switch on the ones you want in the scripts section: they "
              "will stay selected every time you enter this mode"
        : "$name on: $count script${count == 1 ? "" : "s"} running";
    BotToast.showText(
      text: text,
      textStyle: const TextStyle(fontSize: 14, color: Colors.white),
      contentColor: (mode ?? previous)?.color ?? Colors.orange[800]!,
      duration: Duration(seconds: count == 0 && mode != null ? 6 : 3),
      contentPadding: const EdgeInsets.all(10),
    );
  }

  void _saveBulkMode() {
    Prefs().setUserScriptsBulkMode(bulkModeToPrefs(_bulkMode, _activeModeId));
    _reportScriptsOn();
    notifyListeners();
  }

  String? _lastScriptsOn;
  void _reportScriptsOn() {
    if (Platform.isWindows) return;
    final String value = AppSettingsDaily.countBucket(_userScriptsEnabled ? _userScriptList.where(isActive).length : 0);
    if (value == _lastScriptsOn) return;
    _lastScriptsOn = value;
    try {
      analytics?.setUserProperty(name: "scripts_on", value: value);
    } catch (_) {}
  }

  UserScriptMode addMode(String name) {
    final mode = UserScriptMode(id: const Uuid().v4(), name: name.trim());
    _customModes = [..._customModes, mode];
    _saveModes();
    return mode;
  }

  void renameMode(UserScriptMode mode, String name) {
    _customModes = [for (final m in _customModes) m.id == mode.id ? UserScriptMode(id: m.id, name: name.trim()) : m];
    _saveModes();
  }

  void deleteMode(UserScriptMode mode) {
    if (_activeModeId == mode.id && _bulkMode == ScriptsBulkMode.scriptMode) {
      _bulkMode = ScriptsBulkMode.none;
      _saveBulkMode();
    }
    _customModes = _customModes.where((m) => m.id != mode.id).toList();
    for (final script in _userScriptList) {
      script.modes.remove(mode.id);
    }
    _saveModes();
    _saveUserScriptsToStorage();
  }

  void _saveModes() {
    Prefs().setUserScriptsModes(getUserScriptModesAsJsonString());
    notifyListeners();
  }

  String getUserScriptModesAsJsonString() => userScriptModesToJson(_customModes);

  void changeUserScriptInActiveMode(UserScriptModel changedModel, bool included) {
    included ? changedModel.modes.add(_activeModeId) : changedModel.modes.remove(_activeModeId);
    notifyListeners();
    _saveUserScriptsToStorage();
  }

  void changeUserScriptAlwaysActive(UserScriptModel changedModel, bool alwaysActive) {
    changedModel.alwaysActive = alwaysActive;
    notifyListeners();
    _saveUserScriptsToStorage();
  }

  /// One time cleanup for installs that update while the old global disable was active
  /// TODO: remove after 3.17.0, worst case is someone has to re-enable their scripts after updating, if the user was using global disable at that point...
  Future<void> _migrateLegacyGlobalDisable() async {
    final legacy = _legacyGlobalDisableByName;
    _legacyGlobalDisableByName = null;
    if (legacy == null || legacy.isEmpty) return;

    int restored = 0;
    for (final script in _userScriptList) {
      final previous = legacy[script.name];
      if (previous != null && script.enabled != previous) {
        script.enabled = previous;
        restored++;
      }
    }

    _bulkMode = ScriptsBulkMode.globalDisable;
    await Prefs().setUserScriptsBulkMode(_bulkMode.name);

    final encodedString = "PDA_B64:${base64Encode(utf8.encode(json.encode(_userScriptList)))}";
    await Prefs().setUserScriptsList(encodedString);
    await Prefs().setUserScriptsGlobalDisableState("");

    log("📜 Restored $restored script switches from the legacy global disable state", name: "UserScriptsProvider");
  }

  List<String?> get defaultScriptUrls => UserScriptModel.exampleScriptURLs;

  UnmodifiableListView<UserScript> getHandlerSources({
    required String apiKey,
    required String tabUid,
    bool activeTabFocusEnabled = false,
  }) {
    final scriptList = <UserScript>[];
    if (_userScriptsEnabled) {
      scriptList.add(
        UserScript(
          groupName: "__TornPDA_TabContext__",
          injectionTime: UserScriptInjectionTime.AT_DOCUMENT_START,
          source: handler_tabContext(tabUid),
        ),
      );

      // Android: report document.hasFocus()=true when PDA knows this tab is active+visible (RC-gated)
      if (activeTabFocusEnabled) {
        scriptList.add(
          UserScript(
            groupName: "__TornPDA_ActiveTabFocus__",
            injectionTime: UserScriptInjectionTime.AT_DOCUMENT_START,
            source: handler_activeTabFocus(),
          ),
        );
      }

      // Add the main event to let other handlers that the platform is ready
      scriptList.add(
        UserScript(
          groupName: "__TornPDA_ReadyEvent__",
          injectionTime: UserScriptInjectionTime.AT_DOCUMENT_START,
          source: handler_flutterPlatformReady(early: earlyHttpAllowedRC),
        ),
      );

      // Add the userscript API first so that it's available to other scripts
      scriptList.add(
        UserScript(
          groupName: "__TornPDA_API__",
          injectionTime: UserScriptInjectionTime.AT_DOCUMENT_START,
          source: handler_pdaAPI(early: earlyHttpAllowedRC),
        ),
      );

      // Add GM Handlers (by Kwack)
      scriptList.add(
        UserScript(
          groupName: "__TornPDA_GM__",
          injectionTime: UserScriptInjectionTime.AT_DOCUMENT_START,
          source: handler_GM(),
        ),
      );

      // Add evaluateJavascript handler
      scriptList.add(
        UserScript(
          groupName: "__TornPDA_EvaluateJavascript__",
          injectionTime: UserScriptInjectionTime.AT_DOCUMENT_START,
          source: handler_evaluateJS(),
        ),
      );
    }
    return UnmodifiableListView<UserScript>(scriptList);
  }

  UnmodifiableListView<UserScript> getCondSources({
    required String url,
    required String pdaApiKey,
    required UserScriptTime time,
  }) {
    if (_userScriptsEnabled) {
      try {
        return UnmodifiableListView(
          _userScriptList.where((s) => isActive(s) && _injectsInto(s, url, time)).map((s) {
            // If the script is a custom API key script, we need to replace the API key
            final String apiKey = s.customApiKey.isNotEmpty ? s.customApiKey : pdaApiKey;
            return UserScript(
              groupName: s.storageId,
              injectionTime: UserScriptInjectionTime.AT_DOCUMENT_START,
              source: time == UserScriptTime.start
                  ? s.startSource(apiKey)
                  : wrapSource(s.adaptedBody(apiKey), s.storageId),
            );
          }).toList(),
        );
      } catch (e, trace) {
        if (!Platform.isWindows) {
          FirebaseCrashlytics.instance.log("PDA error at userscripts getCondSources. Error: $e");
        }
        if (!Platform.isWindows) FirebaseCrashlytics.instance.recordError(e, trace);
        logToUser("PDA error at userscripts getCondSources. Error: $e");
      }
    }
    return UnmodifiableListView(const <UserScript>[]);
  }

  List<UserScriptModel> getActiveScriptsForUrl(String url) {
    if (!_userScriptsEnabled) return [];
    return _userScriptList.where((s) => isActive(s) && s.matchesTarget(url)).toList();
  }

  List<String> getScriptsToRemove({required String url, required Iterable<String> registered}) {
    if (!_userScriptsEnabled) return const <String>[];
    return staleScriptGroups(registered, _userScriptList.where(isActive), url);
  }

  bool _injectsInto(UserScriptModel s, String url, UserScriptTime time) {
    final pattern = s.matchingPattern(url, time);
    if (pattern == null) return false;
    if (pattern.contains('#') && _hashMatchReported.add(s.storageId)) {
      analytics?.logEvent(
        name: "userscript_match_hash",
        parameters: {
          "pattern": _anonymous(pattern),
          "origin": s.isExample ? "example" : "installed",
        },
      ).catchError((_) {});
    }
    return true;
  }

  // No player or item ids in Analytics
  String _anonymous(String pattern) {
    final clean = pattern.replaceAll(RegExp(r'\d{3,}'), 'N');
    return clean.length > 100 ? clean.substring(0, 100) : clean;
  }

  void addUserScriptByModel(UserScriptModel model) {
    if (_addScript(_userScriptList, model, "addUserScriptByModel", stampInstall: true)) {
      _sort();
      _saveUserScriptsToStorage();
      notifyListeners();
    }
  }

  Future<void> addUserScript(
    String name,
    UserScriptTime time,
    String source, {
    bool enabled = true,
    String version = "0.0.0",
    bool manuallyEdited = false,
    String? url,
    UserScriptUpdateStatus updateStatus = UserScriptUpdateStatus.noRemote,
    bool isExample = false,
    List<String>? matches,
    String? customApiKey,
    bool? customApiKeyCandidate,
  }) async {
    final newScript = UserScriptModel(
      name: name,
      time: time,
      source: source,
      enabled: enabled,
      version: version,
      manuallyEdited: manuallyEdited,
      matches: matches ?? UserScriptModel.tryGetMatches(source),
      updateStatus: updateStatus,
      url: url,
      isExample: isExample,
      customApiKey: customApiKey ?? "",
      customApiKeyCandidate: customApiKeyCandidate ?? false,
    );

    if (_addScript(_userScriptList, newScript, "addUserScript", stampInstall: true)) {
      _sort();
      await _saveUserScriptsToStorage();
      notifyListeners();
    }
  }

  /// Returns a bool indicating if the header could be parsed
  bool updateUserScript({
    required UserScriptModel editedModel,
    required String name,
    required UserScriptTime time,
    required String source,
    required bool manuallyEdited,
    required bool isFromRemote,
    required String? customApiKey,
    required bool? customApiKeyCandidate,
  }) {
    List<String>? matches;
    bool couldParseHeader = true;
    try {
      matches = UserScriptModel.tryGetMatches(source);
    } catch (e) {
      matches ??= const ["*"];
    }

    userScriptList
        .firstWhere((script) => script.name == editedModel.name)
        .update(
          name: name,
          time: time,
          source: source,
          manuallyEdited: manuallyEdited,
          customApiKey: customApiKey ?? "",
          customApiKeyCandidate: customApiKeyCandidate ?? false,
          matches: matches,
          updateStatus: () {
            // If the script comes from remote
            if (isFromRemote) return UserScriptUpdateStatus.upToDate;
            // If the previous status was noRemote, keep it
            if (editedModel.updateStatus == UserScriptUpdateStatus.noRemote) return UserScriptUpdateStatus.noRemote;
            // If previous status was upToDate and the script has NOT been edited, keep as upToDate
            // so that it doesn't show as localModified when we just load an API key, for example,
            // or just open/close the script without editing it at all
            if (editedModel.updateStatus == UserScriptUpdateStatus.upToDate && !manuallyEdited) {
              return UserScriptUpdateStatus.upToDate;
            }
            // Otherwise... localModified
            return UserScriptUpdateStatus.localModified;
          }(),
        );
    _sort();
    notifyListeners();
    _saveUserScriptsToStorage();
    return couldParseHeader;
  }

  void removeUserScript(UserScriptModel removedModel) {
    _userScriptList.remove(removedModel);
    unawaited(ScriptStorage.deleteNamespace(removedModel.storageId));
    notifyListeners();
    _saveUserScriptsToStorage();
  }

  void changeUserScriptEnabled(UserScriptModel changedModel, bool enabled) {
    for (final script in userScriptList) {
      if (script == changedModel) {
        script.enabled = enabled;
        break;
      }
    }
    notifyListeners();
    _saveUserScriptsToStorage();
  }

  void wipe() {
    _userScriptList.clear();
    unawaited(ScriptStorage.deleteAll());
    notifyListeners();
    _saveUserScriptsToStorage();
  }

  // Drop PDA_storage namespaces of scripts no longer installed (orphans from crashes/uninstalls)
  void _gcScriptStorage() => unawaited(ScriptStorage.gc({for (final s in _userScriptList) s.storageId}));

  /// [defaultToDisabled] makes all scripts inactive, if we can trust them 100% because they come from a shared backup
  Future<void> restoreScriptsFromServerSave({
    required bool overwrite,
    required String scriptsList,
    bool defaultToDisabled = false,
    String? modesList,
  }) async {
    // If we are restoring from a backup, we assume the data is valid and we can exit Safe Mode
    _isSafeToSave = true;

    if (overwrite) {
      _userScriptList.clear();
      final List<dynamic> decoded = json.decode(scriptsList);

      // Old backups keep the local modes
      if (modesList != null) {
        _customModes = userScriptModesFromJson(modesList);
        await Prefs().setUserScriptsModes(getUserScriptModesAsJsonString());
        if (_bulkMode == ScriptsBulkMode.scriptMode && activeMode == null) {
          _bulkMode = ScriptsBulkMode.none;
          _saveBulkMode();
        }
      }

      for (final dec in decoded) {
        try {
          // Create and add the model
          final scriptModel = UserScriptModel.fromJson(dec);
          _addScript(_userScriptList, scriptModel, "restoreScriptsFromServerSave-overwrite");
        } catch (e, trace) {
          // Log if a single script in the backup is corrupt, but continue
          if (!Platform.isWindows) {
            FirebaseCrashlytics.instance.log("PDA error parsing server script on overwrite. Error: $e.");
          }
          if (!Platform.isWindows) FirebaseCrashlytics.instance.recordError(e, trace);
          logToUser("PDA error at parsing server script. Error: $e");
        }
      }

      if (defaultToDisabled) {
        _userScriptList.forEach(disableRestoredScript);
      }
    } else {
      // We add the scripts that don't already exist
      final decoded = json.decode(scriptsList);

      for (final dec in decoded) {
        try {
          final decodedModel = UserScriptModel.fromJson(dec);

          // Check if the script with the same name already exists in the list
          final bool scriptExists = _userScriptList.any(
            (script) => script.name.toLowerCase() == decodedModel.name.toLowerCase(),
          );

          if (scriptExists) continue;

          final newScriptModel = UserScriptModel(
            name: decodedModel.name,
            time: decodedModel.time,
            source: decodedModel.source,
            enabled: defaultToDisabled ? false : decodedModel.enabled,
            version: decodedModel.version,
            manuallyEdited: decodedModel.manuallyEdited,
            isExample: decodedModel.isExample,
            updateStatus: decodedModel.updateStatus,
            url: decodedModel.url,
            matches: decodedModel.matches,
            // Custom API key fields are already part of fromJson, but explicitly listing them is fine.
            customApiKey: decodedModel.customApiKey,
            customApiKeyCandidate: decodedModel.customApiKeyCandidate,
          );

          _addScript(_userScriptList, newScriptModel, "restoreScriptsFromServerSave-merge");
        } catch (e, trace) {
          if (!Platform.isWindows) {
            FirebaseCrashlytics.instance.log("PDA error at adding server userscript. Error: $e. Stack: $trace");
          }
          if (!Platform.isWindows) FirebaseCrashlytics.instance.recordError(e, trace);
          logToUser("PDA error at adding server userscript. Error: $e. Stack: $trace");
        }
      }
    }

    // Perform final operations once, after the list has been fully manipulated
    _sort();
    await _saveUserScriptsToStorage();
    notifyListeners();
  }

  Future<void> showSafeModeWarning() async {
    if (navigatorKey.currentContext != null) {
      await showWebviewDialog(
        barrierDismissible: !Platform.isIOS,
        context: navigatorKey.currentContext!,
        builder: (context) => AlertDialog(
          title: const Text("⚠️ Error restoring scripts"),
          content: const Text(
            "There was a problem loading your scripts. To protect your data, changes will not be saved.\n\n"
            "If this problem persists, you can reset your scripts to fix it (warning: this will delete all your scripts) or try importing a backup from Settings.",
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              style: TextButton.styleFrom(foregroundColor: Colors.green),
              child: const Text("Understood"),
            ),
            TextButton(
              onPressed: () {
                Navigator.of(context).pop();
                _forceResetScripts();
              },
              style: TextButton.styleFrom(foregroundColor: Colors.red),
              child: const Text("Reset Scripts"),
            ),
          ],
        ),
      );
    } else {
      // Fallback if context is not available (unlikely)
      BotToast.showNotification(
        title: (_) => const Text(
          "⚠️ Error restoring scripts",
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
        subtitle: (_) => const Text(
          "There was a problem loading your scripts. To protect your data, changes will not be saved.\nPlease restart the app.",
          style: TextStyle(color: Colors.white),
        ),
        backgroundColor: Colors.orange[900],
        duration: const Duration(seconds: 8),
        leading: (_) => const Icon(Icons.warning_amber_rounded, color: Colors.white, size: 32),
      );
    }
  }

  void _showScriptsLost() {
    final context = navigatorKey.currentContext;
    if (context == null) return;
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text("Scripts lost"),
        content: const Text(
          "Your scripts could not be recovered. This can happen if the phone turns off while saving.\n\n"
          "Add them again, or import a local or cloud backup from Settings if you have one.",
        ),
        actions: [TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text("OK"))],
      ),
    );
  }

  Future<void> _forceResetScripts() async {
    _userScriptList.clear();
    _isSafeToSave = true;
    await addDefaultScripts();
    BotToast.showText(text: "Scripts have been reset to defaults");
  }

  /// Save userscripts list with proper encoding
  Future<void> _saveUserScriptsToStorage() async {
    if (!_initializationCompleter.isCompleted) {
      log("📜❌ Rejected userscripts save", name: "UserScriptsProvider");
      return;
    }

    // SAFETY LOCK: Prevent saving if we haven't successfully loaded scripts at least once
    if (!_isSafeToSave) {
      log("🛑 SAFE LOCK: app was not initialized correctly.", name: "UserScriptsProvider");
      showSafeModeWarning();
      return;
    }

    try {
      _checkForCustomApiKeyCandidates();
      final saveString = json.encode(_userScriptList);

      // 1. Save to backup JSON (not awaited...)
      _writeBackupFile(saveString);

      // 2. Save to Prefs
      // Encode to Base64 with prefix to prevent character encoding issues
      final encodedString = "PDA_B64:${base64Encode(utf8.encode(saveString))}";
      await Prefs().setUserScriptsList(encodedString);
      _reportScriptsOn();
    } catch (e, trace) {
      if (!Platform.isWindows) {
        FirebaseCrashlytics.instance.log("PDA error saving userscripts. Error: $e");
        FirebaseCrashlytics.instance.recordError(e, trace);
      }
      logToUser("PDA error saving userscripts. Error: $e");
    }
  }

  /// Load userscripts list with automatic format detection
  Future<String?> _loadUserScriptsFromStorage() async {
    String? savedScripts = await Prefs().getUserScriptsList();
    if (savedScripts == null) return null;

    if (savedScripts.startsWith("PDA_B64:")) {
      try {
        // New format found: Base64 encoded
        final base64Data = savedScripts.substring(8); // Remove "PDA_B64:" prefix
        final decodedBytes = base64Decode(base64Data);
        final decodedString = utf8.decode(decodedBytes);
        log("📜 UserScripts loaded from new Base64 format", name: "UserScriptsProvider");
        return decodedString;
      } catch (e, trace) {
        if (!Platform.isWindows) {
          FirebaseCrashlytics.instance.log("UserScriptsProvider: error decoding Base64 userscripts. Error: $e");
        }
        if (!Platform.isWindows) FirebaseCrashlytics.instance.recordError(e, trace);
        logToUser("PDA error decoding Base64 userscripts. Error: $e");
        return null;
      }
    } else {
      // Old format: direct JSON string
      log("📜 UserScripts loaded from legacy format", name: "UserScriptsProvider");
      return savedScripts;
    }
  }

  /// Get userscripts as JSON string for external use (backups, etc.)
  Future<String?> getUserScriptsAsJsonString() async {
    return await _loadUserScriptsFromStorage();
  }

  Future<File> _getBackupFile() async {
    final directory = await getApplicationDocumentsDirectory();
    final backupDir = Directory('${directory.path}/backup');
    if (!await backupDir.exists()) {
      await backupDir.create(recursive: true);
    }
    return File('${backupDir.path}/userscripts_backup.json');
  }

  final Lock _backupLock = Lock();

  Future<void> _writeBackupFile(String jsonString) async {
    try {
      final file = await _getBackupFile();
      await _backupLock.synchronized(() => writeFileSafely(file, utf8.encode(jsonString)));
    } catch (e, trace) {
      log("📜❌ Error writing backup file: $e", name: "UserScriptsProvider");
      if (!Platform.isWindows) {
        FirebaseCrashlytics.instance.log("UserScriptsProvider: PDA error writing backup file. Error: $e");
        FirebaseCrashlytics.instance.recordError(e, trace);
      }
    }
  }

  Future<String?> _readBackupFile() async {
    try {
      final file = await _getBackupFile();
      if (await file.exists() && !await isDamagedJsonFile(file)) {
        final saved = await file.readAsString();
        json.decode(saved);
        return saved;
      }
    } catch (e, trace) {
      log("📜❌ Error reading backup file: $e", name: "UserScriptsProvider");
      if (!Platform.isWindows) {
        FirebaseCrashlytics.instance.log("PDA error reading backup file. Error: $e");
        FirebaseCrashlytics.instance.recordError(e, trace);
      }
    }
    return null;
  }

  int _compareByName(UserScriptModel a, UserScriptModel b) => a.name.toLowerCase().compareTo(b.name.toLowerCase());

  int _compareByDate(UserScriptModel a, UserScriptModel b) {
    // Scripts installed before installedAt have a 0 and are sorted alphabetically
    if (a.installedAt == b.installedAt) return _compareByName(a, b);
    if (a.installedAt == 0) return 1;
    if (b.installedAt == 0) return -1;
    return b.installedAt.compareTo(a.installedAt);
  }

  void _sort() {
    final base = _sortOrder == UserScriptSort.dateNewest ? _compareByDate : _compareByName;
    _userScriptList.sort((a, b) {
      if (_updatesFirst) {
        final aPending = a.updateStatus == UserScriptUpdateStatus.updateAvailable;
        final bPending = b.updateStatus == UserScriptUpdateStatus.updateAvailable;
        if (aPending != bPending) return aPending ? -1 : 1;
      }
      return base(a, b);
    });
  }

  bool _addScript(
    List<UserScriptModel> targetList,
    UserScriptModel script,
    String context, {
    bool stampInstall = false,
  }) {
    try {
      final String scriptName = script.name.toLowerCase();
      if (targetList.any((existingScript) => existingScript.name.toLowerCase() == scriptName)) {
        log(
          "📜 Script '${script.name}' already exists in list, skipping (context: $context)",
          name: "UserScriptsProvider",
        );
        return false;
      }

      // Only fresh installs get a date; loads, imports and restores keep whatever they carried
      if (stampInstall && script.installedAt == 0) {
        script.installedAt = DateTime.now().millisecondsSinceEpoch;
      }

      targetList.add(script);
      return true;
    } catch (e, trace) {
      final errorMessage = "Error adding userscript '${script.name}' in context: $context. Error: $e";
      log("📜 ERROR: $errorMessage", name: "UserScriptsProvider");

      if (!Platform.isWindows) {
        FirebaseCrashlytics.instance.log("UserScriptsProvider: error at _addScript. $errorMessage");
        FirebaseCrashlytics.instance.recordError(e, trace, reason: "UserScript add failure in $context");
      }

      BotToast.showText(
        text: "Error adding script: ${script.name}",
        textStyle: const TextStyle(fontSize: 14, color: Colors.white),
        contentColor: Colors.red[800]!,
        duration: const Duration(seconds: 4),
      );

      return false;
    }
  }

  Future<void> loadPreferencesAndScripts() async {
    _scriptsSectionNeverVisited = await Prefs().getUserScriptsSectionNeverVisited();
    _userScriptsEnabled = await Prefs().getUserScriptsEnabled();
    _userScriptsNotifyUpdates = await Prefs().getUserScriptsNotifyUpdates();
    _scriptCatalogEnabled = await Prefs().getScriptCatalogEnabled();
    final savedSort = await Prefs().getUserScriptsSortOrder();
    _sortOrder = UserScriptSort.values.firstWhere((s) => s.name == savedSort, orElse: () => UserScriptSort.name);
    _updatesFirst = await Prefs().getUserScriptsUpdatesFirst();
    _searchInSource = await Prefs().getUserScriptsSearchInSource();
    _warShortcutsEnabled = await Prefs().getUserScriptsWarShortcutsEnabled();
    try {
      final dismissed = await Prefs().getUserScriptsBulkUpdateDismissed();
      if (dismissed.isNotEmpty) {
        _bulkUpdateDismissedPairs = (json.decode(dismissed) as List).cast<String>().toSet();
      }
    } catch (_) {
      _bulkUpdateDismissedPairs = {};
    }
    _isSafeToSave = false; // Reset safety lock

    _customModes = userScriptModesFromJson(await Prefs().getUserScriptsModes());

    // Active bulk mode (global disable or war mode)
    final saved = bulkModeFromPrefs(await Prefs().getUserScriptsBulkMode());
    _bulkMode = saved.mode;
    if (saved.modeId != null) {
      _activeModeId = saved.modeId!;
      if (!allModes.any((m) => m.id == _activeModeId)) _bulkMode = ScriptsBulkMode.none;
    }

    // Installs coming from the version where global disable really turned every script off:
    // the switches have to be put back, which needs the list loaded
    final legacyState = await Prefs().getUserScriptsGlobalDisableState();
    if (legacyState != null && legacyState.isNotEmpty) {
      try {
        final Map<String, dynamic> decodedMap = json.decode(legacyState);
        _legacyGlobalDisableByName = decodedMap.map((key, value) => MapEntry(key, value as bool));
      } catch (e) {
        log("Error loading legacy global disable state: $e", name: "UserScriptsProvider");
        _legacyGlobalDisableByName = null;
        Prefs().setUserScriptsGlobalDisableState("");
      }
    }

    // 1. Always try to load existing scripts first (regardless of app version)
    // 2. Only check if it's "first time" if no scripts exist

    try {
      final canOpenPrefs = await PrefsDatabase.canOpen();
      final repair = await PrefsDatabase.getString(PrefsDatabase.repairKey, '');
      // Restored prefs may be older
      final preferBackup = repair == 'restored' && await _readBackupFile() != null;
      if (repair.isNotEmpty && !preferBackup) await PrefsDatabase.remove(PrefsDatabase.repairKey);

      // If scripts exist, load them regardless of app update status
      String? savedScripts;
      const int maxRetries = 5;

      for (int attempt = 1; attempt <= maxRetries && !preferBackup; attempt++) {
        savedScripts = await _loadUserScriptsFromStorage();
        if (savedScripts != null) {
          if (attempt > 1) {
            log("📜 Load succeeded on attempt $attempt", name: "UserScriptsProvider");
          }
          break;
        }

        if (attempt < maxRetries) {
          await Future.delayed(const Duration(milliseconds: 500));
        } else {
          log("📜 Load failed after $maxRetries attempts", name: "UserScriptsProvider");
        }
      }

      // If we found saved scripts, decode and load them
      if (savedScripts != null) {
        final List<UserScriptModel> tempList = <UserScriptModel>[];
        final decoded = json.decode(savedScripts);
        if (decoded is List) {
          for (final dec in decoded) {
            final decodedModel = UserScriptModel.fromJson(dec);
            _addScript(tempList, decodedModel, "loadPreferencesAndScripts-existing");
          }
        }

        // Apply loaded scripts
        _userScriptList.clear();
        _userScriptList.addAll(tempList);
        await _migrateLegacyGlobalDisable();
        _sort();
        _checkForCustomApiKeyCandidates();
        _isSafeToSave = true;
        notifyListeners();
        _gcScriptStorage();

        // IMPORTANT: we create a backup immediately after successful load
        // (If Prefs fails in the next run, we already have a backup)
        _writeBackupFile(json.encode(_userScriptList));

        log("📜 Successfully loaded ${_userScriptList.length} existing scripts", name: "UserScriptsProvider");
        return;
      }

      // ATTEMPT RECOVERY FROM SHADOW BACKUP
      // We check backup BEFORE checking for "first run", because if SharedPreferences are lost
      // but Backup exists, we want to restore, regardless of app update status.
      log("📜 SharedPreferences empty. Attempting Shadow Backup recovery...", name: "UserScriptsProvider");
      final backupJson = await _readBackupFile();
      if (backupJson != null) {
        final List<UserScriptModel> tempList = <UserScriptModel>[];
        final decoded = json.decode(backupJson);
        if (decoded is List) {
          for (final dec in decoded) {
            final decodedModel = UserScriptModel.fromJson(dec);
            _addScript(tempList, decodedModel, "loadPreferencesAndScripts-backup");
          }
        }

        _userScriptList.clear();
        _userScriptList.addAll(tempList);
        await _migrateLegacyGlobalDisable();
        _sort();
        _checkForCustomApiKeyCandidates();
        _isSafeToSave = true;
        notifyListeners();
        _gcScriptStorage();

        // Repair Prefs immediately
        final saveString = json.encode(_userScriptList);
        final encodedString = "PDA_B64:${base64Encode(utf8.encode(saveString))}";
        await Prefs().setUserScriptsList(encodedString);
        if (preferBackup) await PrefsDatabase.remove(PrefsDatabase.repairKey);

        log("📜 RECOVERED from Shadow Backup! (${_userScriptList.length} scripts)", name: "UserScriptsProvider");
        BotToast.showText(text: "Scripts were recovered from backup after unsuccessful DB load!");
        return;
      }

      // Check if it's the first run based on app update status
      // Scripts == null and app never updated -> should be first run
      if (appIsFirstRun) {
        log("📜 First app run detected (and no backup found), loading default scripts", name: "UserScriptsProvider");
        // NOTE: this will probably get a rejected save (and a log message) as the completer is not completed,
        // but it's fine (and it will keep happening) for several app starts while scripts are untouched)
        // since we have no custom scripts yet and any user action (a save, deletion, etc.)
        // will save them eventually

        // We mark it as safe to save because we are initializing a fresh state
        // so we are not overwriting any previous user data
        _isSafeToSave = true;

        await addDefaultScripts();
        notifyListeners();
        return;
      }

      // If the user never visited the section, it's valid that scripts are null.
      if (_scriptsSectionNeverVisited) {
        log("📜 User never visited scripts section, initializing empty list", name: "UserScriptsProvider");
        _isSafeToSave = true;
        notifyListeners();
        return;
      }

      final backupFile = await _getBackupFile();
      if (canOpenPrefs && !await backupFile.exists()) {
        log("📜 Scripts were never saved, loading the default ones", name: "UserScriptsProvider");
        _isSafeToSave = true;
        await addDefaultScripts();
        notifyListeners();
        return;
      }

      if (canOpenPrefs && await isDamagedJsonFile(backupFile)) {
        log("📜 Scripts are gone and the backup is damaged", name: "UserScriptsProvider");
        await Prefs().setUserScriptsList("PDA_B64:${base64Encode(utf8.encode("[]"))}");
        _writeBackupFile("[]");
        _isSafeToSave = true;
        notifyListeners();
        if (!Platform.isWindows) {
          FirebaseCrashlytics.instance.recordError("Userscripts lost, starting empty", StackTrace.current);
        }
        _showScriptsLost();
        return;
      }

      // This should not happen take place and we should not load defaults
      // just in case the user can recover them by resetting the app
      throw Exception("PDA error in loadPreferencesAndScripts. Scripts are null after app update.");
    } catch (e, trace) {
      if (!Platform.isWindows) {
        FirebaseCrashlytics.instance.log("UserScriptsProvider: error in loadPreferencesAndScripts. Error: $e");
        FirebaseCrashlytics.instance.recordError(e, trace);
      }

      if (navigatorKey.currentContext != null) {
        showDialog(
          context: navigatorKey.currentContext!,
          builder: (context) => AlertDialog(
            title: const Text("Issue Loading Scripts"),
            content: const Text(
              "We encountered a problem loading your user scripts. To protect your data, please restart the app so that we can try again.\n\n"
              "If this happens repeatedly, please go to 'Settings > Advanced Browser Settings > Manage Scripts' to reset them, "
              "or alternatively import a local or cloud backup if you have one.",
            ),
            actions: [TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text("OK"))],
          ),
        );
      } else {
        BotToast.showText(
          text:
              "⚠️"
              "\n\nThere was a problem retrieving userscripts: $e"
              "\n\nConsider restarting the app to ensure that no data is lost!",
          textStyle: const TextStyle(fontSize: 14, color: Colors.white),
          contentColor: Colors.orange.shade800,
          duration: const Duration(seconds: 8),
        );
      }
    } finally {
      // We complete the init after 2 seconds:
      // - Any tries to save the scripts before initialisation completes are ignored immediately
      // - Checks for updates can proceed will wait for the completer and then proceed
      Future.delayed(const Duration(seconds: 2)).then((_) {
        if (!_initializationCompleter.isCompleted) {
          _initializationCompleter.complete();
        }
        _reportScriptsOn();
      });
    }
  }

  /// Flag scripts that are candidates for custom API keys
  void _checkForCustomApiKeyCandidates() {
    try {
      for (final script in _userScriptList) {
        if (script.source.contains(apiKeyPlaceholder)) {
          script.customApiKeyCandidate = true;
        } else {
          script.customApiKeyCandidate = false;
        }
      }
    } catch (e, trace) {
      if (!Platform.isWindows) {
        FirebaseCrashlytics.instance.log("PDA error at checking custom API key candidates. Error: $e. Stack: $trace");
      }
      if (!Platform.isWindows) FirebaseCrashlytics.instance.recordError(e, trace);
      logToUser("PDA error at checking custom API key candidates. Error: $e. Stack: $trace");
    }
  }

  Future<int> checkForUpdates() async {
    // Wait until provider is initialized (+ a couple of seconds)
    await onInitialized;

    // If no scripts exist, don't execute
    if (_userScriptList.isEmpty) return 0;

    // Filter scripts that need checking
    final scriptsToCheck = _userScriptList
        .where(
          (s) =>
              s.updateStatus != UserScriptUpdateStatus.localModified &&
              s.updateStatus != UserScriptUpdateStatus.noRemote &&
              s.url != null,
        )
        .toList();

    // If no scripts need checking, return
    if (scriptsToCheck.isEmpty) return 0;

    int updates = 0;
    bool hasChanges = false;

    // Update process
    try {
      await Future.wait<void>(
        scriptsToCheck.map((s) {
          s.updateStatus = UserScriptUpdateStatus.updating;
          // Notify listeners of the change to show updating, but **do not save this to shared prefs**
          notifyListeners();

          return s
              .checkUpdateStatus()
              .then((updateStatus) {
                if (updateStatus == UserScriptUpdateStatus.updateAvailable) updates++;

                if (s.updateStatus != updateStatus) {
                  s.updateStatus = updateStatus;
                  hasChanges = true;
                }
                // Notify listeners of the change after every row
                notifyListeners();
              })
              .catchError((e) {
                log("$e", name: "UserScriptsProvider");
                if (s.updateStatus != UserScriptUpdateStatus.error) {
                  s.updateStatus = UserScriptUpdateStatus.error;
                  hasChanges = true;
                }
                // Notify listeners of the change after every row
                notifyListeners();
              });
        }),
      );

      // Only save if we have actual changes and at the end of all updates
      // so that we don't save the "updating" status
      if (hasChanges) {
        // The pending updates might have to float to the top
        _sort();
        notifyListeners();
        await _saveUserScriptsToStorage();
      }
    } catch (e, trace) {
      // Log the error but don't save corrupted state
      if (!Platform.isWindows) {
        FirebaseCrashlytics.instance.log("SCRIPTS PROVIDER: error during checkForUpdates. Error: $e. Stack: $trace");
        FirebaseCrashlytics.instance.recordError(e, trace);
      }
      logToUser("SCRIPTS PROVIDER: error during script updates. Error: $e");
      // Reset any scripts that might be stuck in "updating" state
      for (final script in scriptsToCheck) {
        if (script.updateStatus == UserScriptUpdateStatus.updating) {
          script.updateStatus = UserScriptUpdateStatus.error;
        }
      }
      notifyListeners();
    }

    return updates;
  }

  /// Fetches the remote source of every script
  Future<List<BulkUpdateReviewItem>> fetchBulkUpdateItems() async {
    final candidates = _userScriptList
        .where((s) => s.updateStatus == UserScriptUpdateStatus.updateAvailable && s.url != null)
        .toList();

    final items = <BulkUpdateReviewItem>[];
    bool statusChanged = false;

    await Future.wait(
      candidates.map((script) async {
        try {
          final result = await UserScriptModel.fromURL(script.url!, isExample: script.isExample);
          if (!result.success || result.model == null) {
            items.add(BulkUpdateReviewItem(script: script, fetchError: result.message));
            return;
          }
          final remote = result.model!;
          if (!UserScriptModel.isNewerVersion(remote.version, script.version)) {
            script.updateStatus = UserScriptUpdateStatus.upToDate;
            statusChanged = true;
            return;
          }
          items.add(BulkUpdateReviewItem(script: script, remote: remote, newGrants: _newGrants(script, remote)));
        } catch (e) {
          items.add(BulkUpdateReviewItem(script: script, fetchError: "$e"));
        }
      }),
    );

    // Preselect only updates that don't ask for new permissions
    for (final item in items) {
      item.selected = item.remote != null && item.newGrants.isEmpty;
    }

    if (statusChanged) {
      notifyListeners();
      await _saveUserScriptsToStorage();
    }

    items.sort((a, b) => a.script.name.toLowerCase().compareTo(b.script.name.toLowerCase()));
    return items;
  }

  List<String> _newGrants(UserScriptModel script, UserScriptModel remote) {
    List<String> current;
    try {
      current = UserScriptModel.parseHeader(script.source)["grants"];
    } catch (_) {
      current = script.grants;
    }
    bool relevant(String g) => g.trim().isNotEmpty && g.trim() != "none";
    final currentSet = current.where(relevant).map((g) => g.trim()).toSet();
    return remote.grants.where(relevant).map((g) => g.trim()).where((g) => !currentSet.contains(g)).toList();
  }

  /// Applies the selected updates
  Future<({int updated, int failed})> applyBulkUpdates(List<BulkUpdateReviewItem> items) async {
    int updated = 0;
    int failed = 0;

    for (final item in items) {
      final remote = item.remote;
      if (remote == null) {
        failed++;
        continue;
      }
      try {
        final script = _userScriptList.firstWhere((s) => s.name == item.script.name);
        // If the remote renamed the script to a name that already exists, keep the old name
        final bool nameCollision = _userScriptList.any(
          (s) => !identical(s, script) && s.name.toLowerCase() == remote.name.toLowerCase(),
        );
        script.update(
          name: nameCollision ? script.name : remote.name,
          time: remote.time,
          source: remote.source,
          manuallyEdited: false,
          matches: UserScriptModel.tryGetMatches(remote.source),
          customApiKey: script.customApiKey,
          customApiKeyCandidate: remote.source.contains(apiKeyPlaceholder),
          updateStatus: UserScriptUpdateStatus.upToDate,
        );
        script.grants = remote.grants;
        script.requires = remote.requires;
        updated++;
      } catch (e) {
        failed++;
        log("Bulk update failed for ${item.script.name}: $e", name: "UserScriptsProvider");
      }
    }

    if (updated > 0) {
      _sort();
      await _saveUserScriptsToStorage();
    }
    notifyListeners();
    return (updated: updated, failed: failed);
  }

  Future<({int added, int failed, int removed})> addDefaultScripts({bool overwriteExisting = false}) async {
    int added = 0;
    int failed = 0;
    int removed = 0;

    if (overwriteExisting) {
      final originalCount = _userScriptList.length;
      _userScriptList.removeWhere((s) => s.isExample);
      removed = originalCount - _userScriptList.length;
    }

    final existingScriptNames = _userScriptList.map((s) => s.name.toLowerCase()).toSet();

    for (final url in defaultScriptUrls) {
      if (url == null) continue;

      final response = await UserScriptModel.fromURL(url, isExample: true);

      if (response.success && response.model != null) {
        if (!existingScriptNames.contains(response.model!.name.toLowerCase())) {
          if (_addScript(_userScriptList, response.model!, "addDefaultScripts", stampInstall: true)) {
            added++;
          }
        }
      } else {
        failed++;
      }
    }

    if (added > 0 || removed > 0) {
      _sort();
      await _saveUserScriptsToStorage();
      notifyListeners();
    }

    _checkForCustomApiKeyCandidates();

    return (added: added, failed: failed, removed: removed);
  }

  Future<({bool success, String? message})> addUserScriptFromURL(String url, {bool? isExample}) async {
    final response = await UserScriptModel.fromURL(url, isExample: isExample);
    if (response.success && response.model != null) {
      if (_userScriptList.any((script) => script.name == response.model!.name)) {
        return (success: false, message: "Script with same name already exists");
      }

      if (_addScript(_userScriptList, response.model!, "addUserScriptFromURL", stampInstall: true)) {
        _sort();
        _saveUserScriptsToStorage();
        notifyListeners();
        return (success: true, message: null);
      } else {
        return (success: false, message: "Failed to add script safely");
      }
    } else {
      return (success: false, message: response.message);
    }
  }

  /// Generates a unique script name by appending (1), (2), etc. if needed
  String _getUniqueScriptName(String baseName) {
    String newName = baseName;
    int counter = 1;
    while (_userScriptList.any((s) => s.name.toLowerCase() == newName.toLowerCase())) {
      newName = "$baseName ($counter)";
      counter++;
    }
    return newName;
  }

  /// Import scripts from a list of models
  Future<void> importScriptsFromList({required List<UserScriptModel> scriptsToImport, required bool overwrite}) async {
    // A storageId already in use is never reused by a second script
    UserScriptModel imported(UserScriptModel script, {UserScriptModel? replacing}) {
      final idTaken = _userScriptList.any((s) => s.storageId == script.storageId);
      return UserScriptModel(
        enabled: replacing?.enabled ?? script.enabled,
        modes: {...(replacing?.modes ?? script.modes)},
        alwaysActive: replacing?.alwaysActive ?? script.alwaysActive,
        installedAt: replacing?.installedAt ?? script.installedAt,
        storageId: replacing?.storageId ?? (idTaken ? null : script.storageId),
        customApiKey: script.customApiKey.isNotEmpty ? script.customApiKey : (replacing?.customApiKey ?? ""),
        customApiKeyCandidate: script.customApiKeyCandidate || (replacing?.customApiKeyCandidate ?? false),
        name: script.name,
        version: script.version,
        source: script.source,
        matches: script.matches,
        time: script.time,
        url: script.url,
        updateUrl: script.updateUrl,
        updateStatus: script.updateStatus,
        manuallyEdited: script.manuallyEdited,
        isExample: script.isExample,
        grants: script.grants,
        requires: script.requires,
      );
    }

    for (final script in scriptsToImport) {
      final index = _userScriptList.indexWhere((s) => s.name.toLowerCase() == script.name.toLowerCase());
      if (index == -1) {
        _addScript(_userScriptList, imported(script), "importScriptsFromList-new");
      } else if (overwrite) {
        _userScriptList[index] = imported(script, replacing: _userScriptList[index]);
      } else {
        script.name = _getUniqueScriptName(script.name);
        _addScript(_userScriptList, imported(script), "importScriptsFromList-append");
      }
    }

    _sort();
    _isSafeToSave = true; // We assume user action validates the state
    await _saveUserScriptsToStorage();
    notifyListeners();
  }

  /// Export specific scripts to JSON string
  String exportScriptsToJson(List<UserScriptModel> scriptsToExport) {
    return json.encode(scriptsToExport);
  }
}
