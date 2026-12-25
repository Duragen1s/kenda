import 'package:material_ui/material_ui.dart';
import '../theme/kenda_colors.dart';
import '../theme/kenda_theme.dart';
import '../theme/kenda_typography.dart';
import '../widgets/kenda_button.dart';
import '../widgets/kenda_press_scale.dart';
import '../widgets/kenda_sheet.dart';

/// Screen 16 — Legal Stuff (Terms, Privacy, Community Guidelines, Voice Data ephemeral WebRTC guarantee).
class LegalStuffScreen extends StatelessWidget {
  const LegalStuffScreen({super.key});

  void _openDoc(BuildContext context, String title, String body) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => KendaSquircleSheet(
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(title, style: KendaTypography.headlineMd()),
              const SizedBox(height: 12),
              Text(
                body,
                style: KendaTypography.bodyMd(KendaColors.onSurfaceVariant),
              ),
              const SizedBox(height: 20),
              KendaPillButton(
                label: 'close',
                variant: KendaButtonVariant.dark,
                onPressed: () => Navigator.pop(context),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: KendaColors.background,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.symmetric(
            horizontal: KendaSpacing.pageMargin,
            vertical: KendaSpacing.md,
          ),
          children: [
            Row(
              children: [
                KendaIconButton(
                  icon: Icons.chevron_left_rounded,
                  tooltip: 'Back',
                  onPressed: () => Navigator.maybePop(context),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                const Icon(Icons.lock_rounded,
                    color: KendaColors.secondary, size: 28),
                const SizedBox(width: 8),
                Text('legal stuff', style: KendaTypography.displayLgMobile()),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              'terms, privacy & how we protect your voice',
              style: KendaTypography.bodyMd(KendaColors.onSurfaceVariant),
            ),
            const SizedBox(height: 20),
            // Highlighted ephemeral voice card
            KendaSquircleCard(
              color: KendaColors.secondary.withValues(alpha: 0.12),
              borderColor: KendaColors.secondary.withValues(alpha: 0.4),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.verified_user_rounded,
                      color: KendaColors.secondary, size: 28),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'live voice is never recorded',
                          style:
                              KendaTypography.titleLg(KendaColors.secondary),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'your audio streams live peer-to-peer over encrypted WebRTC with zero server or disk recording. it disappears the moment you let go.',
                          style: KendaTypography.bodySm(KendaColors.onSurface),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            _LegalRow(
              icon: Icons.description_rounded,
              title: 'terms of service',
              trailingIcon: Icons.open_in_new_rounded,
              onTap: () => _openDoc(
                context,
                'terms of service',
                'by using KENDA, you agree to keep conversations respectful, follow local laws, and be at least 13 years old (ages 13–17 operate under teen mode defaults; users 18+ use standard mode).',
              ),
            ),
            const SizedBox(height: 10),
            _LegalRow(
              icon: Icons.shield_rounded,
              title: 'privacy policy',
              trailingIcon: Icons.open_in_new_rounded,
              onTap: () => _openDoc(
                context,
                'privacy policy',
                'KENDA stores only account basics (display name, PIN, hashed session tokens) and signaling metadata needed to connect friends. live voice audio flows P2P via WebRTC and is never recorded or retained.',
              ),
            ),
            const SizedBox(height: 10),
            _LegalRow(
              icon: Icons.diversity_3_rounded,
              title: 'community guidelines',
              trailingIcon: Icons.chevron_right_rounded,
              onTap: () => _openDoc(
                context,
                'community guidelines',
                'treat your circle with respect. no harassment, spam, or impersonation. you can mute, block, or report anyone anytime from their friend options sheet.',
              ),
            ),
            const SizedBox(height: 10),
            _LegalRow(
              icon: Icons.record_voice_over_rounded,
              title: 'voice data',
              trailingIcon: Icons.chevron_right_rounded,
              onTap: () => _openDoc(
                context,
                'voice data',
                'ephemeral peer-to-peer WebRTC audio only. zero cloud storage, zero audio transcripts, zero audio recording. ICE negotiation uses free public STUN servers.',
              ),
            ),
            const SizedBox(height: 10),
            _LegalRow(
              icon: Icons.code_rounded,
              title: 'open source licenses',
              trailingIcon: Icons.chevron_right_rounded,
              onTap: () => _openDoc(
                context,
                'open source licenses',
                'built with 100% free open-source software: Flutter, provider, http, socket_io_client, shared_preferences, google_fonts, and flutter_webrtc.',
              ),
            ),
            const SizedBox(height: 24),
            KendaPillButton(
              label: 'close',
              variant: KendaButtonVariant.dark,
              onPressed: () => Navigator.maybePop(context),
            ),
          ],
        ),
      ),
    );
  }
}

class _LegalRow extends StatelessWidget {
  const _LegalRow({
    required this.icon,
    required this.title,
    required this.trailingIcon,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final IconData trailingIcon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return KendaPressScale(
      onTap: onTap,
      child: KendaSquircleCard(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        child: Row(
          children: [
            Icon(icon, color: KendaColors.onSurfaceVariant, size: 22),
            const SizedBox(width: 14),
            Expanded(
              child: Text(title, style: KendaTypography.titleMd()),
            ),
            Icon(trailingIcon, color: KendaColors.onSurfaceVariant, size: 20),
          ],
        ),
      ),
    );
  }
}
