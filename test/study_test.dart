import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:unisync/academics.dart';
import 'package:unisync/main.dart';
import 'package:unisync/planner.dart';

void main() {
  test('attendance estimates meet the exact threshold', () {
    for (final target in [60, 75, 80, 90, 99]) {
      for (var present = 0; present <= 20; present++) {
        final c = Course('Test', 3, target, null, present, 20);
        final more = c.needed;
        expect((present + more) * 100 >= target * (20 + more), isTrue);
        if (more > 0) {
          expect((present + more - 1) * 100 < target * (19 + more), isTrue);
        } else {
          expect(100 * present >= target * (20 + c.buffer), isTrue);
          expect(100 * present < target * (21 + c.buffer), isTrue);
        }
      }
    }
  });
  test('weighted GPA skips ungraded courses and migrates old storage', () {
    final p = Planner.empty('You');
    expect(p.study.gpa, isNull);
    p.study.courses.addAll([
      Course('DSA', 3, 75, 4, 0, 0),
      Course('Math', 1, 80, 2, 8, 10),
      Course('Lab', 4, 75, null, 0, 0),
    ]);
    expect(Planner.decode(p.encode()).study.gpa, 3.5);
    final legacy = (jsonDecode(p.encode()) as Map)..remove('study');
    expect(Planner.decode(jsonEncode(legacy)).study.courses, isEmpty);
  });
  test(
    'study blocks avoid meetings, each other, past dates and tight deadlines',
    () {
      final now = DateTime.utc(2027, 1, 4, 8, 1);
      final p = Planner.empty('You');
      final soon = Deadline('First', DateTime.utc(2027, 1, 4, 9));
      final later = Deadline('Later', DateTime.utc(2027, 1, 4, 13));
      p.study.deadlines.addAll([
        later,
        Deadline('No time', DateTime.utc(2027, 1, 4, 8, 59)),
        soon,
        Deadline('Done', DateTime.utc(2027, 1, 5), done: true),
      ]);
      p.entries.add(const Booking('Call', '', 0, 540, 620, [0], session: true));
      final suggestions = p.suggestions(now);
      expect(suggestions, {
        soon: DateTime.utc(2027, 1, 4, 8, 15),
        later: DateTime.utc(2027, 1, 4, 10, 20),
      });
      expect(p.entries.length, 1);
      expect(
        Planner.decode(p.encode()).study.deadlines[1].due,
        DateTime.utc(2027, 1, 4, 8, 59),
      );
    },
  );
  for (final width in [320.0, 1240.0]) {
    testWidgets('manage deadlines, credits and attendance at width $width', (
      t,
    ) async {
      t.view.physicalSize = Size(width, 850);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      final p = Planner.empty('You');
      await t.pumpWidget(UniSync(p));
      Future<void> tap(String s) async {
        final finder = find.text(s).first;
        await t.ensureVisible(finder);
        await t.tap(finder);
        await t.pumpAndSettle();
      }

      await tap('Study');
      await tap('Add deadline');
      await tap('Exam');
      await t.enterText(find.byType(TextFormField).first, 'Final exam');
      await tap('Save deadline');
      expect(p.study.deadlines.single.exam, isTrue);
      await t.tap(find.byType(Checkbox));
      await t.pumpAndSettle();
      expect(p.study.deadlines.single.done, isTrue);
      await tap('Courses');
      await tap('Add course');
      await t.enterText(find.byType(TextFormField).at(0), 'Networks');
      await t.enterText(find.byType(TextFormField).at(2), '4.1');
      await tap('Save course');
      expect(find.textContaining('Enter points'), findsOneWidget);
      await t.enterText(find.byType(TextFormField).at(2), '3.50');
      await tap('Save course');
      expect(p.study.gpa, 3.5);
      await tap('Present');
      await tap('Absent');
      expect(p.study.courses.single.needed, 2);
      expect(t.takeException(), isNull);
    });
  }
}
