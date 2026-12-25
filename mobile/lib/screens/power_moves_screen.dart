import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../config/routes.dart';
import '../models/mute.dart';
import '../state/auth_provider.dart';
import '../state/friends_provider.dart';
import '../state/settings_provider.dart';
import '../theme/kenda_colors.dart';
import '../theme/kenda_theme.dart';
import '../theme/kenda_typography.dart';
import '../widgets/kenda_button.dart';
import '../widgets/kenda_pin_pill.dart';
import '../widgets/kenda_press_scale.dart';
import '../widgets/kenda_sheet.dart';
import '../widgets/kenda_toast.dart';
import '../widgets/kenda_toggle_row.dart';

/// Screen 15 — Power Moves (lock screen talk, pull down to ghost, live speaker, timed mute, pin share).
class PowerMovesScreen extends StatelessWidget {
  const PowerMovesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsProvider>();
    final friends = context.watch<FriendsProvider>();
    final user = context.watch<AuthProvider>().currentOrDemoUser;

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
                const Icon(Icons.auto_awesome_rounded,
                    color: KendaColors.accentYellow, size: 28),
                const SizedBox(width: 8),
                Text('power moves', style: KendaTypography.displayLgMobile()),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              'pro shortcuts to talk live even faster',
              style: KendaTypography.bodyMd(KendaColors.onSurfaceVariant),
            ),
            const SizedBox(height: 22),
            KendaToggleRow(
              icon: Icons.mic_rounded,
              iconColor: KendaColors.secondary,
              title: 'lock screen talk',
              subtitle: 'reply live without unlocking',
              value: settings.lockScreenTalk,
              onChanged: settings.setLockScreenTalk,
            ),
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerRight,
              child: KendaPressScale(
                onTap: () =>
                    Navigator.pushNamed(context, AppRoutes.lockedPreview),
                child: Text(
                  'try live activity preview →',
                  style: KendaTypography.labelMd(KendaColors.accentBlue),
                ),
              ),
            ),
            const SizedBox(height: 14),
            KendaToggleRow(
              icon: Icons.visibility_off_rounded,
              iconColor: KendaColors.accentBlue,
              title: 'pull down to ghost',
              subtitle: 'swipe down mid-call to slip out silently',
              value: settings.pullDownGhost,
              onChanged: settings.setPullDownGhost,
            ),
            const SizedBox(height: 12),
            KendaToggleRow(
              icon: Icons.volume_up_rounded,
              iconColor: KendaColors.accentYellow,
              title: 'live speaker',
              subtitle: 'play incoming voices out loud automatically',
              value: settings.liveSpeaker,
              onChanged: settings.setLiveSpeaker,
            ),
            const SizedBox(height: 12),
            KendaToggleRow(
              icon: Icons.notifications_off_rounded,
              iconColor: KendaColors.tertiary,
              title: 'timed mute',
              subtitle: 'pick 1h, 2h, 8h, or 24h do not disturb',
              value: settings.timedMuteEnabled,
              activeColor: KendaColors.tertiary,
              onChanged: (enabled) async {
                await settings.setTimedMuteEnabled(enabled);
                if (enabled) {
                  await friends.muteEveryone(
                    durationMinutes: settings.timedMuteMinutes,
                  );
                  if (context.mounted) {
                    showKendaToast(context, 'global timed mute enabled');
                  }
                } else {
                  await friends.unmuteEveryone();
                }
              },
            ),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: KendaColors.surfaceContainer,
                borderRadius: BorderRadius.circular(KendaRadii.full),
                border: Border.all(color: KendaColors.outlineVariant),
              ),
              child: Row(
                children: MutePreset.powerMovePresets.map((preset) {
                  final selected =
                      settings.timedMuteMinutes == preset.minutes;
                  return Expanded(
                    child: KendaPressScale(
                      onTap: () async {
                        final mins = preset.minutes ?? 60;
                        await settings.setTimedMuteMinutes(mins);
                        if (settings.timedMuteEnabled) {
                          await friends.muteEveryone(durationMinutes: mins);
                        }
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        decoration: BoxDecoration(
                          color: selected
                              ? KendaColors.tertiary
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(KendaRadii.full),
                        ),
                        child: Text(
                          preset.label,
                          textAlign: TextAlign.center,
                          style: KendaTypography.labelLg(
                            selected
                                ? Colors.white
                                : KendaColors.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ),
            const SizedBox(height: 16),
            KendaSquircleCard(
              child: Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: KendaColors.primary.withValues(alpha: 0.18),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(Icons.bolt_rounded,
                        color: KendaColors.primary),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('instant pin share',
                            style: KendaTypography.titleMd()),
                        Text(
                          'tap your pin to copy & invite',
                          style: KendaTypography.bodySm(
                            KendaColors.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  KendaPinBadge(pin: user.pin, prefix: ''),
                ],
              ),
            ),
            const SizedBox(height: 24),
            KendaPillButton(
              label: 'got it',
              onPressed: () => Navigator.maybePop(context),
            ),
            const SizedBox(height: 12),
          ],
        ),
      ),
    );
  }
}
