import 'package:material_ui/material_ui.dart';

import 'campus.dart';
import 'palette.dart';
import 'planner.dart';

export 'palette.dart';

Duration motion(BuildContext context, int milliseconds) =>
    MediaQuery.disableAnimationsOf(context)
    ? Duration.zero
    : Duration(milliseconds: milliseconds);

TextStyle type(
  double size, {
  Color color = ink,
  int weight = 700,
  double spacing = 0,
}) => TextStyle(
  fontFamily: 'Manrope',
  fontSize: size,
  color: color,
  fontWeight: FontWeight.values[weight ~/ 100 - 1],
  fontVariations: [FontVariation('wght', weight.toDouble())],
  letterSpacing: spacing,
  height: 1.32,
);

TextStyle heading(double size, {Color color = ink}) => TextStyle(
  fontFamily: 'Fraunces',
  fontSize: size,
  fontWeight: FontWeight.w400,
  letterSpacing: -size * .034,
  height: 1.15,
  color: color,
);

Widget gap(double height) => SizedBox(height: height);
Widget space(double width) => SizedBox(width: width);
BorderRadius curve([double r = 20]) => BorderRadius.circular(r);

ThemeData appTheme() {
  final field = OutlineInputBorder(
    borderRadius: curve(14),
    borderSide: const BorderSide(color: rule),
  );
  return ThemeData(
    useMaterial3: true,
    fontFamily: 'Manrope',
    scaffoldBackgroundColor: beige,
    colorScheme: scheme,
    canvasColor: paper,
    shadowColor: brown,
    dialogTheme: DialogThemeData(
      backgroundColor: paper,
      barrierColor: ink.withValues(alpha: .40),
      shape: RoundedRectangleBorder(borderRadius: curve(24)),
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: paper,
      textStyle: type(14),
      elevation: 4,
      shape: RoundedRectangleBorder(
        borderRadius: curve(16),
        side: const BorderSide(color: rule),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: brown,
      contentTextStyle: type(14, color: paper),
      shape: RoundedRectangleBorder(borderRadius: curve(15)),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: beige,
      selectedColor: brown,
      side: WidgetStateBorderSide.resolveWith(
        (states) => BorderSide(
          color: states.contains(WidgetState.selected) ? brown : rule,
        ),
      ),
      shape: RoundedRectangleBorder(borderRadius: curve(12)),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: accent,
        textStyle: type(14, weight: 800),
        shape: RoundedRectangleBorder(borderRadius: curve(12)),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: brown,
        textStyle: type(14, weight: 800),
        backgroundColor: paper,
        minimumSize: const Size(0, 44),
        side: const BorderSide(color: rule),
        shape: RoundedRectangleBorder(borderRadius: curve(14)),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        textStyle: type(14, weight: 800),
        backgroundColor: brown,
        foregroundColor: paper,
        shape: RoundedRectangleBorder(borderRadius: curve(14)),
        minimumSize: const Size(0, 46),
        padding: const EdgeInsets.symmetric(horizontal: 17, vertical: 9),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: beige,
      border: field,
      enabledBorder: field,
      focusedBorder: field.copyWith(
        borderSide: const BorderSide(color: accent, width: 1.6),
      ),
    ),
    dividerColor: rule,
  );
}

/// Give the text its selected colour explicitly, including on Flutter web.
class PlannerChoice extends StatelessWidget {
  const PlannerChoice({
    super.key,
    required this.label,
    required this.selected,
    required this.onSelected,
  });
  final String label;
  final bool selected;
  final ValueChanged<bool> onSelected;
  @override
  Widget build(BuildContext context) => ChoiceChip(
    showCheckmark: false,
    selected: selected,
    onSelected: onSelected,
    label: Text(
      label,
      style: type(
        14,
        color: selected ? paper : brown,
        weight: selected ? 800 : 600,
      ),
    ),
  );
}

class Brand extends StatelessWidget {
  const Brand({super.key});
  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        width: 34,
        height: 34,
        decoration: BoxDecoration(
          gradient: coverGradient,
          boxShadow: lift,
          borderRadius: curve(11),
        ),
        child: Center(
          child: CustomPaint(size: const Size(22, 22), painter: _Mark()),
        ),
      ),
      space(9),
      Text('UniSync', style: heading(26)),
    ],
  );
}

class _Mark extends CustomPainter {
  @override
  void paint(Canvas c, Size s) {
    c.drawPath(
      Path()
        ..moveTo(3, 4)
        ..lineTo(3, 11)
        ..cubicTo(3, 22, 19, 22, 19, 11)
        ..lineTo(19, 9),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = 4.5
        ..color = paper,
    );
    c.drawCircle(const Offset(19, 2.8), 2.5, Paint()..color = tan);
  }

