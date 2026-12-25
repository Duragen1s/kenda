import 'package:material_ui/material_ui.dart';
import '../theme/kenda_theme.dart';

/// Snappy 100ms press-scale micro-interaction matching DESIGN.md motion tokens.
class KendaPressScale extends StatefulWidget {
  const KendaPressScale({
    super.key,
    required this.child,
    this.onTap,
    this.onLongPress,
    this.pressedScale = 0.96,
    this.semanticLabel,
  });

  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final double pressedScale;
  final String? semanticLabel;

  @override
  State<KendaPressScale> createState() => _KendaPressScaleState();
}

class _KendaPressScaleState extends State<KendaPressScale> {
  bool _pressed = false;

  void _setPressed(bool v) {
    if (_pressed != v && mounted) {
      setState(() => _pressed = v);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: widget.onTap != null,
      label: widget.semanticLabel,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => _setPressed(true),
        onTapUp: (_) => _setPressed(false),
        onTapCancel: () => _setPressed(false),
        onTap: widget.onTap,
        onLongPress: widget.onLongPress,
        child: AnimatedScale(
          scale: _pressed ? widget.pressedScale : 1.0,
          duration: KendaMotion.stateChange,
          curve: KendaMotion.stateCurve,
          child: widget.child,
        ),
      ),
    );
  }
}
