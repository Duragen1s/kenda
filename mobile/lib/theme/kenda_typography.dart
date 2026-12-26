import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';
import 'kenda_colors.dart';

/// Typography scale matching DESIGN.md: Rubik (display), Inter (body/UI), Space Mono (PIN).
/// Falls back cleanly to system fonts when runtime fetching is disabled (tests / offline).
class KendaTypography {
  KendaTypography._();

  static TextStyle _rubik({
    required double fontSize,
    required FontWeight fontWeight,
    required double height,
    double letterSpacing = 0,
    Color color = KendaColors.onSurface,
  }) {
    if (GoogleFonts.config.allowRuntimeFetching) {
      try {
        return GoogleFonts.rubik(
          fontSize: fontSize,
          fontWeight: fontWeight,
          height: height / fontSize,
          letterSpacing: letterSpacing,
          color: color,
        );
      } catch (_) {}
    }
    return TextStyle(
      fontFamily: 'Rubik',
      fontFamilyFallback: const ['Roboto', 'sans-serif'],
      fontSize: fontSize,
      fontWeight: fontWeight,
      height: height / fontSize,
      letterSpacing: letterSpacing,
      color: color,
    );
  }

  static TextStyle _inter({
    required double fontSize,
    required FontWeight fontWeight,
    required double height,
    double letterSpacing = 0,
    Color color = KendaColors.onSurface,
  }) {
    if (GoogleFonts.config.allowRuntimeFetching) {
      try {
        return GoogleFonts.inter(
          fontSize: fontSize,
          fontWeight: fontWeight,
          height: height / fontSize,
          letterSpacing: letterSpacing,
          color: color,
        );
      } catch (_) {}
    }
    return TextStyle(
      fontFamily: 'Inter',
      fontFamilyFallback: const ['Roboto', 'sans-serif'],
      fontSize: fontSize,
      fontWeight: fontWeight,
      height: height / fontSize,
      letterSpacing: letterSpacing,
      color: color,
    );
  }

  static TextStyle _mono({
    required double fontSize,
    required FontWeight fontWeight,
    required double height,
    double letterSpacing = 0.5,
    Color color = KendaColors.onSurface,
  }) {
    if (GoogleFonts.config.allowRuntimeFetching) {
      try {
        return GoogleFonts.spaceMono(
          fontSize: fontSize,
          fontWeight: fontWeight,
          height: height / fontSize,
          letterSpacing: letterSpacing,
          color: color,
        );
      } catch (_) {}
    }
    return TextStyle(
      fontFamily: 'Space Mono',
      fontFamilyFallback: const ['monospace'],
      fontSize: fontSize,
      fontWeight: fontWeight,
      height: height / fontSize,
      letterSpacing: letterSpacing,
      color: color,
    );
  }

  // Display / Headlines (Rubik)
  static TextStyle displayLg([Color color = KendaColors.onSurface]) => _rubik(
        fontSize: 40,
        fontWeight: FontWeight.w800,
        height: 44,
        letterSpacing: -0.5,
        color: color,
      );

  static TextStyle displayLgMobile([Color color = KendaColors.onSurface]) =>
      _rubik(
        fontSize: 32,
        fontWeight: FontWeight.w800,
        height: 36,
        letterSpacing: -0.4,
        color: color,
      );

  static TextStyle headlineLg([Color color = KendaColors.onSurface]) => _rubik(
        fontSize: 32,
        fontWeight: FontWeight.w700,
        height: 38,
        letterSpacing: -0.3,
        color: color,
      );

  static TextStyle headlineLgMobile([Color color = KendaColors.onSurface]) =>
      _rubik(
        fontSize: 26,
        fontWeight: FontWeight.w700,
        height: 30,
        letterSpacing: -0.3,
        color: color,
      );

  static TextStyle headlineMd([Color color = KendaColors.onSurface]) => _rubik(
        fontSize: 20,
        fontWeight: FontWeight.w700,
        height: 26,
        letterSpacing: -0.2,
        color: color,
      );