  @override
  bool shouldRepaint(_Mark oldDelegate) => false;
}

class Panel extends StatelessWidget {
  final Widget child;
  final double pad;
  const Panel({super.key, required this.child, this.pad = 18});
  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    decoration: BoxDecoration(
      color: paper,
      border: Border.all(color: rule),
      borderRadius: curve(),
      boxShadow: lift,
    ),
    child: Material(
      type: MaterialType.transparency,
      borderRadius: curve(),
      clipBehavior: Clip.antiAlias,
      child: Padding(padding: EdgeInsets.all(pad), child: child),
    ),
  );
}

class Face extends StatelessWidget {
  final int id;
  final String name;
  final double size;
  const Face(this.id, this.name, {super.key, this.size = 32});
  @override
  Widget build(BuildContext context) => CircleAvatar(
    radius: size / 2,
    backgroundColor: swatches[id % swatches.length],
    child: Text(
      RegExp(r'^20\d\d [A-Z]+-([A-Z][12]?)$').firstMatch(name)?[1] ??
          name.characters.first.toUpperCase(),
      style: type(size * .46, weight: 800),
    ),
  );
}

class Days extends StatelessWidget {
  final Planner plan;
  final ValueChanged<int> change;
  final bool showMatches;
  const Days(this.plan, this.change, {super.key, this.showMatches = true});
  @override
  Widget build(BuildContext context) {
    final counts = [
      if (showMatches && plan.selected.every(plan.hasWeek))
        for (int i = 0; i < 7; i++) plan.free(i).length,
    ];
    return Container(
      decoration: BoxDecoration(
        color: pressed,
        border: Border.all(color: rule),
        borderRadius: curve(18),
      ),
      padding: const EdgeInsets.all(4),
      child: Row(
        children: [
          for (int i = 0; i < 7; i++)
            Expanded(
              child: Semantics(
                label: weekdays[i],
                selected: plan.day == i,
                button: true,
                child: InkWell(
                  onTap: () => change(i),
                  borderRadius: curve(13),
                  child: AnimatedContainer(
                    duration: motion(context, 180),
                    padding: const EdgeInsets.symmetric(
                      vertical: 12,
                      horizontal: 2,
                    ),
                    decoration: BoxDecoration(
                      color: plan.day == i ? brown : Colors.transparent,
                      boxShadow: plan.day == i ? lift : null,
                      borderRadius: curve(13),
                    ),
                    child: Column(
                      children: [
                        FittedBox(
                          child: Text(
                            MediaQuery.sizeOf(context).width >= 860 &&
                                    showMatches
                                ? weekdays[i]
                                : weekdays[i].substring(0, 3),
                            style: type(
                              14,
                              weight: 800,
                              color: plan.day == i ? paper : secondary,
                            ),
                          ),
                        ),
                        if (counts.isNotEmpty) ...[
                          gap(6),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              for (int j = 0; j < counts[i].clamp(1, 3); j++)
                                Container(
                                  margin: const EdgeInsets.symmetric(
                                    horizontal: 1.4,
                                  ),
                                  height: 4,
                                  width: 4,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: counts[i] == 0
                                        ? Colors.transparent
                                        : plan.day == i
                                        ? latte
                                        : accent,
                                  ),
                                ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Reusable photo cover for setup, free time and the campus sign-in.
class Cover extends StatelessWidget {
  const Cover({
    super.key,
    required this.child,
    this.desk = false,
    this.padding = 22,
    this.fraction = .70,
  });
  final Widget child;
  final bool desk;
  final double padding, fraction;
  @override
  Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(borderRadius: curve(24), boxShadow: coverShadow),
    child: ClipRRect(
      borderRadius: curve(24),
      child: Stack(
        children: [
          Positioned.fill(child: Campus(desk: desk)),
          Padding(
            padding: EdgeInsets.all(padding),
            child: FractionallySizedBox(
              widthFactor: fraction,
              alignment: Alignment.centerLeft,
              child: child,
            ),
          ),
        ],
      ),
    ),
  );
}

class Kicker extends StatelessWidget {
  final String text;
  final IconData icon;
  const Kicker(this.text, this.icon, {super.key});
  @override
  Widget build(BuildContext context) => FittedBox(
    fit: BoxFit.scaleDown,
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, color: latte, size: 17),
        space(7),
        Text(text, style: type(11, weight: 800, spacing: 1.35, color: latte)),
      ],
    ),
  );
}

class CoverButton extends StatelessWidget {
  final String label;
  final VoidCallback tap;
  final IconData icon;
  const CoverButton(
    this.label,
    this.tap, {
    super.key,
    this.icon = Icons.arrow_forward_rounded,
  });
  @override
  Widget build(BuildContext context) => FilledButton.icon(
    style: FilledButton.styleFrom(
      padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 11),
      backgroundColor: paper,
      foregroundColor: brown,
    ),
    iconAlignment: IconAlignment.end,
    icon: Icon(icon, size: 18),
    onPressed: tap,
    label: Text(label),
  );
}

class MatchCard extends StatelessWidget {
  final Planner plan;
  final Span? hit;
  final VoidCallback tapped;
  const MatchCard(this.plan, this.hit, this.tapped, {super.key});
  @override
  Widget build(BuildContext context) {
    final count = plan.selected.length;
    final match = hit;
    final large = MediaQuery.sizeOf(context).width >= 550;
    return Cover(
      padding: large ? 27 : 19,
      fraction: large ? .67 : .76,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Kicker(
            match == null ? 'NO MATCH' : 'BEST MATCH',
            Icons.schedule_rounded,
          ),
          gap(large ? 22 : 14),
          AnimatedSwitcher(
            duration: motion(context, 200),
            child: Align(
              key: ValueKey(match?.label),
              alignment: Alignment.centerLeft,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  match?.label ?? 'No shared break',
                  style: heading(large ? 42 : 34, color: paper),
                ),
              ),
            ),
          ),
          gap(6),
          Text(
            match == null
                ? 'Try a shorter break or a different day.'
                : '${lengthLabel(match.minutes)} free  ·  ${count == 1 ? "Just you" : "$count people"}',
            style: type(14, color: latte, weight: 600),
          ),
          gap(large ? 30 : 23),
          CoverButton(
            match != null ? 'Plan session' : 'Next day',
            tapped,
            icon: match != null
                ? Icons.add_rounded
                : Icons.arrow_forward_rounded,
          ),
        ],
      ),
    );
  }
}

/// Keep the first visit useful before anyone has a timetable to plot.
class SetupActions extends StatelessWidget {
  final VoidCallback add, open;
  const SetupActions({super.key, required this.add, required this.open});
  @override
  Widget build(BuildContext context) {
    Widget item(
      String label,
      String detail,
      IconData icon,
      VoidCallback onTap,
    ) => Semantics(
      button: true,
      label: label,
      hint: detail,
      onTap: onTap,
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: curve(14),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 15),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(11),
                decoration: BoxDecoration(
                  color: pressed,
                  borderRadius: curve(14),
                ),
                child: Icon(icon, size: 22, color: brown),
              ),
              space(13),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(label, style: type(15, weight: 800)),
                    gap(4),
                    Text(
                      detail,
                      style: type(13, weight: 500, color: secondary),
                    ),
                  ],
                ),
              ),
              space(6),
              const Icon(
                Icons.chevron_right_rounded,
                color: secondary,
                size: 21,
              ),
            ],
          ),
        ),
      ),
    );
    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Compare schedules', style: heading(23)),
          gap(4),
          item(
            'My timetable',
            'View classes or add a personal schedule.',
            Icons.calendar_month_outlined,
            open,
          ),
          const Divider(height: 1),
          item(
            'Add classmate',
            'Pick their section to see when you’re both free.',
            Icons.person_add_alt_1_outlined,
            add,
          ),
        ],
      ),
    );
  }
}

