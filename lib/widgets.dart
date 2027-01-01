import 'package:material_ui/material_ui.dart';

import 'campus.dart';
import 'planner.dart';

const ink = Color(0xff122f32),
    secondary = Color(0xff536d6c),
    pine = Color(0xff08574d),
    accent = Color(0xff087764),
    mint = Color(0xffbaf1ce),
    ivory = Color(0xfff5f7f4),
    rule = Color(0xffe1e8e4),
    white = Colors.white,
    warning = Color(0xffad4232);
const swatches = [
  Color(0xff9fead2),
  Color(0xffffd4ac),
  Color(0xffced1ff),
  Color(0xffffc5cf),
  Color(0xffb5e1fc),
];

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
Widget gap(double height) => SizedBox(height: height);
Widget space(double width) => SizedBox(width: width);
BorderRadius curve([double r = 20]) => BorderRadius.circular(r);

ThemeData appTheme() => ThemeData(
  useMaterial3: true,
  fontFamily: 'Manrope',
  scaffoldBackgroundColor: ivory,
  colorScheme: ColorScheme.fromSeed(
    seedColor: accent,
    primary: pine,
    surface: white,
  ),
  textButtonTheme: TextButtonThemeData(
    style: TextButton.styleFrom(
      foregroundColor: accent,
      textStyle: type(14, weight: 800),
    ),
  ),
  filledButtonTheme: FilledButtonThemeData(
    style: FilledButton.styleFrom(
      textStyle: type(14, weight: 800),
      backgroundColor: pine,
      foregroundColor: white,
      shape: RoundedRectangleBorder(borderRadius: curve(14)),
      minimumSize: const Size(0, 48),
    ),
  ),
  inputDecorationTheme: InputDecorationTheme(
    filled: true,
    fillColor: ivory,
    border: OutlineInputBorder(
      borderRadius: curve(14),
      borderSide: BorderSide.none,
    ),
  ),
  dividerColor: rule,
);

