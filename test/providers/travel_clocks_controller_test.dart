import 'package:flutter_test/flutter_test.dart';
import 'package:torn_pda/models/profile/own_profile_model.dart';
import 'package:torn_pda/models/travel/travel_window.dart';
import 'package:torn_pda/providers/travel_clocks_controller.dart';
import 'package:torn_pda/utils/sembast_db.dart';
import 'package:torn_pda/utils/shared_prefs.dart';

import '../chat/chat_fakes.dart' show useTempPathProvider;

void main() {
  useTempPathProvider();

  var profiles = 0;
  var ocs = 0;
  var cancels = 0;

  TravelClocksController controller() => TravelClocksController(
    readProfile: () async {
      profiles++;
      return OwnProfileExtended.fromJson({
        'status': {'state': 'Abroad'},
        'travel': {'destination': 'Mexico', 'method': 'Standard'},
      });
    },
    readOc: () async {
      ocs++;
      return null;
    },
    cancelAlert: () async => cancels++,
  );

  setUp(() async {
    await PrefsDatabase.clearAll();
    profiles = 0;
    ocs = 0;
    cancels = 0;
  });

  test('a stay loads its clocks once and leaving drops them', () async {
    final clocks = controller();

    await clocks.followStay(null, ocWanted: true);
    await clocks.followStay(null, ocWanted: true);
    expect((profiles, cancels), (0, 1));

    await clocks.followStay('Mexico', ocWanted: true);
    await clocks.followStay('Mexico', ocWanted: true);
    expect((profiles, ocs, cancels), (1, 1, 1));
    expect(clocks.abroad, isTrue);

    await Prefs().setStockTravelClocksOff(['drug']);
    await clocks.followStay('Mexico', ocWanted: true);
    expect(clocks.active.contains(TravelClock.drug), isFalse);

    await clocks.followStay(null, ocWanted: true);
    expect(clocks.abroad, isFalse);
    expect(cancels, 2);

    await clocks.followStay('Mexico', ocWanted: true);
    expect((profiles, ocs), (2, 2));
  });

  test('a new stay asks for the OC again', () async {
    final clocks = controller();
    OwnProfileExtended profile(String state) => OwnProfileExtended.fromJson({
      'status': {'state': state},
      'travel': {'destination': 'Mexico'},
    });

    clocks.useProfile(profile('Traveling'));
    await clocks.loadOc(wanted: true);
    clocks.useProfile(profile('Traveling'));
    await clocks.loadOc(wanted: true);
    expect((ocs, clocks.ocFailed), (1, true));

    clocks.useProfile(profile('Abroad'));
    expect(clocks.ocFailed, isFalse);
    await clocks.loadOc(wanted: true);
    expect((ocs, clocks.ocFailed), (2, true));
  });

  test('missing data keeps the stay and its alert', () {
    final clocks = controller();
    var changes = 0;
    clocks.addListener(() => changes++);
    void useProfile(Map<String, dynamic> json) => clocks.useProfile(OwnProfileExtended.fromJson(json));
    const mexico = {'destination': 'Mexico'};

    useProfile({'travel': mexico});
    expect((cancels, changes), (0, 0));

    useProfile({
      'status': {'state': 'Abroad'},
      'travel': mexico,
    });
    clocks.useProfile(null);
    useProfile({'status': 'broken', 'travel': mexico});
    useProfile({
      'status': {'state': null, 'description': 'In Mexico'},
      'travel': mexico,
    });
    useProfile({
      'status': {'state': 'Hospital'},
      'travel': mexico,
    });
    useProfile({
      'status': {'state': 'Abroad'},
      'travel': [],
    });
    expect((cancels, changes, clocks.abroad), (0, 1, true));

    // No travel data needed in Torn
    useProfile({
      'status': {'state': 'Okay'},
      'travel': [],
    });
    expect((cancels, clocks.abroad), (1, false));
  });
}
