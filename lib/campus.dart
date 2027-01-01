import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

class Campus extends StatelessWidget {
  const Campus({super.key});
  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.0, end: 1.0),
      duration: Duration(
        milliseconds: MediaQuery.disableAnimationsOf(context) ? 0 : 1150,
      ),
      curve: Curves.easeOutCubic,
      builder: (_, value, child) =>
          CustomPaint(painter: _CampusPainter(value), size: Size.infinite),
    ),
  );
}

/// A small, resolution-independent campus skyline inspired by the Margallas.
class _CampusPainter extends CustomPainter {
  final double phase;
  _CampusPainter(this.phase);
  @override
  void paint(Canvas c, Size s) {
    final p = Paint();
    final area = Offset.zero & s;
    p.shader = const LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [Color(0xff063d3b), Color(0xff11675c), Color(0xff76b69b)],
    ).createShader(area);
    c.drawRect(area, p);
    p.shader = null;
    c.save();
    final f = math.min(s.width / 380, s.height / 205);
    c.translate(s.width - 380 * f, s.height - 205 * f);
    c.scale(f);
    void disk(double x, double y, double r, int col) {
      c.drawCircle(Offset(x, y), r, p..color = Color(col));
    }

    void rect(double x, double y, double w, double h, int col) {
      c.drawRect(Rect.fromLTWH(x, y, w, h), p..color = Color(col));
    }

    void poly(List<double> coords, int col) {
      final path = Path()..moveTo(coords[0], coords[1]);
      for (int i = 2; i < coords.length; i += 2) {
        path.lineTo(coords[i], coords[i + 1]);
      }
      c.drawPath(path..close(), p..color = Color(col));
    }

    void line(
      double x,
      double y,
      double a,
      double b,
      int col, [
      double weight = 1,
    ]) {
      c.drawLine(
        Offset(x, y),
        Offset(a, b),
        Paint()
          ..color = Color(col)
          ..strokeWidth = weight
          ..strokeCap = StrokeCap.round,
      );
    }

    final sunY = 89 + 18 * (1 - phase);
    for (final r in [87.0, 67.0, 51.0]) {
      disk(316, sunY, r, 0x12ffefb4);
    }
    disk(316, sunY, 39, 0xffffd389);
    rect(300, 70, 52, 1.1, 0x66ffffdf);
    rect(336, 74, 38, 1.0, 0x77ffffdf);
    rect(221, 88, 45, 1.2, 0x70ffedd4);
    rect(236, 84, 34, 1, 0x70ffedd4);
    for (int i = 0; i < 3; i++) {
      final x = 245.0 + 16 * i + 12 * phase;
      final y = i == 1 ? 42.0 : (i == 0 ? 52.0 : 48.0);
      final path = Path()
        ..moveTo(x - 5, y - 2)
        ..quadraticBezierTo(x - 1, y - 2, x, y + 1)
        ..quadraticBezierTo(x + 1, y - 2, x + 5, y - 3);
      c.drawPath(
        path,
        Paint()
          ..color = const Color(0xfffaefcd)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.3
          ..strokeCap = StrokeCap.round,
      );
    }
    poly([
      75,
      205,
      205,
      131,
      224,
      123,
      249,
      108,
      269,
      118,
      309,
      95,
      324,
      103,
      354,
      85,
      395,
      71,
      395,
      215,
    ], 0xff79af90);
    poly([
      58,
      205,
      193,
      140,
      224,
      133,
      274,
      102,
      320,
      129,
      344,
      109,
      359,
      111,
      384,
      95,
      391,
      212,
    ], 0xff418b74);
    poly([
      92,
      205,
      223,
      144,
      261,
      130,
      283,
      140,
      317,
      119,
      344,
      131,
      390,
      105,
      399,
      215,
    ], 0xff20685c);
    for (var i = 0; i < 20; i++) {
      disk(188 + i * 10.5, 155 + math.sin(i) * 5, 10 + i % 4 * 2.2, 0xff164f47);
    }
    // Sandstone college, arched corridor and clock tower.
    const sun = 0xffffe2aa,
        shade = 0xffcf8754,
        dark = 0xff124b46,
        roof = 0xff963f32;
    rect(217, 149, 157, 41, sun);
    rect(216, 148, 159, 4, shade);
    poly([212, 148, 228, 137, 359, 137, 377, 148], roof);
    for (double x = 223; x < 366; x += 13) {
      rect(x, 164, 8, 21, dark);
      disk(x + 4, 164, 4, dark);
      rect(x, 156, 8, 1.5, shade);
    }
    rect(231, 128, 27, 52, shade);
    rect(231, 128, 21, 52, sun);
    rect(229, 126, 31, 4, roof);
    rect(235, 119, 18, 7, sun);
    for (double x = 235; x <= 246; x += 6) {
      rect(x, 137, 3, 8, dark);
      rect(x, 154, 3, 12, dark);
    }
    rect(278, 95, 34, 92, sun);
    rect(306, 95, 7, 92, shade);
    rect(275, 96, 41, 5, roof);
    rect(276, 126, 39, 4, shade);
    rect(279, 90, 33, 6, sun);
    poly([275, 90, 295, 69, 316, 90], roof);
    poly([295, 69, 316, 90, 306, 90], 0xff6f3932);
    line(295, 69, 295, 53, 0xffffebc9, 1.3);
    poly([295, 53, 310, 57, 295, 60], 0xfffc9567);
    disk(292, 113, 10, 0xffc58255);
    disk(292, 113, 8.5, 0xfffff0ca);
    line(292, 113, 292, 107, dark, 1.5);
    line(292, 113, 296, 115, dark, 1.5);
    for (double x = 283; x <= 300; x += 7) {
      rect(x, 136, 4, 11, dark);
      disk(x + 2, 136, 2, dark);
    }
    rect(283, 165, 18, 22, dark);
    disk(292, 165, 9, dark);
    rect(288, 166, 8, 17, 0xff226c59);
    rect(254, 183, 81, 4, shade);
    rect(250, 187, 90, 3, sun);
    void tree(double x, double y, double r, int color) {
      rect(x - 1, y, 2, 3 * r, dark);
      c.drawOval(
        Rect.fromCenter(center: Offset(x, y), width: r * 2, height: r * 4.4),
        p..color = Color(color),
      );
    }

    tree(334, 153, 11, 0xff287461);
    tree(345, 166, 9, 0xff174d48);
    tree(212, 155, 10, 0xff287461);
    tree(263, 169, 6, 0xff15504b);
    poly([
      141,
      180,
      257,
      181,
      294,
      192,
      340,
      182,
      386,
      171,
      396,
      215,
      130,
      221,
    ], 0xff0c4c43);
    poly([293, 190, 305, 190, 340, 205, 307, 205], 0xffdda863);
    for (int i = 0; i < 9; i++) {
      disk(175 + i * 12, 184.0 + 6 * math.cos(i), 16.0 + i % 3 * 3, 0xff0b413d);
      disk(340 + i * 8, 187.0 + 9 * math.sin(i), 14.0 + i % 3 * 3, 0xff0b413d);
    }
    tree(370, 143, 13, 0xff0c403e);
    tree(382, 161, 12, 0xff0c403e);
    c.restore();
    p.shader = const LinearGradient(
      colors: [Color(0xff083f3c), Color(0xff0a4e46), Color(0x00094e47)],
      stops: [0, .32, .70],
    ).createShader(area);
    c.drawRect(area, p);
  }

  @override
  bool shouldRepaint(_CampusPainter old) => old.phase != phase;
}
