import 'package:material_ui/material_ui.dart';
import 'kenda_colors.dart';

/// Named accent color presets supported by KENDA personalization.
class KendaAccentPreset {
  const KendaAccentPreset({
    required this.id,
    required this.label,
    required this.color,
    required this.darkContainer,
  });

  final String id;
  final String label;
  final Color color;
  final Color darkContainer;

  static const KendaAccentPreset red = KendaAccentPreset(
    id: 'red',
    label: 'kenda red',
    color: Color(0xFFD80000),
    darkContainer: Color(0xFFB80000),
  );

  static const KendaAccentPreset blue = KendaAccentPreset(
    id: 'blue',
    label: 'electric blue',
    color: Color(0xFF0A84FF),
    darkContainer: Color(0xFF0060DF),
  );

  static const KendaAccentPreset emerald = KendaAccentPreset(
    id: 'emerald',
    label: 'emerald',
    color: Color(0xFF16A34A),
    darkContainer: Color(0xFF15803D),
  );

  static const KendaAccentPreset purple = KendaAccentPreset(
    id: 'purple',
    label: 'violet',
    color: Color(0xFF7C3AED),
    darkContainer: Color(0xFF6D28D9),
  );

  static const KendaAccentPreset amber = KendaAccentPreset(
    id: 'amber',
    label: 'amber',
    color: Color(0xFFD97706),
    darkContainer: Color(0xFFB45309),
  );

  static const List<KendaAccentPreset> all = [
    red,
    blue,
    emerald,
    purple,
    amber,
  ];

  static KendaAccentPreset fromId(String? id) {
    for (final p in all) {
      if (p.id == id) return p;
    }
    return red;
  }
}

/// Semantic theme extension providing WCAG AA/AAA tokens for Dark & Light modes.
@immutable
class KendaPalette extends ThemeExtension<KendaPalette> {
  const KendaPalette({
    required this.isDark,
    required this.bgCanvas,
    required this.bgSurface,
    required this.bgSurfaceElevated,
    required this.borderSubtle,
    required this.textPrimary,
    required this.textSecondary,
    required this.brandPrimary,
    required this.statusOnline,
    required this.actionMute,
    required this.accentInfo,
    required this.accentWarn,
    required this.inverseBg,
    required this.inverseFg,
    required this.danger,
  });

  final bool isDark;
  final Color bgCanvas;
  final Color bgSurface;
  final Color bgSurfaceElevated;
  final Color borderSubtle;
  final Color textPrimary;
  final Color textSecondary;
  final Color brandPrimary;
  final Color statusOnline;
  final Color actionMute;
  final Color accentInfo;
  final Color accentWarn;
  final Color inverseBg;
  final Color inverseFg;
  final Color danger;

  static KendaPalette dark([String accentId = 'red']) {
    final accent = KendaAccentPreset.fromId(accentId);
    return KendaPalette(
      isDark: true,
      bgCanvas: KendaColors.background,
      bgSurface: KendaColors.surfaceContainer,
      bgSurfaceElevated: KendaColors.surfaceHigh,
      borderSubtle: KendaColors.outlineVariant,
      textPrimary: KendaColors.onSurface,
      textSecondary: const Color(0xFFA8A8B3),
      brandPrimary: accent.color,
      statusOnline: KendaColors.secondary,
      actionMute: KendaColors.tertiary,
      accentInfo: KendaColors.accentBlue,
      accentWarn: KendaColors.accentYellow,
      inverseBg: KendaColors.inverseSurface,
      inverseFg: KendaColors.inverseOnSurface,
      danger: KendaColors.error,
    );
  }

  static KendaPalette light([String accentId = 'red']) {
    final accent = KendaAccentPreset.fromId(accentId);
    return KendaPalette(
      isDark: false,
      bgCanvas: const Color(0xFFF6F6F9),
      bgSurface: const Color(0xFFFFFFFF),
      bgSurfaceElevated: const Color(0xFFECECF2),
      borderSubtle: const Color(0xFFD9D9E3),
      textPrimary: const Color(0xFF0A0A0D),
      textSecondary: const Color(0xFF52525B),
      brandPrimary: accent.color,
      statusOnline: const Color(0xFF15803D),
      actionMute: const Color(0xFF6D28D9),
      accentInfo: const Color(0xFF0066CC),
      accentWarn: const Color(0xFFB45309),
      inverseBg: const Color(0xFF0A0A0D),
      inverseFg: const Color(0xFFFFFFFF),
      danger: const Color(0xFFDC2626),
    );
  }

  @override
  KendaPalette copyWith({
    bool? isDark,
    Color? bgCanvas,
    Color? bgSurface,
    Color? bgSurfaceElevated,
    Color? borderSubtle,
    Color? textPrimary,
    Color? textSecondary,
    Color? brandPrimary,
    Color? statusOnline,
    Color? actionMute,
    Color? accentInfo,
    Color? accentWarn,
    Color? inverseBg,
    Color? inverseFg,
    Color? danger,
  }) {
    return KendaPalette(
      isDark: isDark ?? this.isDark,
      bgCanvas: bgCanvas ?? this.bgCanvas,
      bgSurface: bgSurface ?? this.bgSurface,
      bgSurfaceElevated: bgSurfaceElevated ?? this.bgSurfaceElevated,
      borderSubtle: borderSubtle ?? this.borderSubtle,
      textPrimary: textPrimary ?? this.textPrimary,
      textSecondary: textSecondary ?? this.textSecondary,
      brandPrimary: brandPrimary ?? this.brandPrimary,
      statusOnline: statusOnline ?? this.statusOnline,
      actionMute: actionMute ?? this.actionMute,
      accentInfo: accentInfo ?? this.accentInfo,
      accentWarn: accentWarn ?? this.accentWarn,
      inverseBg: inverseBg ?? this.inverseBg,
      inverseFg: inverseFg ?? this.inverseFg,
      danger: danger ?? this.danger,
    );
  }

  @override
  KendaPalette lerp(ThemeExtension<KendaPalette>? other, double t) {
    if (other is! KendaPalette) return this;
    return KendaPalette(
      isDark: t < 0.5 ? isDark : other.isDark,
      bgCanvas: Color.lerp(bgCanvas, other.bgCanvas, t)!,
      bgSurface: Color.lerp(bgSurface, other.bgSurface, t)!,
      bgSurfaceElevated:
          Color.lerp(bgSurfaceElevated, other.bgSurfaceElevated, t)!,
      borderSubtle: Color.lerp(borderSubtle, other.borderSubtle, t)!,
      textPrimary: Color.lerp(textPrimary, other.textPrimary, t)!,
      textSecondary: Color.lerp(textSecondary, other.textSecondary, t)!,
      brandPrimary: Color.lerp(brandPrimary, other.brandPrimary, t)!,
      statusOnline: Color.lerp(statusOnline, other.statusOnline, t)!,
      actionMute: Color.lerp(actionMute, other.actionMute, t)!,
      accentInfo: Color.lerp(accentInfo, other.accentInfo, t)!,
      accentWarn: Color.lerp(accentWarn, other.accentWarn, t)!,
      inverseBg: Color.lerp(inverseBg, other.inverseBg, t)!,
      inverseFg: Color.lerp(inverseFg, other.inverseFg, t)!,
      danger: Color.lerp(danger, other.danger, t)!,
    );
  }
}

extension KendaPaletteContext on BuildContext {
  KendaPalette get kenda {
    final ext = Theme.of(this).extension<KendaPalette>();
    if (ext != null) return ext;
    return Theme.of(this).brightness == Brightness.dark
        ? KendaPalette.dark()
        : KendaPalette.light();
  }
}
