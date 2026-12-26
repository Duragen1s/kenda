import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../config/routes.dart';
import '../models/mute.dart';
import '../state/auth_provider.dart';
import '../state/friends_provider.dart';
import '../state/settings_provider.dart';
import '../theme/kenda_colors.dart';
import '../theme/kenda_palette.dart';
import '../theme/kenda_theme.dart';
import '../theme/kenda_typography.dart';
import '../widgets/kenda_button.dart';
import '../widgets/kenda_pin_pill.dart';
import '../widgets/kenda_press_scale.dart';
import '../widgets/kenda_sheet.dart';
import '../widgets/kenda_toast.dart';
import '../widgets/kenda_toggle_row.dart';
import '../widgets/kenda_top_bar.dart';

/// Screen 14 — Power Moves (PTT hold/toggle mode, Quiet Hours Auto-DND,
/// lock screen talk, pull down to ghost, live speaker, timed mute, keyboard shortcuts).
class PowerMovesScreen extends StatelessWidget {
  const PowerMovesScreen({super.key});

  Future<void> _pickTime(
    BuildContext context, {
    required bool isStart,
  }) async {
    final settings = context.read<SettingsProvider>();
    final friends = context.read<FriendsProvider>();
    final qh = settings.quietHours;
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(
        hour: isStart ? qh.startHour : qh.endHour,
        minute: isStart ? qh.startMinute : qh.endMinute,
      ),
    );
    if (picked == null) return;
    final next = isStart
        ? qh.copyWith(
            startHour: picked.hour,
            startMinute: picked.minute,
            tzOffsetMinutes: DateTime.now().timeZoneOffset.inMinutes,
          )
        : qh.copyWith(
            endHour: picked.hour,
            endMinute: picked.minute,
            tzOffsetMinutes: DateTime.now().timeZoneOffset.inMinutes,
          );
    await settings.setQuietHours(next);
    await friends.syncQuietHours(next);
    if (context.mounted) {
      showKendaToast(context, 'quiet hours updated');
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.kenda;
    final settings = context.watch<SettingsProvider>();
    final friends = context.watch<FriendsProvider>();
    final user = context.watch<AuthProvider>().currentOrDemoUser;
    final qh = settings.quietHours;

    return Scaffold(
      backgroundColor: p.bgCanvas,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.symmetric(
            horizontal: KendaSpacing.pageMargin,
            vertical: KendaSpacing.md,
          ),
          children: [
            const KendaTopBar(title: 'power moves'),
            const SizedBox(height: 10),
            Text(
              'pro shortcuts to talk live even faster',
              textAlign: TextAlign.center,
              style: KendaTypography.bodyMd(p.textSecondary),
            ),
            const SizedBox(height: 20),
            // PTT Mode selector: Hold to Talk vs Tap to Toggle
            KendaSquircleCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('ptt button mode',
                      style: KendaTypography.titleMd(p.textPrimary)),
                  const SizedBox(height: 4),
                  Text(
                    'choose hold-to-talk or hands-free tap toggle',
                    style: KendaTypography.bodySm(p.textSecondary),
                  ),
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: p.bgSurfaceElevated,
                      borderRadius: BorderRadius.circular(KendaRadii.full),
                    ),
                    child: Row(
                      children: [
                        for (final m in const [
                          ('hold', 'hold to talk'),
                          ('toggle', 'tap to toggle'),
                        ])
                          Expanded(
                            child: GestureDetector(
                              key: Key('ptt_mode_${m.$1}'),
                              onTap: () => settings.setPttMode(m.$1),
                              child: Container(
                                padding:
                                    const EdgeInsets.symmetric(vertical: 9),
                                decoration: BoxDecoration(
                                  color: settings.pttMode == m.$1
                                      ? p.inverseBg
                                      : Colors.transparent,
                                  borderRadius:
                                      BorderRadius.circular(KendaRadii.full),
                                ),
                                child: Text(
                                  m.$2,
                                  textAlign: TextAlign.center,
                                  style: KendaTypography.labelMd(
                                    settings.pttMode == m.$1
                                        ? p.inverseFg
                                        : p.textSecondary,
                                  ),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            // Scheduled Quiet Hours (Auto-DND)
            KendaToggleRow(
              key: const Key('quiet_hours_toggle'),
              icon: Icons.bedtime_rounded,
              iconColor: KendaColors.tertiary,
              title: 'quiet hours (auto-dnd)',
              subtitle: qh.enabled
                  ? 'silences incoming audio ${qh.startFormatted} – ${qh.endFormatted}'
                  : 'schedule daily silent hours automatically',
              value: qh.enabled,
              activeColor: KendaColors.tertiary,
              onChanged: (enabled) async {
                final next = qh.copyWith(
                  enabled: enabled,
                  tzOffsetMinutes: DateTime.now().timeZoneOffset.inMinutes,
                );
                await settings.setQuietHours(next);
                await friends.syncQuietHours(next);
              },
            ),
            if (qh.enabled) ...[
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: KendaPillButton(
                      label: 'start ${qh.startFormatted}',
                      variant: KendaButtonVariant.dark,
                      height: 44,
                      onPressed: () => _pickTime(context, isStart: true),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: KendaPillButton(
                      label: 'end ${qh.endFormatted}',
                      variant: KendaButtonVariant.dark,
                      height: 44,
                      onPressed: () => _pickTime(context, isStart: false),
                    ),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 14),
            KendaToggleRow(
              icon: Icons.mic_rounded,
              iconColor: KendaColors.secondary,
              title: 'lock screen talk',
              subtitle: 'reply live without unlocking',
              value: settings.lockScreenTalk,
              onChanged: settings.setLockScreenTalk,
            ),
            const SizedBox(height: 6),
            Align(
              alignment: Alignment.centerRight,
              child: KendaPressScale(
                onTap: () =>
                    Navigator.pushNamed(context, AppRoutes.lockedPreview),
                child: Text(
                  'try live activity preview →',
                  style: KendaTypography.labelMd(p.accentInfo),
                ),
              ),
            ),
            const SizedBox(height: 12),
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
                color: p.bgSurface,
                borderRadius: BorderRadius.circular(KendaRadii.full),
                border: Border.all(color: p.borderSubtle),
              ),
              child: Row(
                children: MutePreset.powerMovePresets.map((preset) {
                  final selected = settings.timedMuteMinutes == preset.minutes;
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
                            selected ? Colors.white : p.textSecondary,
                          ),
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ),
            const SizedBox(height: 16),
            // Keyboard Shortcuts Legend (Desktop/Web)
            KendaSquircleCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('keyboard shortcuts',
                      style: KendaTypography.titleMd(p.textPrimary)),
                  const SizedBox(height: 4),
                  Text('works on tablet & desktop keyboards',
                      style: KendaTypography.bodySm(p.textSecondary)),
                  const SizedBox(height: 10),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      _KeyChip(label: 'Space', desc: 'talk / stop'),
                      _KeyChip(label: 'M', desc: 'mute'),
                      _KeyChip(label: 'Esc', desc: 'back'),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            KendaSquircleCard(
              child: Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: p.brandPrimary.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(Icons.bolt_rounded, color: p.brandPrimary),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('instant pin share',
                            style: KendaTypography.titleMd(p.textPrimary)),
                        Text(
                          'tap your pin to copy & invite',
                          style: KendaTypography.bodySm(p.textSecondary),
                        ),
                      ],
                    ),
                  ),
                  KendaPinBadge(pin: user.pin, prefix: ''),
                ],
              ),
            ),
            const SizedBox(height: 22),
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

class _KeyChip extends StatelessWidget {
  const _KeyChip({required this.label, required this.desc});

  final String label;
  final String desc;

  @override
  Widget build(BuildContext context) {
    final p = context.kenda;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          decoration: BoxDecoration(
            color: p.bgSurfaceElevated,
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: p.borderSubtle),
          ),
          child: Text(label, style: KendaTypography.monoMd(p.textPrimary)),
        ),
        const SizedBox(width: 6),
        Text(desc, style: KendaTypography.bodySm(p.textSecondary)),
      ],
    );
  }
}
