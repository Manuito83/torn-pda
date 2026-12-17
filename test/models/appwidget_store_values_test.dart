import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:torn_pda/models/appwidget/appwidget_api_model.dart';
import 'package:torn_pda/models/appwidget/appwidget_store_values.dart';
import 'package:torn_pda/models/profile/own_profile_model.dart' show TornIcons;

const serverTime = 1795807640;

AppWidgetApiModel player({Status? status, Cooldowns? cooldowns, TornIcons? icons, Chain? chain, Energy? life}) {
  return AppWidgetApiModel(
    serverTime: serverTime,
    status: status ?? Status(state: 'Okay', description: 'Okay', until: 0),
    cooldowns: cooldowns ?? Cooldowns(drug: 0, medical: 0, booster: 0),
    cityBank: CityBank(amount: 2409000000, timeLeft: 1026129),
    energy: Energy(current: 140, maximum: 150, fulltime: 760),
    nerve: Energy(current: 60, maximum: 60, fulltime: 0),
    life: life ?? Energy(current: 4025, maximum: 4025, fulltime: 0),
    travel: Travel(destination: 'Canada', timestamp: 1795792692, departed: 1795791132, timeLeft: 0),
    chain: chain ?? Chain(current: 0, timeout: 0, cooldown: 0),
    icons: icons,
  );
}

void main() {
  test('end times from server time', () {
    final values = appWidgetStoreValues(
      player(cooldowns: Cooldowns(drug: 3600, medical: 0, booster: 7200)),
      now: serverTime + 40,
    );

    expect(values['drug_end'], serverTime + 3600);
    expect(values['booster_end'], serverTime + 7200);
    expect(values['medical_end'], 0);
    expect(values['bank_end'], serverTime + 1026129);
    expect(values['energy_full_at'], serverTime + 760);
    expect(values['nerve_full_at'], 0);
  });

  test('chain timeout and cooldown become end times', () {
    final running = appWidgetStoreValues(
      player(chain: Chain(current: 120, timeout: 245, cooldown: 0)),
      now: serverTime,
    );
    final cooling = appWidgetStoreValues(player(chain: Chain(current: 0, timeout: 0, cooldown: 1800)), now: serverTime);

    expect(running['chain_timeout_end'], serverTime + 245);
    expect(running['chain_cooldown_end'], 0);
    expect(cooling['chain_timeout_end'], 0);
    expect(cooling['chain_cooldown_end'], serverTime + 1800);
  });

  test('travel state from status', () {
    Map<String, Object> travel(String state, String description) => appWidgetStoreValues(
      player(
        status: Status(state: state, description: description, until: 0),
      ),
      now: serverTime,
    );
    String travelState(String state, String description) => travel(state, description)['travel_state'] as String;

    expect(travel('Abroad', 'In Canada')['travel_arrival'], 1795792692);
    expect(travel('Okay', 'Okay')['travel_arrival'], 0);
    expect(travel('Okay', 'Okay')['travel_departure'], 0);
    expect(travelState('Traveling', 'Traveling to Canada'), 'traveling');
    expect(travelState('Traveling', 'Returning to Torn from Canada'), 'traveling');
    expect(travelState('Abroad', 'In Canada'), 'abroad');
    expect(travelState('Hospital', 'In a Canadian hospital for 12 mins'), 'abroad');
    expect(travelState('Hospital', 'In hospital for 12 mins'), 'none');
    expect(travelState('Okay', 'Okay'), 'none');
  });

  test('status icon end times', () {
    final values = appWidgetStoreValues(
      player(
        status: Status(state: 'Hospital', description: 'In hospital for 12 mins', until: serverTime + 720),
        cooldowns: Cooldowns(drug: 600, medical: 5400, booster: 43200),
        icons: TornIcons(
          icon4: 'Subscriber - Donator status: 86 days',
          icon15: 'Hospital - Being treated',
          icon29: 'Bank Investment - Current bank investment worth \$2,409,000,000',
          icon41: 'Booster Cooldown',
          icon46: 'Medical Cooldown',
          icon50: 'Drug Cooldown - Under the influence of Xanax',
        ),
      ),
      now: serverTime,
    );

    final icons = jsonDecode(values['status_icons'] as String) as List;
    expect(icons, [
      {'id': 'icon4', 'until': 0},
      {'id': 'icon15', 'until': serverTime + 720},
      {'id': 'icon29', 'until': serverTime + 1026129},
      {'id': 'icon41', 'until': serverTime + 43200},
      {'id': 'icon46', 'until': serverTime + 5400},
      {'id': 'icon50', 'until': serverTime + 600},
    ]);
  });

  test('low life icon only below a quarter of life', () {
    List iconsFor(int life) =>
        jsonDecode(
              appWidgetStoreValues(
                    player(
                      icons: TornIcons(icon12: 'Low life'),
                      life: Energy(current: life, maximum: 4000),
                    ),
                    now: serverTime,
                  )['status_icons']
                  as String,
            )
            as List;

    expect(iconsFor(1001), isEmpty);
    expect(iconsFor(1000), [
      {'id': 'icon12', 'until': 0},
    ]);
  });
}
