import 'package:flutter/animation.dart';

/// Damanah design tokens.
/// Direction: measured, solid, trustworthy. World: the drawing office and the site.
/// Neutral graphite surfaces; Damanah green only on the primary action,
/// the selection and the one figure that matters.
abstract final class DColors {
  // Graphite ramp (dark)
  static const deepest = Color(0xFF0F0F10);
  static const bg = Color(0xFF141415);
  static const card = Color(0xFF19191B);
  static const raised = Color(0xFF232325);
  static const hairline = Color(0x14EDEDED); // primary text at 8%
  static const hairlineStrong = Color(0x24EDEDED); // 14%, inputs and focus-free outlines

  static const text = Color(0xFFEDEDED);
  static const textSecondary = Color(0xFFA1A1A6);
  static const textMuted = Color(0xFF85858B);

  // Damanah green, refined. Dark text sits on it.
  static const accent = Color(0xFF63C795);
  static const accentPressed = Color(0xFF52B583);
  static const onAccent = Color(0xFF0B1A12);
  static const accentSoft = Color(0x1F63C795); // 12% for selection fills

  // Semantic, toned for the ramp
  static const positive = Color(0xFF4CC38A);
  static const negative = Color(0xFFE5484D);
  static const warning = Color(0xFFE0A43A);
  static const info = Color(0xFF7AA7F0);
}

/// 4px grid.
abstract final class DSpace {
  static const x1 = 4.0;
  static const x2 = 8.0;
  static const x3 = 12.0;
  static const x4 = 16.0;
  static const x5 = 20.0;
  static const x6 = 24.0;
  static const x8 = 32.0;
  static const x10 = 40.0;
  static const x12 = 48.0;
  static const x16 = 64.0;

  /// Page edge padding on phones.
  static const page = 20.0;
}

abstract final class DRadius {
  static const tag = 6.0;
  static const control = 10.0;
  static const card = 16.0;
  static const panel = 20.0;
}

abstract final class DMotion {
  /// One easing curve everywhere.
  static const curve = Cubic(0.22, 1, 0.36, 1);
  static const fast = Duration(milliseconds: 160);
  static const base = Duration(milliseconds: 220);
  static const enter = Duration(milliseconds: 420);
  static const stagger = Duration(milliseconds: 50);
  static const rise = 10.0;
  static const pressScale = 0.97;
}

abstract final class DFonts {
  static const sans = 'IBMPlexSansArabic';
  static const mono = 'IBMPlexMono';
}
