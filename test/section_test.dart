import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:unisync/catalog.dart';
import 'package:unisync/fast_sheet.dart';
import 'package:unisync/main.dart';
import 'package:unisync/planner.dart';
import 'package:unisync/sheet_service.dart';

const demoGrid = '''
<style>.s1{background-color:#110011}.s2{background-color:#ffbb33}
.s8{background-color:#ffff00}.s9{background-color:#110011}</style>
<table>
<tr><td>Friday<br>Online for Nov 27</td><td class="s1">BS SE (2025)</td><td class="s2">BS SE (2026)</td><td class="s8">BS Repeat Courses</td></tr>
<tr><td>Room/ Time</td><td class="freezebar-cell"></td><td colspan="4">08:30-09:50</td><td colspan="3"></td><td colspan="4">02:30-03:50</td></tr>
<tr><td>C-001</td><td colspan="4" class="s1">Algorithms (SE-A)</td><td colspan="3" rowspan="3">Prayer</td><td class="s2" colspan="4">Math (SE-A) 02:05-03:35</td></tr>
<tr><td>D-202</td><td colspan="4" class="s8">OOP (SE-A, 25)</td><td colspan="4" class="s9">LA (SE-A) D-403</td></tr>
<tr><td>C-002</td><td colspan="4" class="s1">Old (SE-A) Completed</td><td colspan="4" class="s1">Seminar (SE-A) ReSch</td></tr>
<tr><td>Lab</td><td colspan="9">11:30-02:15</td></tr>
<tr><td>IT Lab 1 (D-210)</td><td class="s2" colspan="9">English Lab (SE-A1)</td></tr>
<tr><td>IT Lab 2 (D-211)</td><td class="s2" colspan="9">English Lab (SE-A2)</td></tr>
</table>''';
Catalog fixture({String room = 'A-2', int minute = 540, int version = 1}) =>
    Catalog(sheetId, 'Fall 2026', DateTime.utc(2027, 1, version), [
      Lecture('2025 SE-A', 'Algorithms', room, 0, minute, minute + 60),
      const Lecture('2025 SE-A', 'Databases', 'B-4', 2, 580, 660),
      const Lecture('2025 SE-B', 'Studio', 'C-3', 0, 640, 700),
      const Lecture('2025 SE-B', 'OOP', 'Lab 1', 0, 750, 850, kind: 'Repeat'),
      const Lecture('2024 SE-A', 'Other batch', 'D-4', 0, 900, 960),
    ]);
SectionLink link(Catalog c, String section) =>
    SectionLink(c.source, section, c.term, c.fetched);

class FakeSheet extends SheetService {
  @override
  bool get online => false;
  @override
  Future<Catalog?> cached() async => fixture();
}

class UpdatingSheet extends SheetService {
  final Catalog? initial;
  final refresh = Completer<Catalog>();
  Catalog? saved;
  UpdatingSheet(this.initial);
  @override
  bool get online => true;
  @override
  Future<Catalog?> cached() async => initial;
  @override
  Future<Catalog> fetch() => refresh.future;
  @override
  Future<void> store(Catalog data) async => saved = data;
}

