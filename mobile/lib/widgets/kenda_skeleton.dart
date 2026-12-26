import 'package:material_ui/material_ui.dart';
import '../theme/kenda_palette.dart';
import '../theme/kenda_theme.dart';

/// Shimmer placeholder card that respects `MediaQuery.disableAnimations`.
class KendaSkeleton extends StatefulWidget {
  const KendaSkeleton({
    super.key,
    this.width = double.infinity,
    this.height = 68,
    this.radius = KendaRadii.lg,
  });

  final double width;
  final double height;
  final double radius;

  @override
  State<KendaSkeleton> createState() => _KendaSkeletonState();
}

class _KendaSkeletonState extends State<KendaSkeleton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.kenda;
    final disableAnim = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (disableAnim) {
      return Container(
        width: widget.width,
        height: widget.height,
        decoration: BoxDecoration(
          color: p.bgSurfaceElevated,
          borderRadius: BorderRadius.circular(widget.radius),
        ),
      );
    }
    return AnimatedBuilder(
      animation: _ctrl,
      builder: (_, _) {
        final c = Color.lerp(
          p.bgSurface,
          p.bgSurfaceElevated,
          _ctrl.value,
        )!;
        return Container(
          width: widget.width,
          height: widget.height,
          decoration: BoxDecoration(
            color: c,
            borderRadius: BorderRadius.circular(widget.radius),
            border: Border.all(color: p.borderSubtle.withValues(alpha: 0.5)),
          ),
        );
      },
    );
  }
}

class KendaSkeletonList extends StatelessWidget {
  const KendaSkeletonList({super.key, this.count = 4, this.height = 72});

  final int count;
  final double height;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        for (var i = 0; i < count; i++) ...[
          KendaSkeleton(height: height),
          if (i < count - 1) const SizedBox(height: 10),
        ],
      ],
    );
  }
}
