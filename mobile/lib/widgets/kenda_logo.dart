import 'package:material_ui/material_ui.dart';

/// Official KENDA brand logo rendered from `assets/images/kenda_logo.png`.
/// Keeps the same constructor signature used across all screens.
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

  static const String assetPath = 'assets/images/kenda_logo.png';

  @override
  Widget build(BuildContext context) {
    final mark = Image.asset(
      assetPath,
      width: size,
      height: size,
      fit: BoxFit.contain,
      color: fillColor,
      colorBlendMode: BlendMode.srcIn,
      filterQuality: FilterQuality.medium,
      semanticLabel: 'KENDA logo',
    );

    return Semantics(
      label: 'KENDA logo',
      image: true,
      child: SizedBox(
        width: size,
        height: size,
        child: showShadow
            ? Stack(
                alignment: Alignment.center,
                children: [
                  Transform.translate(
                    offset: Offset(0, size * 0.045),
                    child: Image.asset(
                      assetPath,
                      width: size,
                      height: size,
                      fit: BoxFit.contain,
                      color: outlineColor.withValues(alpha: 0.28),
                      colorBlendMode: BlendMode.srcIn,
                      excludeFromSemantics: true,
                    ),
                  ),
                  mark,
                ],
              )
            : mark,
      ),
    );
  }
}
