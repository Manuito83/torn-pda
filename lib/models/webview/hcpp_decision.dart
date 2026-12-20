enum HcppMode {
  forcedOff,
  forcedOn,
  defaultOn,
  defaultOff;

  bool get forced => this == forcedOff || this == forcedOn;
}

/// Unknown or empty [remoteMode] falls back to `hcpp_default_on`
HcppMode hcppModeFromRemote(String remoteMode, {required bool legacyDefaultOn}) {
  return switch (remoteMode.trim()) {
    "forced_off" => HcppMode.forcedOff,
    "forced_on" => HcppMode.forcedOn,
    "default_on" => HcppMode.defaultOn,
    "default_off" => HcppMode.defaultOff,
    _ => legacyDefaultOn ? HcppMode.defaultOn : HcppMode.defaultOff,
  };
}

/// [userChoice]: -1 untouched, 0 off, 1 on
bool hcppRequested({required bool remoteEnabled, required HcppMode mode, required int userChoice}) {
  if (!remoteEnabled) return false;
  return switch (mode) {
    HcppMode.forcedOff => false,
    HcppMode.forcedOn => true,
    _ when userChoice == -1 => mode == HcppMode.defaultOn,
    _ => userChoice == 1,
  };
}

/// Value of the `webview_hcpp` user property, by priority
String hcppUserProperty({
  required bool active,
  required bool tripped,
  required bool remoteEnabled,
  required HcppMode mode,
  required int userChoice,
}) {
  if (active) return "active";
  if (userChoice == 0 && !mode.forced) return "off_user";
  if (!hcppRequested(remoteEnabled: remoteEnabled, mode: mode, userChoice: userChoice)) {
    return "off_remote";
  }
  return tripped ? "off_tripped" : "unsupported";
}

/// Value of `webview_hcpp_src`: who decided the request
String hcppSourceProperty({required bool remoteEnabled, required HcppMode mode, required int userChoice}) {
  if (!remoteEnabled) return "off_remote";
  if (mode.forced) return "forced";
  if (userChoice != -1) return "user";
  return mode == HcppMode.defaultOn ? "rc_on" : "rc_off";
}

// Line under the switch
String hcppStatusText({required bool requested, required bool launched, required bool active, required bool tripped}) {
  if (requested && !launched && tripped) return "Turned off after two failed starts";
  if (requested != launched) {
    return requested ? "Turns on after a full app restart" : "Turns off after a full app restart";
  }
  if (active) return "Active";
  return requested ? "Not available on this device" : "Not active";
}
