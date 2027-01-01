import 'package:material_ui/material_ui.dart';

import 'palette.dart';

/// The campus scene is decorative. All labels are real, scalable text.
class Campus extends StatelessWidget {
  final bool desk;
  const Campus({super.key, this.desk = false});

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: Stack(
      fit: StackFit.expand,
      children: [
        const DecoratedBox(decoration: BoxDecoration(gradient: coverGradient)),
        Image.asset(
          desk ? 'assets/planner.webp' : 'assets/arches.webp',
          excludeFromSemantics: true,
          fit: BoxFit.cover,
          alignment: desk
              ? const Alignment(-.75, -.8)
              : const Alignment(-.38, .35),
          errorBuilder: (_, _, _) => const SizedBox.shrink(),
        ),
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                brown.withValues(alpha: .87),
                brown.withValues(alpha: desk ? .88 : .73),
                ink.withValues(alpha: .68),
                ink.withValues(alpha: .04),
              ],
              stops: const [0, .42, .61, .85],
            ),
          ),
        ),
      ],
    ),
  );
}
