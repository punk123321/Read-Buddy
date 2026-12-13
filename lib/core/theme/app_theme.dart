import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

@immutable
class RbColors extends ThemeExtension<RbColors> {
  const RbColors({
    required this.background,
    required this.surface,
    required this.surfaceWarm,
    required this.border,
    required this.text,
    required this.muted,
    required this.primary,
    required this.primarySoft,
    required this.highlight,
    required this.blue,
    required this.blueSoft,
    required this.green,
    required this.greenSoft,
    required this.purple,
    required this.purpleSoft,
    required this.amber,
    required this.amberSoft,
    required this.coral,
    required this.coralSoft,
    required this.stressPill,
  });

  final Color background, surface, surfaceWarm, border, text, muted, primary;
  final Color primarySoft, highlight, blue, blueSoft, green, greenSoft;
  final Color purple, purpleSoft, amber, amberSoft, coral, coralSoft;
  final Color stressPill;

  static const light = RbColors(
    background: Color(0xFFFFFBF4),
    surface: Color(0xFFFFFFFF),
    surfaceWarm: Color(0xFFFFF6EB),
    border: Color(0xFFEFE7DB),
    text: Color(0xFF1F2937),
    muted: Color(0xFF6B7280),
    primary: Color(0xFFFF7A2F),
    primarySoft: Color(0xFFFFF1E6),
    highlight: Color(0xFFFFE2BE),
    blue: Color(0xFF2F80ED),
    blueSoft: Color(0xFFEAF3FF),
    green: Color(0xFF1FA968),
    greenSoft: Color(0xFFE8F8F0),
    purple: Color(0xFF7C4DFF),
    purpleSoft: Color(0xFFF2ECFF),
    amber: Color(0xFFB45309),
    amberSoft: Color(0xFFFEF3C7),
    coral: Color(0xFFB91C1C),
    coralSoft: Color(0xFFFEE2E2),
    stressPill: Color(0xFFFFE8D1),
  );

  static const dark = RbColors(
    background: Color(0xFF181614),
    surface: Color(0xFF24201D),
    surfaceWarm: Color(0xFF2E2823),
    border: Color(0xFF38322C),
    text: Color(0xFFFAF5EC),
    muted: Color(0xFFB5ABA0),
    primary: Color(0xFFFF9452),
    primarySoft: Color(0xFF3B2A1F),
    highlight: Color(0xFF5A3D22),
    blue: Color(0xFF6AA8F7),
    blueSoft: Color(0xFF1C2A3D),
    green: Color(0xFF4CCB8D),
    greenSoft: Color(0xFF173026),
    purple: Color(0xFFA98BFF),
    purpleSoft: Color(0xFF2B2342),
    amber: Color(0xFFFBBF24),
    amberSoft: Color(0xFF3A2E12),
    coral: Color(0xFFF87171),
    coralSoft: Color(0xFF3D2020),
    stressPill: Color(0xFF4A321E),
  );

  @override
  RbColors copyWith() => this;

  @override
  RbColors lerp(covariant RbColors? other, double t) =>
      other == null || t < 0.5 ? this : other;
}

extension RbContext on BuildContext {
  RbColors get rb => Theme.of(this).extension<RbColors>()!;
}

/// Burmese UI text with tall line height so stacked marks never clip.
TextStyle mm(
  double size, {
  FontWeight weight = FontWeight.w400,
  Color? color,
  double height = 1.6,
}) =>
    TextStyle(
      fontFamily: 'NotoSansMyanmar',
      fontFamilyFallback: const ['Nunito'],
      fontSize: size,
      fontWeight: weight,
      color: color,
      height: height,
    );

/// Rounded kid-friendly English reading text.
TextStyle en(
  double size, {
  FontWeight weight = FontWeight.w700,
  Color? color,
  double height = 1.8,
}) =>
    TextStyle(
      fontFamily: 'Nunito',
      fontFamilyFallback: const ['NotoSansMyanmar'],
      fontSize: size,
      fontWeight: weight,
      color: color,
      height: height,
      letterSpacing: 0.2,
    );

ThemeData buildTheme(bool dark) {
  final c = dark ? RbColors.dark : RbColors.light;
  final base = ThemeData(
    useMaterial3: true,
    brightness: dark ? Brightness.dark : Brightness.light,
    fontFamily: 'NotoSansMyanmar',
    fontFamilyFallback: const ['Nunito'],
    colorScheme: ColorScheme.fromSeed(
      seedColor: c.primary,
      brightness: dark ? Brightness.dark : Brightness.light,
    ).copyWith(primary: c.primary, surface: c.surface, onSurface: c.text),
  );
  final overlay =
      (dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark).copyWith(
    statusBarColor: Colors.transparent,
    systemNavigationBarColor: c.surface,
    systemNavigationBarIconBrightness:
        dark ? Brightness.light : Brightness.dark,
  );
  return base.copyWith(
    scaffoldBackgroundColor: c.background,
    extensions: [c],
    appBarTheme: AppBarTheme(
      backgroundColor: c.background,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      systemOverlayStyle: overlay,
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: c.surface,
      surfaceTintColor: Colors.transparent,
      indicatorColor: c.primarySoft,
      height: 76,
      labelTextStyle: WidgetStateProperty.resolveWith((states) => mm(
            12,
            weight: states.contains(WidgetState.selected)
                ? FontWeight.w700
                : FontWeight.w400,
            color: states.contains(WidgetState.selected) ? c.primary : c.muted,
            height: 1.55,
          )),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      contentTextStyle: mm(14, color: c.background),
      backgroundColor: c.text,
      actionTextColor: c.primary,
    ),
  );
}
