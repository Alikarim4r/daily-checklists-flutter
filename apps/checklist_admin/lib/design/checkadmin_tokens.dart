import 'package:checklist_shared/checklist_shared.dart';
import 'package:flutter/material.dart';

// CheckAdmin — Command Grid
// Executive operations console: dense, calm, precise and permission-aware.
@immutable
class CheckAdminColors {
  const CheckAdminColors({
    required this.brightness,
    required this.canvas,
    required this.surface,
    required this.surfaceRaised,
    required this.rule,
    required this.ruleStrong,
    required this.ink,
    required this.inkMuted,
    required this.primary,
    required this.primaryStrong,
    required this.primarySoft,
    required this.onPrimary,
    required this.brass,
    required this.brassSoft,
    required this.good,
    required this.goodSoft,
    required this.warning,
    required this.warningSoft,
    required this.danger,
    required this.dangerSoft,
  });

  final Brightness brightness;
  final Color canvas, surface, surfaceRaised, rule, ruleStrong;
  final Color ink, inkMuted, primary, primaryStrong, primarySoft, onPrimary;
  final Color brass,
      brassSoft,
      good,
      goodSoft,
      warning,
      warningSoft,
      danger,
      dangerSoft;
  bool get isDark => brightness == Brightness.dark;

  static const light = CheckAdminColors(
    brightness: Brightness.light,
    canvas: Color(0xFFECEEF0),
    surface: Color(0xFFFFFFFF),
    surfaceRaised: Color(0xFFF3F5F7),
    rule: Color(0xFFD9DEE4),
    ruleStrong: Color(0xFFB8C0CA),
    ink: Color(0xFF1B2430),
    inkMuted: Color(0xFF586374),
    primary: Color(0xFF2F4E73),
    primaryStrong: Color(0xFF213953),
    primarySoft: Color(0xFFE3EAF2),
    onPrimary: Color(0xFFFFFFFF),
    brass: Color(0xFFA27A38),
    brassSoft: Color(0xFFF3EAD8),
    good: Color(0xFF2B7A57),
    goodSoft: Color(0xFFE1F1E9),
    warning: Color(0xFF955800),
    warningSoft: Color(0xFFFFE9D5),
    danger: Color(0xFFB42318),
    dangerSoft: Color(0xFFFBE5E3),
  );

  static const dark = CheckAdminColors(
    brightness: Brightness.dark,
    canvas: Color(0xFF0F141A),
    surface: Color(0xFF171E27),
    surfaceRaised: Color(0xFF1F2833),
    rule: Color(0xFF2A3441),
    ruleStrong: Color(0xFF3B4757),
    ink: Color(0xFFE8ECF1),
    inkMuted: Color(0xFF9EA9B8),
    primary: Color(0xFF9BBBE0),
    primaryStrong: Color(0xFF3D5F88),
    primarySoft: Color(0xFF223246),
    onPrimary: Color(0xFFFFFFFF),
    brass: Color(0xFFC9A764),
    brassSoft: Color(0xFF2B2418),
    good: Color(0xFF63C79B),
    goodSoft: Color(0xFF16382C),
    warning: Color(0xFFF0B659),
    warningSoft: Color(0xFF3C2B19),
    danger: Color(0xFFF7837A),
    dangerSoft: Color(0xFF402523),
  );

  static CheckAdminColors of(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark ? dark : light;
}

abstract final class CaSpace {
  // V2 scale: 2 · 4 · 8 · 12 · 16 · 24 · 32
  static const double xxs = 2,
      xs = 4,
      sm = 8,
      md = 12,
      lg = 16,
      xl = 24,
      xxl = 32;
  static const double gutter = 16;
}

abstract final class CaRadius {
  // V2 uses square ledgers, compact controls, and restrained sheet/dialog radii.
  static const double mark = 3, control = 10, panel = 12, sheet = 20;
}

abstract final class CaBreakpoint {
  static const double inset = 600,
      rail = 640,
      extendedRail = 1100,
      twoPane = 900;
}

abstract final class CaMotion {
  static const quick = Duration(milliseconds: 160);
  static const standard = Duration(milliseconds: 210);
  static const curve = Curves.easeOutCubic;
  static Duration of(BuildContext context, Duration d) =>
      MediaQuery.disableAnimationsOf(context) ? Duration.zero : d;
}

const checkAdminName = 'CheckAdmin';
const checkAdminSupportEmail = 'Support@alielhassan.com';

const checkAdminBrand = ChecklistBrand(
  id: 'admin',
  primary: Color(0xFF1B2430),
  accent: Color(0xFF2F4E73),
  accentSoft: Color(0xFFE3EAF2),
  accentDeep: Color(0xFF213953),
  onAccent: Color(0xFFFFFFFF),
  surface: Color(0xFFFFFFFF),
  ink: Color(0xFF1B2430),
  inkMuted: Color(0xFF586374),
  borderLight: Color(0xFFD9DEE4),
  iconWellTop: Color(0xFFE8EEFC),
  iconWellBottom: Color(0xFFD5E0FB),
  iconGlyph: Color(0xFF1F4FD8),
);
