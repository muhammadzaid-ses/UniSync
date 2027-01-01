import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:unisync/importer.dart';
import 'package:unisync/main.dart';
import 'package:unisync/planner.dart';

void main() {
  test('parse day, time, course with section and optional room', () {
    final p = Planner.empty('Me');
    final rows = reviewClasses(
      'Mon 08:30–10:00 DSA (SE-A) | C-301\nAlgebra Wednesday 12:00 PM to 1:30 pm\nFriday 12:05 am-01:15 AM Lab',
      p,
      0,
    );
    expect(rows.first.booking!.title, 'DSA (SE-A)');
    expect(rows.first.booking!.room, 'C-301');
    expect(rows[1].booking!.day, 2);
    expect(rows[1].booking!.end, 810);
    expect(rows.last.booking!.start, 5);
    expect(p.entries, isEmpty);
  });
  test('reject ambiguous, missing and invalid data and clashes', () {
    final p = Planner.example();
    for (final text in [
      'Mon 8:00-9:00 DSA',
      'Tue 8:70-9:00 Test',
      'Mon 13:00 PM-3:00 PM DSA',
      'Tue 11:00-1:30 PM Lab',
      'Tue 12:00-10:00 Test',
      'Sun 09:00-11:00',
      'Sat Sun 10:00-13:00 Lab',
      'not a class',
    ]) {
      expect(reviewClasses(text, p, 0).single.issue, isNotNull, reason: text);
    }
    expect(reviewClasses('Mon 8:00-9:00 DSA', p, 1).single.issue, isNull);
    final rows = reviewClasses(
      'Mon 10:00-11:00 A\nMon 10:30-11:00 B\nMon 11:00-12:00 C',
      p,
      0,
    );
    expect(rows.map((r) => r.issue != null), [false, true, false]);
  });
  testWidgets('review, correct and save an entire batch at phone width', (
    t,
  ) async {
    t.view.physicalSize = const Size(320, 790);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final p = Planner.empty('You');
    await t.pumpWidget(UniSync(p));
    Future<void> tap(String s) async {
      await t.ensureVisible(find.text(s).first);
      await t.tap(find.text(s).first);
      await t.pumpAndSettle();
    }

    await tap('Timetable');
    await tap('Import classes');
    const first = 'Mon 09:00-10:00 Lab | B-203';
    await t.enterText(find.byType(TextField), '$first\n$first');
    await t.pumpAndSettle();
    expect(find.textContaining('Clashes'), findsOneWidget);
    expect(
      t
          .widget<FilledButton>(
            find.widgetWithText(FilledButton, 'Add 2 classes'),
          )
          .onPressed,
      isNull,
    );
    expect(p.entries, isEmpty);
    await t.enterText(
      find.byType(TextField),
      '$first\nThu 14:00-15:00 Physics',
    );
    await t.pumpAndSettle();
    await tap('Add 2 classes');
    expect(p.entries.length, 2);
    expect(find.text('Lab'), findsOneWidget);
    expect(p.free(3).first.end, 840);
    expect(t.takeException(), isNull);
  });
}
