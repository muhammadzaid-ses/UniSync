import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:unisync/main.dart';
import 'package:unisync/planner.dart';

void main() {
  for (final width in [320.0, 390.0, 880.0, 1280.0]) {
    testWidgets('Find a break, save, then delete a meeting at width $width', (
      tester,
    ) async {
      tester.view.physicalSize = Size(width, 860);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final p = Planner.example();
      String? persisted;
      await tester.pumpWidget(
        UniSync(
          p,
          save: (v) async {
            persisted = v;
          },
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('11:30 AM – 1:00 PM'), findsOneWidget);
      Future<void> tap(String label) async {
        await tester.ensureVisible(find.text(label).first);
        await tester.tap(find.text(label).first);
        await tester.pumpAndSettle();
      }

      await tap('Plan session');
      await tap('Save session');
      expect(find.text('Copy invite'), findsOneWidget);
      expect(Planner.decode(persisted!).free(0).single.start, 900);
      await tester.tap(find.byTooltip('Edit Study session'));
      await tester.pumpAndSettle();
      await tap('Delete session');
      await tap('Delete');
      expect(p.free(0).first.start, 690);
      await tap('Timetable');
      expect(find.text('Linear Algebra'), findsOneWidget);
      await tap('Add class');
      await tester.enterText(find.byType(TextFormField).first, 'Clash');
      await tap('Save class');
      expect(find.textContaining('is busy'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
  testWidgets('new classmate, fresh start and empty day', (tester) async {
    await tester.pumpWidget(UniSync(Planner.example()));
    await tester.pumpAndSettle();
    Future<void> hit(String label) async {
      await tester.ensureVisible(find.text(label).first);
      await tester.tap(find.text(label).first);
      await tester.pumpAndSettle();
    }

    await hit('Demo week');
    await hit('Start fresh');
    await hit('Start fresh');
    await hit('Add classmate');
    await tester.enterText(find.byType(TextFormField), 'Sana');
    await hit('Save classmate');
    expect(find.text('Sana'), findsOneWidget);
    await hit('Add class');
    await tester.enterText(find.byType(TextFormField).first, 'Lab');
    await hit('Save class');
    expect(find.text('Lab'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