void main() {
  testWidgets(
    'first launch waits for the sheet before offering section choices',
    (t) async {
      final service = UpdatingSheet(null);
      final p = Planner.empty('Me');
      await t.pumpWidget(UniSync(p, service: service));
      await t.pump();
      expect(find.text('Loading classes…'), findsOneWidget);
      await t.ensureVisible(find.text('Add classmate'));
      await t.tap(find.text('Add classmate'));
      await t.pump();
      expect(find.text('Save classmate'), findsNothing);
      expect(p.names.length, 1);
      final next = fixture();
      service.refresh.complete(next);
      await t.pumpAndSettle();
      expect(service.saved, same(next));
      await t.ensureVisible(find.text('Add classmate'));
      await t.tap(find.text('Add classmate'));
      await t.pumpAndSettle();
      expect(find.text('SE-B'), findsOneWidget);
      await t.pumpWidget(const SizedBox());
    },
  );
  testWidgets(
    'partial refresh keeps both the cached copy and the existing week',
    (t) async {
      final c = fixture();
      final service = UpdatingSheet(c);
      final p = Planner.empty('Me')..applySection(0, link(c, '2025 SE-A'), c);
      await t.pumpWidget(UniSync(p, service: service));
      await t.pump();
      service.refresh.complete(
        fixture(version: 2)..rows.removeWhere((r) => r.day == 2),
      );
      await t.pumpAndSettle();
      expect(service.saved, isNull);
      expect(p.forMember(0, 2).single.title, 'Databases');
      await t.ensureVisible(find.text('My timetable'));
      await t.tap(find.text('My timetable'));
      await t.pumpAndSettle();
      expect(find.textContaining('Refresh failed'), findsOneWidget);
      await t.pumpWidget(const SizedBox());
    },
  );
  test('day grid resolves colours, Friday merged cells, labs, room and time overrides', () {
    final rows = parseDay(demoGrid, 4);
    final c = Catalog(sheetId, 'Fall 2026', DateTime.utc(2026), rows);
    expect(c.sections, containsAll(['2025 SE-A', '2026 SE-A1', '2026 SE-A2']));
    expect(c.sections, isNot(contains('2026 SE-A')));
    final regular = rows.where((r) => r.belongsTo('2025 SE-A')).toList();
    expect(regular.map((r) => r.title), ['Algorithms', 'LA']);
    expect(regular.last.room, 'D-403');
    expect(regular.last.start, 870);
    expect(rows.where((r) => r.belongsTo('2026 SE-A1')).map((r) => r.room), [
      'IT Lab 1 (D-210)',
      'C-001',
    ]);
    expect(rows.firstWhere((r) => r.title == 'Math').start, 845);
    expect(rows.firstWhere((r) => r.title == 'OOP').kind, 'Repeat');
    expect(rows.firstWhere((r) => r.title == 'Seminar').optional, isTrue);
    expect(rows.any((r) => r.title == 'Old'), isFalse);
    expect(() => parseDay(demoGrid, 1), throwsFormatException);
    expect(() => dailyTabs('<html>Sign in</html>'), throwsFormatException);
    expect(Catalog.fromJson(jsonDecode(jsonEncode(c))).sections, c.sections);
  });
  test('room/time refresh and personal overrides remain independent, including after restart', () {
    final c = fixture();
    final p = Planner.empty('You');
    final friend = p.addPerson('Ali');
    for (final id in [0, friend]) {
      p.applySection(id, link(c, '2025 SE-A'), c);
    }
    final first = p.forMember(friend, 0).single;
    p.revise(first, Booking('Repeat lab', 'D-3', 0, 720, 780, [friend]));
    p.revise(p.forMember(friend, 2).single, null);
    p.entries.add(Booking('Bus', '', 0, 790, 810, [friend]));
    p.entries.add(
      Booking('Study', '', 1, 650, 710, [0, friend], session: true),
    );
    final saved = Planner.decode(p.encode());
    final next = fixture(room: 'C-3', minute: 600, version: 2);
    saved.syncCatalog(next);
    saved.syncCatalog(next);
    expect(saved.forMember(0, 0).single.room, 'C-3');
    expect(saved.forMember(friend, 0).map((r) => r.title), [
      'Repeat lab',
      'Bus',
    ]);
    expect(saved.available(friend, 0).first.end, 720);
    expect(saved.free(0).first.end, 600);
    expect(saved.forMember(friend, 2), isEmpty);
    expect(saved.forMember(friend, 1).single.session, isTrue);
    expect(
      saved.syncCatalog(
        Catalog(sheetId, 'Spring 2027', DateTime.utc(2027, 2), [...next.rows]),
      ),
      containsAll([0, friend]),
    );
    expect(saved.forMember(0, 0).single.room, 'C-3');
    saved.removePerson(friend);
    expect(saved.links.keys, [0]);
    expect(saved.forMember(0, 1).single.members, [0]);
  });
  test('failed or dropped courses are opt-in, persist across refresh and can be restored', () {
    final c = fixture();
    final p = Planner.empty('You');
    final l = link(c, '2025 SE-A');
    final drop = c.rows.firstWhere((r) => r.title == 'Algorithms').course;
    l.dropped.add(drop);
    l.added.add(c.rows.firstWhere((r) => r.title == 'OOP').course);
    p.applySection(0, l, c);
    final fresh = Planner.decode(p.encode());
    fresh.syncCatalog(fixture(version: 2));
    expect(fresh.forMember(0, 0).single.title, 'OOP');
    fresh.links[0]!.dropped.clear();
    fresh.syncCatalog(fixture(version: 3));
    expect(fresh.forMember(0, 0).map((r) => r.title), ['Algorithms', 'OOP']);
    final unavailable = fixture(version: 4)
      ..rows.removeWhere((r) => r.title == 'OOP');
    expect(fresh.syncCatalog(unavailable), [0]);
    expect(fresh.forMember(0, 0).length, 2);
  });
  for (final width in [320.0, 1050.0]) {
    testWidgets(
      'choose own section, add a classmate, adjust repeats and compare at $width',
      (t) async {
        t.view.physicalSize = Size(width, 800);
        t.view.devicePixelRatio = 1;
        addTearDown(t.view.reset);
        final p = Planner.empty('Me');
        await t.pumpWidget(UniSync(p, service: FakeSheet()));
        await t.pumpAndSettle();
        Future<void> tap(String text) async {
          final f = find.text(text).last;
          await t.ensureVisible(f);
          await t.pumpAndSettle();
          await t.tap(f);
          await t.pumpAndSettle();
        }

        await tap('Choose section');
        await tap('SE-A');
        await tap('Use 2025 SE-A');
        expect(find.text('Algorithms'), findsOneWidget);
        await tap('Add classmate');
        await t.enterText(find.byType(TextFormField), 'Hira');
        await tap('SE-B');
        await tap('Use 2025 SE-B');
        expect(p.forMember(1, 0).single.room, 'C-3');
        expect(find.text('Free on Monday'), findsOneWidget);
        await tap('Courses');
        await tap('Add courses');
        await tap('OOP');
        await tap('Save courses');
        expect(p.forMember(1, 0).length, 2);
        await tap('Compare with me');
        expect(p.selected, {0, 1});
        expect(find.text('Hira'), findsOneWidget);
        expect(find.text('Your group'), findsNothing);
        expect(t.takeException(), isNull);
      },
    );
  }
}
