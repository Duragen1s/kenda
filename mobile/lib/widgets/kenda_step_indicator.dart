import 'package:material_ui/material_ui.dart';
import '../theme/kenda_theme.dart';
import '../theme/kenda_typography.dart';

/// Onboarding progress indicator (`1/4`..`4/4`) sized cleanly for red brand screens.
class KendaStepIndicator extends StatelessWidget {
  const KendaStepIndicator({
    super.key,
    required this.currentStep,
    this.totalSteps = 4,
    this.color = Colors.white,
  });

  final int currentStep;
  final int totalSteps;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 1; i <= totalSteps; i++) ...[
          AnimatedContainer(
            duration: KendaMotion.stateChange,
            width: i == currentStep ? 20 : 6,
            height: 6,
            decoration: BoxDecoration(
              color: i <= currentStep
                  ? color
                  : color.withValues(alpha: 0.35),
              borderRadius: BorderRadius.circular(KendaRadii.full),
            ),
          ),
          if (i < totalSteps) const SizedBox(width: 4),
        ],
        const SizedBox(width: 8),
        Text(
          '$currentStep/$totalSteps',
          style: KendaTypography.labelSm(color.withValues(alpha: 0.9)),
        ),
      ],
    );
  }
}
