import 'package:material_ui/material_ui.dart';
import '../theme/kenda_palette.dart';
import '../theme/kenda_theme.dart';
import '../theme/kenda_typography.dart';

/// Floating confirmation toast matching Stitch specs ("pin copied!", "profile updated", etc.).
void showKendaToast(
  BuildContext context,
  String message, {
  Color? backgroundColor,
  Color? textColor,
  IconData? icon,
}) {
  final messenger = ScaffoldMessenger.maybeOf(context);
  if (messenger == null) return;
  final p = context.kenda;
  final bg = backgroundColor ?? p.inverseBg;
  final fg = textColor ?? p.inverseFg;
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        backgroundColor: bg,
        elevation: 6,
        margin: const EdgeInsets.symmetric(horizontal: 32, vertical: 20),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        duration: const Duration(milliseconds: 1800),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(KendaRadii.full),
        ),
        content: Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (icon != null) ...[
              Icon(icon, color: fg, size: 18),
              const SizedBox(width: 8),
            ],
            Flexible(
              child: Text(
                message,
                textAlign: TextAlign.center,
                style: KendaTypography.labelLg(fg),
              ),
            ),
          ],
        ),
      ),
    );
}
