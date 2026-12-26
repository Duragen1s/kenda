import 'package:material_ui/material_ui.dart';

/// Canonical KENDA design color tokens from DESIGN.md & ARCHITECTURE.md.
class KendaColors {
  KendaColors._();

  // Brand Red
  static const Color primary = Color(0xFFD80000);
  static const Color primaryBright = Color(0xFFFF0000);
  static const Color primaryContainer = Color(0xFFB80000);
  static const Color onPrimary = Color(0xFFFFFFFF);

  // Online Green
  static const Color secondary = Color(0xFF32D74B);
  static const Color secondaryContainer = Color(0xFF28CD41);
  static const Color secondaryLightContainer = Color(0xFF248A3D);
  static const Color onSecondary = Color(0xFF000000);

  // Mute Purple
  static const Color tertiary = Color(0xFF7C3AED);
  static const Color tertiaryContainer = Color(0xFF6D28D9);
  static const Color onTertiary = Color(0xFFFFFFFF);

  // Functional Accents
  static const Color accentBlue = Color(0xFF0A84FF);
  static const Color accentYellow = Color(0xFFFFD60A);
  static const Color error = Color(0xFFFF453A);
  static const Color errorLight = Color(0xFFFF3B30);
  static const Color errorContainer = Color(0xFF93000A);
  static const Color onErrorContainer = Color(0xFFFFDAD6);

  // Pure Black & Charcoal Dark Surfaces
  static const Color background = Color(0xFF000000);
  static const Color surface = Color(0xFF000000);
  static const Color surfaceLow = Color(0xFF141414);
  static const Color surfaceContainer = Color(0xFF1C1C1E);
  static const Color surfaceHigh = Color(0xFF2C2C2E);
  static const Color surfaceHighest = Color(0xFF3A3A3C);

  // Text & Borders on Dark
  static const Color onSurface = Color(0xFFFFFFFF);
  static const Color onSurfaceVariant = Color(0xFF98989F);
  static const Color outline = Color(0xFF636366);
  static const Color outlineVariant = Color(0xFF2C2C2E);

  // Inverse (White Pills on Dark)
  static const Color inverseSurface = Color(0xFFFFFFFF);
  static const Color inverseOnSurface = Color(0xFF000000);

  // Light Mode Surfaces (DESIGN.md light palette)
  static const Color lightBackground = Color(0xFFFFFFFF);
  static const Color lightSurfaceLow = Color(0xFFF2F2F7);
  static const Color lightSurfaceContainer = Color(0xFFE5E5EA);
  static const Color lightSurfaceHigh = Color(0xFFD1D1D6);
  static const Color lightSurfaceHighest = Color(0xFFC7C7CC);
  static const Color lightOnSurface = Color(0xFF000000);
  static const Color lightOnSurfaceVariant = Color(0xFF636366);
  static const Color lightOutline = Color(0xFF8E8E93);
  static const Color lightOutlineVariant = Color(0xFFD1D1D6);

  // Home Wallpaper Presets
  static const Map<String, List<Color>> wallpaperPresets = {
    'default': [Color(0xFF000000), Color(0xFF141414)],
    'crimson': [Color(0xFF3A0000), Color(0xFF000000)],
    'violet': [Color(0xFF2E1065), Color(0xFF09090B)],
    'ocean': [Color(0xFF082F49), Color(0xFF000000)],
    'emerald': [Color(0xFF052E16), Color(0xFF000000)],
  };

  // Avatar Preset Palette
  static const List<Color> avatarPalette = [
    Color(0xFF7C3AED),
    Color(0xFFD80000),
    Color(0xFF0A84FF),
    Color(0xFF32D74B),
    Color(0xFFFF9F0A),
    Color(0xFFFF375F),
    Color(0xFF30B0C7),
    Color(0xFF5E5CE6),
  ];

  static Color avatarColorFor(String seed) {
    final hash = seed.codeUnits.fold<int>(0, (acc, c) => acc * 31 + c);
    return avatarPalette[hash.abs() % avatarPalette.length];
  }
}
