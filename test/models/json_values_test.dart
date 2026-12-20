import 'package:flutter_test/flutter_test.dart';
import 'package:torn_pda/models/json_values.dart';

void main() {
  test('converts only what is clear', () {
    expect(asInt('150'), 150);
    expect(asInt(' 150 '), 150);
    expect(asInt(150.0), 150);
    expect(asDouble('1.5'), 1.5);
    expect(asDouble(2), 2.0);
    expect(asText(42), '42');
    expect(asBool(1), true);
    expect(asBool('0'), false);

    expect(asInt('1,500'), null);
    expect(asInt(''), null);
    expect(asInt('N/A'), null);
    expect(asInt('NaN'), null);
    expect(asInt(true), null);
    expect(asInt([]), null);
    expect(asDouble(double.infinity), null);
    expect(asText({}), null);
    expect(asBool(2), null);
    expect(asBool('yes'), null);
  });

  test('reports the path and type of bad fields', () {
    final reported = <String>[];
    final json = JsonReader({
      'bar': {'current': 'full', 'maximum': '100', 'ticks': 5.0, 'gone': null},
      'list': [
        {'id': 1},
        'broken',
        {'id': 2},
      ],
    }, onBadField: (field, type) => reported.add('$field $type'));

    final bar = json.block(
      'bar',
      (bar) => [bar.integer('current'), bar.integer('maximum'), bar.integer('ticks'), bar.integer('gone')],
    );
    expect(bar, [null, 100, 5, null]);
    expect(json.list('list', (item) => item.integer('id')), [1, 2]);
    expect(reported, ['bar.current String', 'bar.maximum String', 'list String']);
  });

  test('an empty list is an empty map', () {
    final json = JsonReader({
      'none': [],
      'broken': ['a', 'b'],
      'text': 'a',
    });
    expect(json.entries('none', (item) => item), isEmpty);
    expect(json.entries('broken', (item) => item), null);
    expect(json.entries('text', (item) => item), null);
  });
}
