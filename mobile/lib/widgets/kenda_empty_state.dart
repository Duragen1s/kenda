import 'package:material_ui/material_ui.dart';
import '../theme/kenda_palette.dart';
import '../theme/kenda_theme.dart';
import '../theme/kenda_typography.dart';
import 'kenda_button.dart';

/// Clean theme-aware empty state with icon badge, lowercase title/subtitle, and optional CTA.
class KendaEmptyState extends StatelessWidget {
  const KendaEmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    this.ctaLabel,
    this.onCta,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final String? ctaLabel;
  final VoidCallback? onCta;

  @override
  Widget build(BuildContext context) {
    final p = context.kenda;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
      decoration: BoxDecoration(
        color: p.bgSurface,
        borderRadius: BorderRadius.circular(KendaRadii.lg),
        border: Border.all(color: p.borderSubtle),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: p.bgSurfaceElevated,
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: p.textSecondary, size: 28),
          ),
          const SizedBox(height: 14),
          Text(
            title,
            textAlign: TextAlign.center,
            style: KendaTypography.titleLg(p.textPrimary),
          ),
          const SizedBox(height: 6),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            style: KendaTypography.bodyMd(p.textSecondary),
          ),
          if (ctaLabel != null && onCta != null) ...[
            const SizedBox(height: 18),
            KendaPillButton(
              label: ctaLabel!,
              fullWidth: false,
              height: 46,
              onPressed: onCta,
            ),
          ],
        ],
      ),
    );
  }
}
