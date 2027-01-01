import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:unisync/widgets.dart';

void main() {
  test('light and dark controls keep text readable across the planner', () {
    final theme = appTheme();
    expect(theme.scaffoldBackgroundColor, beige);
    expect(theme.colorScheme, scheme);
    for (final (foreground, background) in [
      (ink, beige),
      (brown, paper),
      (paper, brown),
      (ink, tan),
      (secondary, beige),
      (secondary, pressed),
      (warning, paper),
      (brown, latte),
    ]) {
      final values = [
        foreground.computeLuminance(),
        background.computeLuminance(),
      ]..sort();
      expect(
        (values.last + .05) / (values.first + .05),
        greaterThanOrEqualTo(4.5),
        reason: 'Contrast for $foreground on $background',
      );
    }
  });

  testWidgets(
    'selected and unselected chips use explicit contrasting label tones',
    (t) async {
      await t.pumpWidget(
        MaterialApp(
          theme: appTheme(),
          home: Scaffold(
            body: Row(
              children: [
                for (final value in [true, false])
                  PlannerChoice(
                    label: value ? 'SE-A' : 'SE-B',
                    selected: value,
                    onSelected: (_) {},
                  ),
              ],
            ),
          ),
        ),
      );
      expect(t.widget<Text>(find.text('SE-A')).style?.color, paper);
      expect(t.widget<Text>(find.text('SE-B')).style?.color, brown);
      expect(appTheme().chipTheme.selectedColor, brown);
    },
  );
}
