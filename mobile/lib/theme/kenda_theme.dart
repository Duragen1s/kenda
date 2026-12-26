import 'package:material_ui/material_ui.dart';
import 'kenda_colors.dart';
import 'kenda_typography.dart';

/// Spacing, radii, motion curves, and Material 3 ThemeData for KENDA.
class KendaSpacing {
  KendaSpacing._();
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 16;
  static const double lg = 24;
  static const double xl = 32;
  static const double section = 40;
  static const double pageMargin = 20;
}

class KendaRadii {
  KendaRadii._();
  static const double sm = 8;
  static const double base = 16;
  static const double md = 20;
  static const double lg = 28;
  static const double xl = 36;
  static const double full = 9999;
}

class KendaMotion {
  KendaMotion._();
  static const Duration stateChange = Duration(milliseconds: 100);
  static const Duration surfaceEnter = Duration(milliseconds: 250);
  static const Duration surfaceExit = Duration(milliseconds: 150);
  static const Curve stateCurve = Curves.easeOut;
  static const Curve enterCurve = Cubic(0.2, 0, 0, 1);
  static const Curve exitCurve = Cubic(0.3, 0, 1, 1);
}

class KendaTheme {
  KendaTheme._();

  static ThemeData get dark {
    const scheme = ColorScheme.dark(
      primary: KendaColors.primary,
      onPrimary: KendaColors.onPrimary,
      primaryContainer: KendaColors.primaryContainer,
      onPrimaryContainer: KendaColors.onPrimary,
      secondary: KendaColors.secondary,
      onSecondary: KendaColors.onSecondary,
      secondaryContainer: KendaColors.secondaryContainer,
      onSecondaryContainer: KendaColors.onSecondary,
      tertiary: KendaColors.tertiary,
      onTertiary: KendaColors.onTertiary,
      tertiaryContainer: KendaColors.tertiaryContainer,
      onTertiaryContainer: KendaColors.onTertiary,
      error: KendaColors.error,
      onError: Color(0xFF242424),
      errorContainer: KendaColors.errorContainer,
      onErrorContainer: KendaColors.onErrorContainer,
      surface: KendaColors.surface,
      onSurface: KendaColors.onSurface,
      onSurfaceVariant: KendaColors.onSurfaceVariant,
      outline: KendaColors.outline,
      outlineVariant: KendaColors.outlineVariant,
      surfaceContainerLowest: KendaColors.background,
      surfaceContainerLow: KendaColors.surfaceLow,
      surfaceContainer: KendaColors.surfaceContainer,
      surfaceContainerHigh: KendaColors.surfaceHigh,
      surfaceContainerHighest: KendaColors.surfaceHighest,
      inverseSurface: KendaColors.inverseSurface,
      onInverseSurface: KendaColors.inverseOnSurface,
      inversePrimary: KendaColors.primary,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: scheme,
      scaffoldBackgroundColor: KendaColors.background,
      canvasColor: KendaColors.surfaceContainer,
      textTheme: KendaTypography.darkTextTheme,
      splashColor: Colors.white10,
      highlightColor: Colors.white10,
      dividerColor: KendaColors.outlineVariant,
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: KendaColors.surfaceContainer,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(KendaRadii.xl),
          ),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: KendaColors.surfaceContainer,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(KendaRadii.lg),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: KendaColors.surfaceHigh,
        hintStyle: KendaTypography.bodyLg(KendaColors.onSurfaceVariant),
        contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(KendaRadii.md),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(KendaRadii.md),
          borderSide: const BorderSide(color: KendaColors.outlineVariant),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(KendaRadii.md),
          borderSide: const BorderSide(color: KendaColors.onSurface, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(KendaRadii.md),
          borderSide: const BorderSide(color: KendaColors.error),
        ),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
          (states) => KendaColors.onSurface,
        ),
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return KendaColors.secondary;
          }
          return KendaColors.surfaceHighest;
        }),
        trackOutlineColor: WidgetStateProperty.all(Colors.transparent),
      ),
    );
  }

  static ThemeData get light {
    const scheme = ColorScheme.light(
      primary: KendaColors.primary,
      onPrimary: KendaColors.onPrimary,
      primaryContainer: KendaColors.primaryContainer,
      onPrimaryContainer: KendaColors.onPrimary,
      secondary: KendaColors.secondary,
      onSecondary: KendaColors.onSecondary,
      secondaryContainer: KendaColors.secondaryLightContainer,
      onSecondaryContainer: Color(0xFF0A0A0A),
      tertiary: KendaColors.tertiary,
      onTertiary: KendaColors.onTertiary,
      tertiaryContainer: KendaColors.tertiaryContainer,
      onTertiaryContainer: KendaColors.onTertiary,
      error: KendaColors.errorLight,
      onError: Color(0xFF212121),
      errorContainer: Color(0xFFFFDAD6),
      onErrorContainer: KendaColors.errorContainer,
      surface: KendaColors.lightBackground,
      onSurface: KendaColors.lightOnSurface,
      onSurfaceVariant: KendaColors.lightOnSurfaceVariant,
      outline: KendaColors.lightOutline,
      outlineVariant: KendaColors.lightOutlineVariant,
      surfaceContainerLowest: KendaColors.lightBackground,
      surfaceContainerLow: KendaColors.lightSurfaceLow,
      surfaceContainer: KendaColors.lightSurfaceContainer,
      surfaceContainerHigh: KendaColors.lightSurfaceHigh,
      surfaceContainerHighest: KendaColors.lightSurfaceHighest,
      inverseSurface: KendaColors.background,
      onInverseSurface: KendaColors.onSurface,
      inversePrimary: KendaColors.primary,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      colorScheme: scheme,
      scaffoldBackgroundColor: KendaColors.lightBackground,
      canvasColor: KendaColors.lightSurfaceContainer,
      textTheme: KendaTypography.lightTextTheme,
      splashColor: Colors.black12,
      highlightColor: Colors.black12,
      dividerColor: KendaColors.lightOutlineVariant,
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: KendaColors.lightBackground,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(KendaRadii.xl),
          ),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: KendaColors.lightBackground,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(KendaRadii.lg),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: KendaColors.lightSurfaceLow,
        hintStyle: KendaTypography.bodyLg(KendaColors.lightOnSurfaceVariant),
        contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(KendaRadii.md),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(KendaRadii.md),
          borderSide: const BorderSide(color: KendaColors.lightOutlineVariant),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(KendaRadii.md),
          borderSide:
              const BorderSide(color: KendaColors.lightOnSurface, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(KendaRadii.md),
          borderSide: const BorderSide(color: KendaColors.errorLight),
        ),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
          (states) => KendaColors.onPrimary,
        ),
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return KendaColors.secondary;
          }
          return KendaColors.lightSurfaceHighest;
        }),
        trackOutlineColor: WidgetStateProperty.all(Colors.transparent),
      ),
    );
  }
}
