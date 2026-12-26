import 'package:material_ui/material_ui.dart';
import '../theme/kenda_colors.dart';
import '../theme/kenda_palette.dart';
import '../theme/kenda_theme.dart';
import '../theme/kenda_typography.dart';
import 'kenda_press_scale.dart';

enum KendaButtonVariant { primaryWhite, dark, red, purple, ghost }

/// Full-pill button (`9999px`) matching Stitch button-primary specs, theme-aware via KendaPalette.
class KendaPillButton extends StatelessWidget {
  const KendaPillButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.variant = KendaButtonVariant.primaryWhite,
    this.leading,
    this.trailing,
    this.loading = false,
    this.fullWidth = true,
    this.height = 56,
    this.enabled = true,
  });

  final String label;
  final VoidCallback? onPressed;
  final KendaButtonVariant variant;
  final Widget? leading;
  final Widget? trailing;
  final bool loading;
  final bool fullWidth;
  final double height;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final p = context.kenda;
    final isDisabled = !enabled || onPressed == null || loading;
    final (bg, fg, border) = switch (variant) {
      KendaButtonVariant.primaryWhite => (
          p.inverseBg,
          p.inverseFg,
          null,
        ),
      KendaButtonVariant.dark => (
          p.bgSurfaceElevated,
          p.textPrimary,
          BorderSide(color: p.borderSubtle),
        ),
      KendaButtonVariant.red => (
          p.brandPrimary,
          KendaColors.onPrimary,
          null,
        ),
      KendaButtonVariant.purple => (
          p.actionMute,
          KendaColors.onTertiary,
          null,
        ),
      KendaButtonVariant.ghost => (
          Colors.transparent,
          p.textPrimary,
          BorderSide(color: p.textPrimary.withValues(alpha: 0.25)),
        ),
    };

    final child = AnimatedOpacity(
      opacity: isDisabled ? 0.45 : 1.0,
      duration: KendaMotion.stateChange,
      child: Container(
        width: fullWidth ? double.infinity : null,
        height: height,
        padding: const EdgeInsets.symmetric(horizontal: 24),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(KendaRadii.full),
          border: border != null ? Border.fromBorderSide(border) : null,
        ),
        child: Row(
          mainAxisSize: fullWidth ? MainAxisSize.max : MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (loading)
              SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2.5,
                  color: fg,
                ),
              )
            else ...[
              if (leading != null) ...[
                leading!,
                const SizedBox(width: 10),
              ],
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: KendaTypography.titleLg(fg),
                ),
              ),
              if (trailing != null) ...[
                const SizedBox(width: 8),
                trailing!,
              ],
            ],
          ],
        ),
      ),
    );

    if (isDisabled) return child;
    return KendaPressScale(
      onTap: onPressed,
      pressedScale: 0.98,
      semanticLabel: label,
      child: child,
    );
  }
}

/// Circular icon button used in top bars, live call controls, and quick actions.
class KendaIconButton extends StatelessWidget {
  const KendaIconButton({
    super.key,
    required this.icon,
    required this.onPressed,
    this.backgroundColor,
    this.iconColor,
    this.size = 44,
    this.iconSize = 22,
    this.borderColor,
    this.tooltip,
  });

  final IconData icon;
  final VoidCallback? onPressed;
  final Color? backgroundColor;
  final Color? iconColor;
  final double size;
  final double iconSize;
  final Color? borderColor;
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    final p = context.kenda;
    final btn = KendaPressScale(
      onTap: onPressed,
      pressedScale: 0.92,
      semanticLabel: tooltip,
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: backgroundColor ?? p.bgSurface,
          shape: BoxShape.circle,
          border: borderColor != null ? Border.all(color: borderColor!) : null,
        ),
        child: Icon(icon, color: iconColor ?? p.textPrimary, size: iconSize),
      ),
    );
    if (tooltip != null) {
      return Tooltip(message: tooltip!, child: btn);
    }
    return btn;
  }
}
