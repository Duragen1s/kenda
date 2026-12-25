import 'package:material_ui/material_ui.dart';
import '../theme/kenda_colors.dart';
import '../theme/kenda_typography.dart';

/// Color/initials/emoji avatar with optional `#32D74B` online dot, speaking ring, and mute overlay.
class KendaAvatar extends StatelessWidget {
  const KendaAvatar({
    super.key,
    required this.name,
    this.size = 56,
    this.colorHex,
    this.emoji,
    this.isOnline = false,
    this.showOnlineDot = false,
    this.isMuted = false,
    this.isSpeaking = false,
    this.borderColor,
    this.borderWidth = 0,
  });

  final String name;
  final double size;
  final String? colorHex;
  final String? emoji;
  final bool isOnline;
  final bool showOnlineDot;
  final bool isMuted;
  final bool isSpeaking;
  final Color? borderColor;
  final double borderWidth;

  Color _resolveColor() {
    if (colorHex != null && colorHex!.startsWith('#') && colorHex!.length == 7) {
      final parsed = int.tryParse(colorHex!.substring(1), radix: 16);
      if (parsed != null) return Color(0xFF000000 | parsed);
    }
    return KendaColors.avatarColorFor(name);
  }

  String _initials() {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return '?';
    final parts = trimmed.split(RegExp(r'\s+'));
    if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final bg = _resolveColor();
    final dotSize = (size * 0.24).clamp(10.0, 18.0);

    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  bg,
                  Color.lerp(bg, Colors.black, 0.35) ?? bg,
                ],
              ),
              border: borderWidth > 0
                  ? Border.all(
                      color: isSpeaking
                          ? KendaColors.secondary
                          : (borderColor ?? KendaColors.inverseSurface),
                      width: borderWidth,
                    )
                  : null,
            ),
            child: Center(
              child: emoji != null && emoji!.isNotEmpty
                  ? Text(
                      emoji!,
                      style: TextStyle(fontSize: size * 0.42),
                    )
                  : Text(
                      _initials(),
                      style: KendaTypography.displayLg(Colors.white).copyWith(
                        fontSize: size * 0.38,
                        height: 1.0,
                      ),
                    ),
            ),
          ),
          if (isMuted)
            Positioned.fill(
              child: Container(
                margin: EdgeInsets.all(borderWidth),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: KendaColors.tertiary.withValues(alpha: 0.72),
                ),
                child: Icon(
                  Icons.volume_off_rounded,
                  color: Colors.white,
                  size: (size * 0.36).clamp(16.0, 32.0),
                ),
              ),
            ),
          if (showOnlineDot && isOnline)
            Positioned(
              top: size * 0.02,
              right: size * 0.02,
              child: Container(
                width: dotSize,
                height: dotSize,
                decoration: BoxDecoration(
                  color: KendaColors.secondary,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: KendaColors.background,
                    width: 2,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
