import 'package:flutter_test/flutter_test.dart';
import 'package:torn_pda/models/webview/hcpp_decision.dart';

void main() {
  test("remote kill switch beats everything", () {
    for (final mode in HcppMode.values) {
      for (final choice in [-1, 0, 1]) {
        expect(hcppRequested(remoteEnabled: false, mode: mode, userChoice: choice), isFalse);
      }
    }
  });

  test("the user's choice beats the remote default", () {
    expect(hcppRequested(remoteEnabled: true, mode: HcppMode.defaultOff, userChoice: 1), isTrue);
    expect(hcppRequested(remoteEnabled: true, mode: HcppMode.defaultOn, userChoice: 0), isFalse);
  });

  test("untouched follows the remote default", () {
    expect(hcppRequested(remoteEnabled: true, mode: HcppMode.defaultOff, userChoice: -1), isFalse);
    expect(hcppRequested(remoteEnabled: true, mode: HcppMode.defaultOn, userChoice: -1), isTrue);
  });

  test("forced modes ignore the user's choice", () {
    for (final choice in [-1, 0, 1]) {
      expect(hcppRequested(remoteEnabled: true, mode: HcppMode.forcedOn, userChoice: choice), isTrue);
      expect(hcppRequested(remoteEnabled: true, mode: HcppMode.forcedOff, userChoice: choice), isFalse);
    }
  });

  group("hcpp_mode", () {
    test("known values", () {
      expect(hcppModeFromRemote("forced_off", legacyDefaultOn: true), HcppMode.forcedOff);
      expect(hcppModeFromRemote(" forced_on ", legacyDefaultOn: false), HcppMode.forcedOn);
      expect(hcppModeFromRemote("default_on", legacyDefaultOn: false), HcppMode.defaultOn);
      expect(hcppModeFromRemote("default_off", legacyDefaultOn: true), HcppMode.defaultOff);
    });

    test("empty or unknown falls back to hcpp_default_on", () {
      expect(hcppModeFromRemote("", legacyDefaultOn: true), HcppMode.defaultOn);
      expect(hcppModeFromRemote("FORCED_ON", legacyDefaultOn: false), HcppMode.defaultOff);
    });
  });

  _propertyTests();
}

void _propertyTests() {
  String property({
    bool active = false,
    bool tripped = false,
    bool remoteEnabled = true,
    HcppMode mode = HcppMode.defaultOn,
    int userChoice = -1,
  }) => hcppUserProperty(
    active: active,
    tripped: tripped,
    remoteEnabled: remoteEnabled,
    mode: mode,
    userChoice: userChoice,
  );

  group("webview_hcpp property", () {
    test("active beats everything", () {
      expect(property(active: true, tripped: true, userChoice: 0, remoteEnabled: false), "active");
    });

    test("the user's no beats the remote switches", () {
      expect(property(userChoice: 0, remoteEnabled: false), "off_user");
      expect(property(userChoice: 0, tripped: true), "off_user");
    });

    test("not requested by remote config", () {
      expect(property(remoteEnabled: false), "off_remote");
      expect(property(remoteEnabled: false, userChoice: 1), "off_remote");
      expect(property(mode: HcppMode.defaultOff), "off_remote");
      expect(property(mode: HcppMode.forcedOff, userChoice: 1), "off_remote");
    });

    test("a forced mode hides an old user no", () {
      expect(property(mode: HcppMode.forcedOff, userChoice: 0), "off_remote");
      expect(property(mode: HcppMode.forcedOn, userChoice: 0, tripped: true), "off_tripped");
    });

    test("requested but off: tripped or unsupported", () {
      expect(property(tripped: true), "off_tripped");
      expect(property(userChoice: 1, mode: HcppMode.defaultOff, tripped: true), "off_tripped");
      expect(property(), "unsupported");
      expect(property(userChoice: 1, mode: HcppMode.defaultOff), "unsupported");
    });
  });

  group("webview_hcpp_src property", () {
    String source({bool remoteEnabled = true, HcppMode mode = HcppMode.defaultOff, int userChoice = -1}) =>
        hcppSourceProperty(remoteEnabled: remoteEnabled, mode: mode, userChoice: userChoice);

    test("untouched players carry their remote default", () {
      expect(source(), "rc_off");
      expect(source(mode: HcppMode.defaultOn), "rc_on");
    });

    test("a manual choice leaves the experiment groups", () {
      expect(source(userChoice: 1), "user");
      expect(source(mode: HcppMode.defaultOn, userChoice: 0), "user");
    });

    test("kill switch and forced modes win over the choice", () {
      expect(source(remoteEnabled: false, mode: HcppMode.forcedOn, userChoice: 1), "off_remote");
      expect(source(mode: HcppMode.forcedOn, userChoice: 0), "forced");
      expect(source(mode: HcppMode.forcedOff), "forced");
    });
  });

  test('status line', () {
    String status({bool requested = true, bool launched = true, bool active = false, bool tripped = false}) =>
        hcppStatusText(requested: requested, launched: launched, active: active, tripped: tripped);
    expect(status(active: true), "Active");
    expect(status(launched: false), "Turns on after a full app restart");
    expect(status(requested: false, active: true), "Turns off after a full app restart");
    expect(status(), "Not available on this device");
    expect(status(launched: false, tripped: true), "Turned off after two failed starts");
    expect(status(requested: false, launched: false), "Not active");
  });
}
