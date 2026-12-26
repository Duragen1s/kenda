import 'package:material_ui/material_ui.dart';
import '../theme/kenda_palette.dart';
import '../theme/kenda_theme.dart';

/// Squircle sheet container (`28px–36px` corners), theme-aware via KendaPalette.
class KendaSquircleSheet extends StatelessWidget {
  const KendaSquircleSheet({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.fromLTRB(20, 12, 20, 28),
    this.showHandle = true,
    this.backgroundColor,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final bool showHandle;
  final Color? backgroundColor;

  @override
  Widget build(BuildContext context) {
    final p = context.kenda;
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: backgroundColor ?? p.bgSurface,
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(KendaRadii.xl),
        ),
        border: Border(
          top: BorderSide(color: p.borderSubtle),
        ),
      ),
      padding: padding,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (showHandle) ...[
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: p.borderSubtle,
                borderRadius: BorderRadius.circular(KendaRadii.full),
              ),
            ),
            const SizedBox(height: 16),
          ],
          child,
        ],
      ),
    );
  }
}

/// Squircle card container used across Settings, Power Moves, Legal, and Danger Zone.
class KendaSquircleCard extends StatelessWidget {
  const KendaSquircleCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.color,
    this.borderColor,
    this.radius = KendaRadii.lg,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color? color;
  final Color? borderColor;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final p = context.kenda;
    return Container(
      width: double.infinity,
      padding: padding,
      decoration: BoxDecoration(
        color: color ?? p.bgSurface,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: borderColor ?? p.borderSubtle),
      ),
      child: child,
    );
  }
}