  static TextStyle titleLg([Color color = KendaColors.onSurface]) => _rubik(
        fontSize: 18,
        fontWeight: FontWeight.w700,
        height: 24,
        color: color,
      );

  static TextStyle titleMd([Color color = KendaColors.onSurface]) => _rubik(
        fontSize: 16,
        fontWeight: FontWeight.w700,
        height: 22,
        color: color,
      );

  static TextStyle labelLg([Color color = KendaColors.onSurface]) => _rubik(
        fontSize: 15,
        fontWeight: FontWeight.w700,
        height: 20,
        color: color,
      );

  // Body & UI Labels (Inter)
  static TextStyle bodyLg([Color color = KendaColors.onSurface]) => _inter(
        fontSize: 16,
        fontWeight: FontWeight.w500,
        height: 24,
        color: color,
      );

  static TextStyle bodyMd([Color color = KendaColors.onSurface]) => _inter(
        fontSize: 14,
        fontWeight: FontWeight.w500,
        height: 20,
        color: color,
      );

  static TextStyle bodySm([Color color = KendaColors.onSurface]) => _inter(
        fontSize: 12,
        fontWeight: FontWeight.w500,
        height: 16,
        letterSpacing: 0.1,
        color: color,
      );

  static TextStyle labelMd([Color color = KendaColors.onSurface]) => _inter(
        fontSize: 13,
        fontWeight: FontWeight.w600,
        height: 16,
        letterSpacing: 0.1,
        color: color,
      );

  static TextStyle labelSm([Color color = KendaColors.onSurface]) => _inter(
        fontSize: 12,
        fontWeight: FontWeight.w600,
        height: 14,
        letterSpacing: 0.2,
        color: color,
      );

  // Monospace PINs (Space Mono)
  static TextStyle monoLg([Color color = KendaColors.onSurface]) => _mono(
        fontSize: 24,
        fontWeight: FontWeight.w700,
        height: 32,
        letterSpacing: 2.0,
        color: color,
      );

  static TextStyle monoMd([Color color = KendaColors.onSurface]) => _mono(
        fontSize: 13,
        fontWeight: FontWeight.w700,
        height: 18,
        letterSpacing: 0.5,
        color: color,
      );

  static TextTheme get darkTextTheme => TextTheme(
        displayLarge: displayLg(),
        displayMedium: displayLgMobile(),
        headlineLarge: headlineLg(),
        headlineMedium: headlineLgMobile(),
        headlineSmall: headlineMd(),
        titleLarge: titleLg(),
        titleMedium: titleMd(),
        bodyLarge: bodyLg(),
        bodyMedium: bodyMd(),
        bodySmall: bodySm(),
        labelLarge: labelLg(),
        labelMedium: labelMd(),
        labelSmall: labelSm(),
      );

  static TextTheme get lightTextTheme => TextTheme(
        displayLarge: displayLg(KendaColors.lightOnSurface),
        displayMedium: displayLgMobile(KendaColors.lightOnSurface),
        headlineLarge: headlineLg(KendaColors.lightOnSurface),
        headlineMedium: headlineLgMobile(KendaColors.lightOnSurface),
        headlineSmall: headlineMd(KendaColors.lightOnSurface),
        titleLarge: titleLg(KendaColors.lightOnSurface),
        titleMedium: titleMd(KendaColors.lightOnSurface),
        bodyLarge: bodyLg(KendaColors.lightOnSurface),
        bodyMedium: bodyMd(KendaColors.lightOnSurface),
        bodySmall: bodySm(KendaColors.lightOnSurfaceVariant),
        labelLarge: labelLg(KendaColors.lightOnSurface),
        labelMedium: labelMd(KendaColors.lightOnSurface),
        labelSmall: labelSm(KendaColors.lightOnSurfaceVariant),
      );
}
