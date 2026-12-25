import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';
import '../theme/kenda_colors.dart';

/// Pulsing live-voice waveform indicator for Live Call and Locked-Screen Live Activity.
class KendaWaveform extends StatefulWidget {
  const KendaWaveform({
    super.key,
    this.active = true,
    this.barCount = 9,
    this.height = 28,
    this.color = KendaColors.secondary,
  });

  final bool active;
  final int barCount;
  final double height;
  final Color color;

  @override
  State<KendaWaveform> createState() => _KendaWaveformState();
}

class _KendaWaveformState extends State<KendaWaveform>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );

  @override
  void initState() {
    super.initState();
    if (widget.active) _controller.repeat();
  }

  @override
  void didUpdateWidget(covariant KendaWaveform oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.active && !_controller.isAnimating) {
      _controller.repeat();
    } else if (!widget.active && _controller.isAnimating) {
      _controller.stop();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        return SizedBox(
          height: widget.height,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: List.generate(widget.barCount, (i) {
              final phase = (_controller.value * 2 * math.pi) + (i * 0.7);
              final factor = widget.active
                  ? (0.28 + 0.72 * ((math.sin(phase) + 1) / 2))
                  : 0.22;
              return Container(
                width: 4,
                height: (widget.height * factor).clamp(4.0, widget.height),
                margin: const EdgeInsets.symmetric(horizontal: 2.5),
                decoration: BoxDecoration(
                  color: widget.color,
                  borderRadius: BorderRadius.circular(99),
                ),
              );
            }),
          ),
        );
      },
    );
  }
}
