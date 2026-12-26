import 'package:material_ui/material_ui.dart';
import '../theme/kenda_colors.dart';
import '../theme/kenda_palette.dart';
import '../theme/kenda_typography.dart';

/// Maps canonical Stitch demo users & fallback seeds to bundled crisp portrait assets.
class KendaPortraits {
  KendaPortraits._();

  static const String dev = 'assets/images/stitch_portrait_1.jpg';
  static const String devi = 'assets/images/stitch_portrait_2.jpg';
  static const String currentUser = 'assets/images/stitch_portrait_3.jpg';
  static const String ponkra = 'assets/images/stitch_portrait_4.jpg';

  static const List<String> all = [devi, dev, currentUser, ponkra];

  static String? forName(String name) {
    final key = name.trim().toLowerCase();
    if (key.contains('devi')) return devi;
    if (key.contains('kunjila') || key == 'me' || key == 'you') {
      return currentUser;
    }
    if (key.contains('ponkra') || key.contains('leo') || key.contains('maya')) {
      return ponkra;
    }
    if (key.contains('dev')) return dev;
    return null;
  }

  static String forFriend(String name, {String? id}) {
    final direct = forName(name);
    if (direct != null) return direct;
    final seed = (id ?? name).codeUnits.fold<int>(0, (a, c) => a * 31 + c);
    return all[seed.abs() % all.length];
  }
}

/// Portrait/initials/emoji avatar with online dot, speaking ring, mute overlay, and favorite star.
class KendaAvatar extends StatelessWidget {
  const KendaAvatar({
    super.key,
    required this.name,
    this.size = 56,
    this.colorHex,
    this.emoji,
    this.assetPath,
    this.usePortrait = true,
    this.isOnline = false,
    this.showOnlineDot = false,
    this.isMuted = false,
    this.isSpeaking = false,
    this.isFavorite = false,
    this.borderColor,
    this.borderWidth = 0,
  });

  final String name;
  final double size;
  final String? colorHex;
  final String? emoji;
  final String? assetPath;
  final bool usePortrait;
  final bool isOnline;
  final bool showOnlineDot;
  final bool isMuted;
  final bool isSpeaking;
  final bool isFavorite;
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
    final p = context.kenda;
    final bg = _resolveColor();
    final dotSize = (size * 0.24).clamp(10.0, 18.0);
    final resolvedAsset =
        usePortrait ? (assetPath ?? KendaPortraits.forName(name)) : null;

    Widget inner;
    if (resolvedAsset != null) {
      inner = ClipOval(
        child: Image.asset(
          resolvedAsset,
          width: size,
          height: size,
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) => Center(
            child: Text(
              _initials(),
              style: KendaTypography.displayLg(Colors.white).copyWith(
                fontSize: size * 0.38,
                height: 1.0,
              ),
            ),
          ),
        ),
      );
    } else if (emoji != null && emoji!.isNotEmpty) {
      inner = Center(
        child: Text(
          emoji!,
          style: TextStyle(fontSize: size * 0.42),
        ),
      );
    } else {
      inner = Center(
        child: Text(
          _initials(),
          style: KendaTypography.displayLg(Colors.white).copyWith(
            fontSize: size * 0.38,
            height: 1.0,
          ),
        ),
      );
    }

    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            width: size,
            height: size,
            padding: borderWidth > 0 ? EdgeInsets.all(borderWidth > 2 ? 2 : 0) : null,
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
                          : (borderColor ?? Colors.white),
                      width: borderWidth,
                    )
                  : null,
            ),
            child: inner,
          ),
          if (isMuted)
            Positioned.fill(
              child: Container(
                margin: EdgeInsets.all(borderWidth),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: p.actionMute.withValues(alpha: 0.72),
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
                    color: p.bgCanvas,
                    width: 2,
                  ),
                ),
              ),
            ),
          if (isFavorite)
            Positioned(
              bottom: -2,
              left: -2,
              child: Container(
                width: (size * 0.32).clamp(16.0, 22.0),
                height: (size * 0.32).clamp(16.0, 22.0),
                decoration: BoxDecoration(
                  color: KendaColors.accentYellow,
                  shape: BoxShape.circle,
                  border: Border.all(color: p.bgCanvas, width: 1.5),
                ),
                child: Icon(
                  Icons.star_rounded,
                  color: Colors.black,
                  size: (size * 0.2).clamp(10.0, 14.0),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
