import 'package:material_ui/material_ui.dart';
import '../theme/kenda_palette.dart';
import '../theme/kenda_typography.dart';
import 'kenda_button.dart';

/// Consistent header across sub-pages with back chevron, centered title, and optional trailing widget.
class KendaTopBar extends StatelessWidget {
  const KendaTopBar({
    super.key,
    required this.title,
    this.onBack,
    this.trailing,
    this.foregroundColor,
    this.buttonBackgroundColor,
  });

  final String title;
  final VoidCallback? onBack;
  final Widget? trailing;
  final Color? foregroundColor;
  final Color? buttonBackgroundColor;

  @override
  Widget build(BuildContext context) {
    final p = context.kenda;
    final fg = foregroundColor ?? p.textPrimary;
    final btnBg = buttonBackgroundColor ?? p.bgSurface;
    return Row(
      children: [
        KendaIconButton(
          icon: Icons.chevron_left_rounded,
          backgroundColor: btnBg,
          iconColor: fg,
          size: 40,
          iconSize: 24,
          tooltip: 'Back',
          onPressed: onBack ?? () => Navigator.maybePop(context),
        ),
        Expanded(
          child: Text(
            title,
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: KendaTypography.headlineMd(fg),
          ),
        ),
        SizedBox(
          width: 40,
          child: Align(
            alignment: Alignment.centerRight,
            child: trailing ?? const SizedBox.shrink(),
          ),
        ),
      ],
    );
  }
}
