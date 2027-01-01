import 'package:material_ui/material_ui.dart';

// Three warm families. Deeper and lighter tones keep small type readable.
const beige = Color(0xfff5ebdb);
const brown = Color(0xff4b2e21);
const tan = Color(0xffd3a576);

const ink = Color(0xff352015);
const paper = Color(0xfffff8ec);
const latte = Color(0xffefd8bb);
const pressed = Color(0xffeddfcc);
const rule = Color(0xffdfcbb2);
const secondary = Color(0xff745a47);
const accent = Color(0xff814c2a);
const warning = Color(0xff793815);
const busyFill = Color(0xff70462d);
const swatches = [latte, Color(0xffeac69e), Color(0xffe4b987), pressed, tan];
const lift = [
  BoxShadow(color: Color(0x0d4b2e21), blurRadius: 14, offset: Offset(0, 6)),
  BoxShadow(color: Color(0x084b2e21), blurRadius: 3, offset: Offset(0, 2)),
];
const coverShadow = [
  BoxShadow(color: Color(0x294b2e21), blurRadius: 20, offset: Offset(0, 8)),
];
const coverGradient = LinearGradient(
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
  colors: [brown, Color(0xff67412d), Color(0xff845938)],
);

const scheme = ColorScheme(
  brightness: Brightness.light,
  primary: brown,
  onPrimary: paper,
  primaryContainer: latte,
  onPrimaryContainer: ink,
  secondary: accent,
  onSecondary: paper,
  secondaryContainer: latte,
  onSecondaryContainer: ink,
  tertiary: busyFill,
  onTertiary: paper,
  tertiaryContainer: pressed,
  onTertiaryContainer: brown,
  error: warning,
  onError: paper,
  errorContainer: latte,
  onErrorContainer: ink,
  surface: paper,
  onSurface: ink,
  onSurfaceVariant: secondary,
  surfaceContainerLowest: paper,
  surfaceContainerLow: paper,
  surfaceContainer: beige,
  surfaceContainerHigh: pressed,
  surfaceContainerHighest: rule,
  surfaceDim: pressed,
  surfaceBright: paper,
  inverseSurface: brown,
  onInverseSurface: paper,
  inversePrimary: latte,
  outline: secondary,
  outlineVariant: rule,
  shadow: brown,
  scrim: ink,
  surfaceTint: Colors.transparent,
);

const navigationShadow = BoxShadow(
  color: Color(0x114b2e21),
  blurRadius: 22,
  offset: Offset(0, -5),
);
