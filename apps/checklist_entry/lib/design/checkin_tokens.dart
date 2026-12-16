import 'package:checklist_shared/checklist_shared.dart';
import 'package:flutter/material.dart';

// CheckIn design direction
//
// Purpose   Complete field inspections quickly and correctly, even with one
//           hand, poor connectivity, or interruptions.
// Audience  Technicians and inspectors moving through real facilities.
// Tone      A calm precision field instrument: practical, durable, direct.
// Signature The "field rail": a strong teal progress line that keeps current
//           task, completion, and exceptions visible without decorative UI.
// Rules     Current work before navigation; exceptions before metadata;
//           one primary action; evidence and sync state always explicit.

@immutable
class CheckInColors {
  const CheckInColors({
    required this.brightness,
    required this.canvas,
    required this.surface,
    required this.surfaceRaised,
    required this.line,
    required this.lineStrong,
    required this.ink,
    required this.inkMuted,
    required this.primary,
    required this.primaryStrong,
    required this.primarySoft,
    required this.onPrimary,
    required this.familyRule,
    required this.good,
    required this.goodSoft,
    required this.warning,
    required this.warningSoft,
    required this.danger,
    required this.dangerSoft,
  });

  final Brightness brightness;
  final Color canvas;
  final Color surface;
  final Color surfaceRaised;
  final Color line;
  final Color lineStrong;
  final Color ink;
  final Color inkMuted;
  final Color primary;
  final Color primaryStrong;
  final Color primarySoft;
  final Color onPrimary;
  final Color familyRule;
  final Color good;
  final Color goodSoft;
  final Color warning;
  final Color warningSoft;
  final Color danger;
  final Color dangerSoft;

  bool get isDark => brightness == Brightness.dark;

  static const light = CheckInColors(
    brightness: Brightness.light,
    canvas: Color(0xFFEEF0F3),
    surface: Color(0xFFFFFFFF),
    surfaceRaised: Color(0xFFE6E9EE),
    line: Color(0xFFDDE1E8),
    lineStrong: Color(0xFFB8C0CA),
    ink: Color(0xFF1B2230),
    inkMuted: Color(0xFF586374),
    primary: Color(0xFF1F5F5B),
    primaryStrong: Color(0xFF174A47),
    primarySoft: Color(0xFFDCE9E7),
    onPrimary: Color(0xFFFFFFFF),
    familyRule: Color(0xFFA8843F),
    good: Color(0xFF2E7D5B),
    goodSoft: Color(0xFFDDEFE7),
    warning: Color(0xFF9A6B12),
    warningSoft: Color(0xFFF5E9CC),
    danger: Color(0xFFB3382C),
    dangerSoft: Color(0xFFF8E4E1),
  );

  static const dark = CheckInColors(
    brightness: Brightness.dark,
    canvas: Color(0xFF0F1319),
    surface: Color(0xFF171C25),
    surfaceRaised: Color(0xFF1E2530),
    line: Color(0xFF2A3240),
    lineStrong: Color(0xFF3B4757),
    ink: Color(0xFFE8EBF0),
    inkMuted: Color(0xFFA9B3C4),
    primary: Color(0xFF5FB3AB),
    primaryStrong: Color(0xFF7AC9C1),
    primarySoft: Color(0xFF1C3532),
    onPrimary: Color(0xFF0F1319),
    familyRule: Color(0xFFC9A55F),
    good: Color(0xFF5DBB92),
    goodSoft: Color(0xFF19372C),
    warning: Color(0xFFE0B050),
    warningSoft: Color(0xFF3A2D16),
    danger: Color(0xFFF08A7E),
    dangerSoft: Color(0xFF3A1F1C),
  );

  static CheckInColors of(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark ? dark : light;
}

abstract final class CiSpace {
  static const double xxs = 4;
  static const double xs = 8;
  static const double sm = 12;
  static const double md = 16;
  static const double lg = 20;
  static const double xl = 24;
  static const double xxl = 32;
  static const double gutter = 16;
}

abstract final class CiRadius {
  static const double indicator = 4;
  static const double control = 10;
  static const double panel = 12;
  static const double sheet = 20;
}

abstract final class CiBreakpoint {
  static const double tablet = 700;
  static const double wide = 1040;
}

abstract final class CiMotion {
  static const quick = Duration(milliseconds: 140);
  static const standard = Duration(milliseconds: 220);
  static const curve = Curves.easeOutCubic;

  static Duration of(BuildContext context, Duration duration) =>
      MediaQuery.disableAnimationsOf(context) ? Duration.zero : duration;
}

const checkInName = 'CheckIn';
const checkInSupportEmail = 'Support@alielhassan.com';

/// Keeps legacy shared widgets on CheckIn's palette without changing the
/// existing application identity used by storage, auth, or analytics.
const checkInBrand = ChecklistBrand(
  id: 'entry',
  primary: Color(0xFF1B2230),
  accent: Color(0xFF1F5F5B),
  accentSoft: Color(0xFFDCE9E7),
  accentDeep: Color(0xFF174A47),
  onAccent: Color(0xFFFFFFFF),
  surface: Color(0xFFFFFFFF),
  ink: Color(0xFF1B2230),
  inkMuted: Color(0xFF586374),
  borderLight: Color(0xFFDDE1E8),
  iconWellTop: Color(0xFFE8ECEF),
  iconWellBottom: Color(0xFFD4DCE2),
  iconGlyph: Color(0xFF1F5F5B),
);
