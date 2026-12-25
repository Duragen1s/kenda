import 'package:material_ui/material_ui.dart';
import '../theme/kenda_colors.dart';
import '../theme/kenda_theme.dart';

/// Charcoal `#1C1C1E` squircle sheet container (`28px–36px` corners).
class KendaSquircleSheet extends StatelessWidget {
  const KendaSquircleSheet({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.fromLTRB(20, 12, 20, 28),
    this.showHandle = true,
    this.backgroundColor = KendaColors.surfaceContainer,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final bool showHandle;
  final Color backgroundColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(KendaRadii.xl),
        ),
        border: const Border(
          top: BorderSide(color: KendaColors.outlineVariant),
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
                color: KendaColors.surfaceHighest,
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
    this.color = KendaColors.surfaceContainer,
    this.borderColor = KendaColors.outlineVariant,
    this.radius = KendaRadii.lg,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color color;
  final Color borderColor;
  final double radius;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: padding,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: borderColor),
      ),
      child: child,
    );
  }
}