/// The vertical highlights are the shared gaps. Busy spans stay on their
/// owner's row. Every row has a text alternative and a large tap target.
class Availability extends StatelessWidget {
  final Planner p;
  final List<Span> free;
  final ValueChanged<int> toggle;
  final VoidCallback manage;
  final VoidCallback add;
  final ValueChanged<int> view;
  const Availability(
    this.p,
    this.free,
    this.toggle,
    this.manage, {
    super.key,
    required this.add,
    required this.view,
  });
  @override
  Widget build(BuildContext context) {
    if (p.names.length == 1 && !p.hasWeek(0)) {
      return SetupActions(add: add, open: () => view(0));
    }
    final small = MediaQuery.sizeOf(context).width < 360;
    final left = small ? 88.0 : 110.0;
    return Panel(
      pad: small ? 13 : 17,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Compare schedules',
                  style: heading(small ? 19 : 22),
                ),
              ),
              TextButton(
                onPressed: manage,
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                ),
                child: const Text('Manage'),
              ),
            ],
          ),
          Text(
            p.names.length == 1
                ? 'Add a classmate to compare free time.'
                : 'Tap a name to compare. Use the arrow to see classes.',
            style: type(12, weight: 500, color: secondary),
          ),
          gap(18),
          Padding(
            padding: EdgeInsets.only(left: left, right: 30),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                for (final hr in ['8a', '10', '12p', '2', '4', '6p'])
                  Text(hr, style: type(11, color: secondary)),
              ],
            ),
          ),
          gap(6),
          for (final id in p.names.keys) _row(context, id, left),
          gap(12),
          Wrap(
            spacing: 18,
            runSpacing: 6,
            children: [
              for (final (label, color) in [
                ('Busy', busyFill),
                ('Shared break', tan),
              ])
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 15,
                      height: 10,
                      decoration: BoxDecoration(
                        color: color,
                        borderRadius: curve(3),
                      ),
                    ),
                    space(6),
                    Text(label, style: type(12, color: secondary, weight: 600)),
                  ],
                ),
            ],
          ),
          gap(16),
          const Divider(height: 1),
          gap(10),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            alignment: WrapAlignment.spaceBetween,
            children: [
              FilledButton.icon(
                onPressed: add,
                style: FilledButton.styleFrom(
                  minimumSize: const Size(0, 42),
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                ),
                icon: const Icon(Icons.person_add_alt_outlined, size: 18),
                label: const Text('Add classmate'),
              ),
              TextButton(
                onPressed: () => view(0),
                child: const Text('My timetable'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _row(BuildContext context, int id, double left) {
    final checked = p.selected.contains(id);
    final blocks = p.forMember(id, p.day);
    final name = p.names[id]!;
    return Semantics(
      checked: checked,
      label:
          '$name, busy ${blocks.isEmpty ? 'no entries' : blocks.map((b) => b.label).join(', ')}',
      child: InkWell(
        onTap: id == 0 ? () => view(id) : () => toggle(id),
        borderRadius: curve(9),
        child: AnimatedOpacity(
          opacity: checked ? 1 : .40,
          duration: motion(context, 180),
          child: Row(
            children: [
              SizedBox(
                width: left,
                child: Row(
                  children: [
                    Stack(
                      clipBehavior: Clip.none,
                      children: [
                        Face(id, name, size: 28),
                        if (checked)
                          Positioned(
                            bottom: -2,
                            right: -2,
                            child: Container(
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: brown,
                                border: Border.all(color: paper, width: 1.3),
                              ),
                              child: const Icon(
                                Icons.check_rounded,
                                size: 11,
                                color: paper,
                              ),
                            ),
                          ),
                      ],
                    ),
                    space(9),
                    Expanded(
                      child: Text(
                        id == 0 ? 'You' : name,
                        style: type(13, weight: 800),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    space(5),
                  ],
                ),
              ),
              Expanded(
                child: LayoutBuilder(
                  builder: (_, box) {
                    double x(int m) =>
                        ((m - morning) / (evening - morning)).clamp(0.0, 1.0) *
                        box.maxWidth;
                    return SizedBox(
                      height: 48,
                      child: Stack(
                        children: [
                          Positioned(
                            left: 0,
                            right: 0,
                            top: 15,
                            height: 18,
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                color: pressed,
                                borderRadius: curve(5),
                              ),
                            ),
                          ),
                          for (int i = 1; i < 5; i++)
                            Positioned(
                              left: box.maxWidth * i / 5,
                              top: 0,
                              bottom: 0,
                              width: 1,
                              child: const ColoredBox(color: rule),
                            ),
                          if (checked && p.selected.every(p.hasWeek))
                            for (final b in free)
                              Positioned(
                                left: x(b.start),
                                width: x(b.end) - x(b.start),
                                top: 0,
                                bottom: 0,
                                child: Container(
                                  color: tan.withValues(alpha: .17),
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 15,
                                  ),
                                  child: DecoratedBox(
                                    decoration: BoxDecoration(
                                      color: tan,
                                      borderRadius: curve(4),
                                    ),
                                  ),
                                ),
                              ),
                          for (final b in blocks)
                            if (x(b.end) > x(b.start))
                              Positioned(
                                left: x(b.start),
                                width: x(b.end) - x(b.start),
                                top: 15,
                                height: 18,
                                child: DecoratedBox(
                                  decoration: BoxDecoration(
                                    color: checked ? busyFill : rule,
                                    borderRadius: curve(5),
                                  ),
                                ),
                              ),
                        ],
                      ),
                    );
                  },
                ),
              ),
              SizedBox(
                width: 30,
                child: IconButton(
                  tooltip: 'View $name',
                  padding: EdgeInsets.zero,
                  onPressed: () => view(id),
                  icon: const Icon(Icons.chevron_right, size: 19, color: brown),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
