import 'package:material_ui/material_ui.dart';
import 'kenda_colors.dart';
import 'kenda_palette.dart';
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
  static const Duration pageTransition = Duration(milliseconds: 220);
  static const Duration surfaceEnter = Duration(milliseconds: 250);
  static const Duration surfaceExit = Duration(milliseconds: 150);
  static const Curve stateCurve = Curves.easeOut;
  static const Curve enterCurve = Cubic(0.2, 0, 0, 1);
  static const Curve exitCurve = Cubic(0.3, 0, 1, 1);
}

/// Smooth fade-slide transition (220ms) that respects `MediaQuery.disableAnimations`.
class KendaFadeSlideTransitionsBuilder extends PageTransitionsBuilder {
  const KendaFadeSlideTransitionsBuilder();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) {
      return child;
    }
    final curved = CurvedAnimation(
      parent: animation,
      curve: KendaMotion.enterCurve,
      reverseCurve: KendaMotion.exitCurve,
    );
    return FadeTransition(
      opacity: curved,
      child: SlideTransition(
        position: Tween<Offset>(
          begin: const Offset(0.035, 0),
          end: Offset.zero,
        ).animate(curved),
        child: child,
      ),
    );
  }
}

class KendaTheme {
  KendaTheme._();

  static const PageTransitionsTheme _pageTransitions = PageTransitionsTheme(
    builders: {
      TargetPlatform.android: KendaFadeSlideTransitionsBuilder(),
      TargetPlatform.iOS: KendaFadeSlideTransitionsBuilder(),
      TargetPlatform.linux: KendaFadeSlideTransitionsBuilder(),
      TargetPlatform.macOS: KendaFadeSlideTransitionsBuilder(),
      TargetPlatform.windows: KendaFadeSlideTransitionsBuilder(),
      TargetPlatform.fuchsia: KendaFadeSlideTransitionsBuilder(),
    },
  );

  static ThemeData get dark => darkWith('red');
  static ThemeData get light => lightWith('red');

  static ThemeData darkWith(String accentId) {
    final palette = KendaPalette.dark(accentId);
    final accent = KendaAccentPreset.fromId(accentId);
    final scheme = ColorScheme.dark(
      primary: palette.brandPrimary,
      onPrimary: KendaColors.onPrimary,
      primaryContainer: accent.darkContainer,
      onPrimaryContainer: KendaColors.onPrimary,
      secondary: palette.statusOnline,
      onSecondary: KendaColors.onSecondary,
      secondaryContainer: KendaColors.secondaryContainer,
      onSecondaryContainer: KendaColors.onSecondary,
      tertiary: palette.actionMute,
      onTertiary: KendaColors.onTertiary,
      tertiaryContainer: KendaColors.tertiaryContainer,
      onTertiaryContainer: KendaColors.onTertiary,
      error: palette.danger,
      onError: const Color(0xFFFFFFFF),
      errorContainer: KendaColors.errorContainer,
      onErrorContainer: KendaColors.onErrorContainer,
      surface: palette.bgCanvas,
      onSurface: palette.textPrimary,
      onSurfaceVariant: palette.textSecondary,
      outline: KendaColors.outline,
      outlineVariant: palette.borderSubtle,
      surfaceContainerLowest: palette.bgCanvas,
      surfaceContainerLow: KendaColors.surfaceLow,
      surfaceContainer: palette.bgSurface,
      surfaceContainerHigh: palette.bgSurfaceElevated,
      surfaceContainerHighest: KendaColors.surfaceHighest,
      inverseSurface: palette.inverseBg,
      onInverseSurface: palette.inverseFg,
      inversePrimary: palette.brandPrimary,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: scheme,
      extensions: [palette],
      pageTransitionsTheme: _pageTransitions,
      scaffoldBackgroundColor: palette.bgCanvas,
      canvasColor: palette.bgSurface,
      textTheme: KendaTypography.darkTextTheme,
      splashColor: Colors.white10,
      highlightColor: Colors.white10,
      dividerColor: palette.borderSubtle,
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: palette.bgSurface,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(KendaRadii.xl),
          ),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: palette.bgSurface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(KendaRadii.lg),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: palette.bgSurfaceElevated,
        hintStyle: KendaTypography.bodyLg(palette.textSecondary),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(KendaRadii.md),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(KendaRadii.md),
          borderSide: BorderSide(color: palette.borderSubtle),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(KendaRadii.md),
          borderSide: BorderSide(color: palette.brandPrimary, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(KendaRadii.md),
          borderSide: BorderSide(color: palette.danger),
        ),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((_) => Colors.white),
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return palette.statusOnline;
          }
          return KendaColors.surfaceHighest;
        }),
        trackOutlineColor: WidgetStateProperty.all(Colors.transparent),
      ),
    );
  }

  static ThemeData lightWith(String accentId) {
    final palette = KendaPalette.light(accentId);
    final accent = KendaAccentPreset.fromId(accentId);
    final scheme = ColorScheme.light(
      primary: palette.brandPrimary,
      onPrimary: KendaColors.onPrimary,
      primaryContainer: accent.darkContainer,
      onPrimaryContainer: KendaColors.onPrimary,
      secondary: palette.statusOnline,
      onSecondary: Colors.white,
      secondaryContainer: const Color(0xFFDCFCE7),
      onSecondaryContainer: const Color(0xFF14532D),
      tertiary: palette.actionMute,
      onTertiary: KendaColors.onTertiary,
      tertiaryContainer: const Color(0xFFEDE9FE),
      onTertiaryContainer: const Color(0xFF4C1D95),
      error: palette.danger,
      onError: Colors.white,
      errorContainer: const Color(0xFFFEE2E2),
      onErrorContainer: const Color(0xFF7F1D1D),
      surface: palette.bgCanvas,
      onSurface: palette.textPrimary,
      onSurfaceVariant: palette.textSecondary,
      outline: const Color(0xFF8E8E98),
      outlineVariant: palette.borderSubtle,
      surfaceContainerLowest: palette.bgSurface,
      surfaceContainerLow: const Color(0xFFF9F9FC),
      surfaceContainer: palette.bgSurface,
      surfaceContainerHigh: palette.bgSurfaceElevated,
      surfaceContainerHighest: const Color(0xFFDFDFE8),
      inverseSurface: palette.inverseBg,
      onInverseSurface: palette.inverseFg,
      inversePrimary: palette.brandPrimary,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      colorScheme: scheme,
      extensions: [palette],
      pageTransitionsTheme: _pageTransitions,
      scaffoldBackgroundColor: palette.bgCanvas,
      canvasColor: palette.bgSurface,
      textTheme: KendaTypography.lightTextTheme,
      splashColor: Colors.black12,
      highlightColor: Colors.black12,
      dividerColor: palette.borderSubtle,
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: palette.bgSurface,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(KendaRadii.xl),
          ),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: palette.bgSurface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(KendaRadii.lg),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: palette.bgSurface,
        hintStyle: KendaTypography.bodyLg(palette.textSecondary),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(KendaRadii.md),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(KendaRadii.md),
          borderSide: BorderSide(color: palette.borderSubtle),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(KendaRadii.md),
          borderSide: BorderSide(color: palette.brandPrimary, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(KendaRadii.md),
          borderSide: BorderSide(color: palette.danger),
        ),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((_) => Colors.white),
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return palette.statusOnline;
          }
          return const Color(0xFFCFCFD9);
        }),
        trackOutlineColor: WidgetStateProperty.all(Colors.transparent),
      ),
    );
  }
}
