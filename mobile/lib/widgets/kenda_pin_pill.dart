import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import '../theme/kenda_palette.dart';
import '../theme/kenda_theme.dart';
import '../theme/kenda_typography.dart';
import 'kenda_press_scale.dart';
import 'kenda_toast.dart';

/// Tap-to-copy Space Mono PIN pill (`PIN: K9X-4M2`), theme-aware via KendaPalette.
class KendaPinBadge extends StatelessWidget {
  const KendaPinBadge({
    super.key,
    required this.pin,
    this.prefix = 'PIN: ',
    this.showCopyIcon = true,
    this.backgroundColor,
    this.textColor,
  });

  final String pin;
  final String prefix;
  final bool showCopyIcon;
  final Color? backgroundColor;
  final Color? textColor;

  @override
  Widget build(BuildContext context) {
    final p = context.kenda;
    final fg = textColor ?? p.textPrimary;
    return KendaPressScale(
      semanticLabel: 'Copy PIN $pin',
      onTap: () async {
        try {
          await Clipboard.setData(ClipboardData(text: pin));
        } catch (_) {}
        if (context.mounted) {
          showKendaToast(context, 'pin copied!', icon: Icons.check_circle_rounded);
        }
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: backgroundColor ?? p.bgSurface,
          borderRadius: BorderRadius.circular(KendaRadii.full),
          border: Border.all(color: p.borderSubtle),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '$prefix$pin',
              style: KendaTypography.monoMd(fg),
            ),
            if (showCopyIcon) ...[
              const SizedBox(width: 8),
              Icon(
                Icons.content_copy_rounded,
                size: 14,
                color: p.textSecondary,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
