import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:unisync/planner.dart';

void main() {
  test('boundary and overlapping classes merge with adjacent blocks', () {
    const classes = [
      Span(400, 520),
      Span(600, 720),
      Span(680, 770),
      Span(770, 810),
      Span(900, 1300),
    ];
    expect(openings(classes, 60).map((b) => [b.start, b.end]), [
      [520, 600],
      [810, 900],
    ]);
    expect(openings(classes, 90).single.minutes, 90);
    expect(openings(classes, 120), isEmpty);
  });
  test('an empty calendar has one full window and a full day has none', () {
    expect(openings([], 60).single.minutes, 600);
    expect(openings([const Span(480, 1080)], 1), isEmpty);
    expect(() => openings([], 0), throwsArgumentError);
  });
  test('500 randomized agendas match a minute-by-minute search', () {
    final rand = Random(272);
    for (int k = 0; k < 500; k++) {
      final blocks = List.generate(rand.nextInt(15), (_) {
        final start = rand.nextInt(1200);
        return Span(start, start + rand.nextInt(300) + 1);
      });
      final minimum = 1 + rand.nextInt(180);
      final expected = <List<int>>[];
      int? first;
      for (int m = morning; m <= evening; m++) {
        if (m == evening || blocks.any((b) => b.start <= m && m < b.end)) {
          if (first != null && m - first >= minimum) expected.add([first, m]);
          first = null;
        } else {
          first ??= m;
        }
      }
      expect(openings(blocks, minimum).map((v) => [v.start, v.end]), expected);
    }
  });
  test('demo, selected people and duration affect matching', () {
    final p = Planner.example();
    expect(p.free(0).map((b) => b.label), [
      '11:30 AM – 1:00 PM',
      '3:00 – 4:00 PM',
    ]);
    p.minimum = 120;
    expect(p.free(0), isEmpty);
    p.selected.remove(2);
    expect(p.free(0).first.label, '10:30 AM – 1:00 PM');
  });
  test('editing a session never conflicts with itself or touching classes', () {
    final p = Planner.example();
    const b = Booking('Meet', 'Library', 0, 690, 780, [0, 2], session: true);
    expect(p.conflict(b), isNull);
    p.entries.add(b);
    expect(p.conflict(b), b);
    expect(p.conflict(b, editing: b), isNull);
    expect(p.free(0).single.start, 900);
    expect(p.invite(b), isNot(contains('Linear Algebra')));
    expect(p.invite(b), isNot(contains('Zaid')));
    expect(p.invite(b), contains('Library'));
  });
  test('membership deletion and device persistence round-trip', () {
    final p = Planner.empty('Zaid');
    final id = p.addPerson('Maryam');
    p.entries.add(Booking('Class', '', 0, 540, 600, [id]));
    p.entries.add(Booking('Study', '', 1, 600, 675, [0, id], session: true));
    final loaded = Planner.decode(p.encode());
    expect(loaded.encode(), p.encode());
    loaded.removePerson(id);
    expect(loaded.entries.single.members, [0]);
    expect(loaded.names, {0: 'Zaid'});
    expect(loaded.selected, {0});
  });
}
