import 'package:material_ui/material_ui.dart';

/// Signature KENDA chunky white lightning-bolt logo with thick black outline.
/// Zero network or raster asset dependency.
class KendaLogo extends StatelessWidget {
  const KendaLogo({
    super.key,
    this.size = 120,
    this.fillColor = Colors.white,
    this.outlineColor = Colors.black,
    this.showShadow = true,
  });

  final double size;
  final Color fillColor;
  final Color outlineColor;
  final bool showShadow;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'KENDA logo',
      image: true,
      child: SizedBox(
        width: size,
        height: size,
        child: CustomPaint(
          painter: _KendaBoltPainter(
            fillColor: fillColor,
            outlineColor: outlineColor,
            showShadow: showShadow,
          ),
        ),
      ),
    );
  }
}

class _KendaBoltPainter extends CustomPainter {
  _KendaBoltPainter({
    required this.fillColor,
    required this.outlineColor,
    required this.showShadow,
  });

  final Color fillColor;
  final Color outlineColor;
  final bool showShadow;

  Path _buildBoltPath(Size size) {
    final w = size.width;
    final h = size.height;
    return Path()
      ..moveTo(w * 0.60, h * 0.06)
      ..lineTo(w * 0.18, h * 0.56)
      ..lineTo(w * 0.48, h * 0.56)
      ..lineTo(w * 0.36, h * 0.94)
      ..lineTo(w * 0.84, h * 0.42)
      ..lineTo(w * 0.53, h * 0.42)
      ..close();
  }

  @override
  void paint(Canvas canvas, Size size) {
    final path = _buildBoltPath(size);
    final strokeWidth = (size.shortestSide * 0.11).clamp(3.0, 16.0);

    if (showShadow) {
      final shadowPaint = Paint()
        ..color = Colors.black.withValues(alpha: 0.25)
        ..style = PaintingStyle.fill;
      canvas.save();
      canvas.translate(0, size.shortestSide * 0.045);
      canvas.drawPath(path, shadowPaint);
      canvas.restore();
    }

    final outlinePaint = Paint()
      ..color = outlineColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round;
    canvas.drawPath(path, outlinePaint);

    final fillPaint = Paint()
      ..color = fillColor
      ..style = PaintingStyle.fill;
    canvas.drawPath(path, fillPaint);
  }

  @override
  bool shouldRepaint(covariant _KendaBoltPainter oldDelegate) {
    return oldDelegate.fillColor != fillColor ||
        oldDelegate.outlineColor != outlineColor ||
        oldDelegate.showShadow != showShadow;
  }
}