class Brand extends StatelessWidget {
  const Brand({super.key});
  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        width: 34,
        height: 34,
        decoration: BoxDecoration(color: pine, borderRadius: curve(11)),
        child: Center(
          child: CustomPaint(size: const Size(22, 22), painter: _Mark()),
        ),
      ),
      space(9),
      Text('UniSync', style: type(23, weight: 800, spacing: -1.05)),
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
        ..color = mint,
    );
    c.drawCircle(
      const Offset(19, 2.8),
      2.5,
      Paint()..color = const Color(0xffffbc7e),
    );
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
      color: white,
      border: Border.all(color: rule),
      borderRadius: curve(),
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
        color: white,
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
                      vertical: 10,
                      horizontal: 2,
                    ),
                    decoration: BoxDecoration(
                      color: plan.day == i ? pine : white,
                      borderRadius: curve(13),
                    ),
                    child: Column(
                      children: [
                        FittedBox(
                          child: Text(
                            weekdays[i].substring(0, 3),
                            style: type(
                              14,
                              weight: 800,
                              color: plan.day == i ? white : secondary,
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
                                        ? mint
                                        : const Color(0xff61b79f),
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

class MatchCard extends StatelessWidget {
  final Planner plan;
  final Span? hit;
  final VoidCallback tapped;
  const MatchCard(this.plan, this.hit, this.tapped, {super.key});
  @override
  Widget build(BuildContext context) {
    final count = plan.selected.length;
    final match = hit;
    return ClipRRect(
      borderRadius: curve(24),
      child: Stack(
        children: [
          const Positioned.fill(child: Campus()),
          Padding(
            padding: EdgeInsets.symmetric(
              horizontal: MediaQuery.sizeOf(context).width < 365 ? 16 : 22,
              vertical: 22,
            ),
            child: FractionallySizedBox(
              widthFactor: .67,
              alignment: Alignment.centerLeft,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  FittedBox(
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.auto_awesome_rounded,
                          color: mint,
                          size: 16,
                        ),
                        space(7),
                        Text(
                          match == null ? 'NO MATCH' : 'BEST MATCH',
                          style: type(
                            11,
                            color: mint,
                            weight: 800,
                            spacing: 1.35,
                          ),
                        ),
                      ],
                    ),
                  ),
                  gap(11),
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 220),
                    child: Align(
                      key: ValueKey(match?.label),
                      alignment: Alignment.centerLeft,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          match?.label ?? 'No shared break',
                          style: type(
                            32,
                            color: white,
                            weight: 800,
                            spacing: -1.0,
                          ),
                        ),
                      ),
                    ),
                  ),
                  gap(4),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      match == null
                          ? 'Try another day or a shorter slot'
                          : '${lengthLabel(match.minutes)} free  ·  ${count == 1 ? 'Just you' : '$count people'}',
                      style: type(
                        14,
                        color: const Color(0xffd7f0e6),
                        weight: 600,
                      ),
                    ),
                  ),
                  gap(23),
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      minimumSize: const Size(0, 44),
                      backgroundColor: mint,
                      foregroundColor: ink,
                      shape: RoundedRectangleBorder(borderRadius: curve(13)),
                    ),
                    onPressed: tapped,
                    icon: Icon(
                      match != null
                          ? Icons.add_rounded
                          : Icons.arrow_forward_rounded,
                      size: 20,
                    ),
                    label: Text(
                      match != null ? 'Plan session' : 'Next day',
                      style: type(14, weight: 800),
                    ),
                  ),
                ],
              ),
            ),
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
    final small = MediaQuery.sizeOf(context).width < 360;
    final left = small ? 90.0 : 112.0;
    return Panel(
      pad: small ? 12 : 17,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Compare schedules',
                  style: type(18, weight: 800, spacing: -.5),
                ),
              ),
              TextButton.icon(
                onPressed: manage,
                icon: const Icon(Icons.manage_accounts_outlined, size: 18),
                label: const Text('Manage'),
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 5),
                ),
              ),
            ],
          ),
          Text(
            'Tap a name to compare. Open a timetable for rooms and individual breaks.',
            style: type(12, weight: 500, color: secondary),
          ),
          gap(17),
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
          gap(5),
          for (final id in p.names.keys) _row(context, id, left),
          Wrap(
            spacing: 8,
            children: [
              TextButton.icon(
                onPressed: add,
                icon: const Icon(Icons.person_add_alt_outlined, size: 18),
                label: const Text('Add classmate'),
              ),
              TextButton(
                onPressed: () => view(0),
                child: const Text('My timetable'),
              ),
            ],
          ),
          gap(6),
          const Divider(height: 1, color: rule),
          gap(14),
          Wrap(
            spacing: 18,
            runSpacing: 8,
            children: [
              for (final (label, color) in [
                ('Busy', const Color(0xff99a9ad)),
                ('Shared break', const Color(0xff82d6b4)),
              ])
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 11,
                      height: 11,
                      decoration: BoxDecoration(
                        borderRadius: curve(3),
                        color: color,
                      ),
                    ),
                    space(6),
                    Text(label, style: type(12, color: secondary, weight: 600)),
                  ],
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
                                color: pine,
                                border: Border.all(color: white, width: 1.3),
                              ),
                              child: const Icon(
                                Icons.check_rounded,
                                size: 11,
                                color: white,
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
                                color: const Color(0xfff0f3f3),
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
                              child: const ColoredBox(color: Color(0xffedf1ef)),
                            ),
                          if (checked && p.selected.every(p.hasWeek))
                            for (final b in free)
                              Positioned(
                                left: x(b.start),
                                width: x(b.end) - x(b.start),
                                top: 0,
                                bottom: 0,
                                child: Container(
                                  color: const Color(0x6600bf7b).withAlpha(35),
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 15,
                                  ),
                                  child: DecoratedBox(
                                    decoration: BoxDecoration(
                                      color: const Color(0xff93e0c0),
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
                                    color: checked
                                        ? const Color(0xff99a9ad)
                                        : rule,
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
                  icon: const Icon(Icons.chevron_right, size: 19, color: pine),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
