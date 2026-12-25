import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../models/demo_seed.dart';
import '../models/mute.dart';
import '../state/friends_provider.dart';
import '../theme/kenda_colors.dart';
import '../theme/kenda_theme.dart';
import '../theme/kenda_typography.dart';
import '../widgets/kenda_avatar.dart';
import '../widgets/kenda_button.dart';
import '../widgets/kenda_sheet.dart';
import '../widgets/kenda_toast.dart';

enum _SheetStep { main, duration, block, report }

/// Screen 12 — Friend Options & Timed Mute sheet (flag/report, block, DND mute friend/everyone,
/// duration chips: `15m`, `1h`, `4h`, `24h`, `forever`, unmute).
class FriendOptionsMuteSheet extends StatefulWidget {
  const FriendOptionsMuteSheet({super.key});

  @override
  State<FriendOptionsMuteSheet> createState() => _FriendOptionsMuteSheetState();
}

class _FriendOptionsMuteSheetState extends State<FriendOptionsMuteSheet> {
  _SheetStep _step = _SheetStep.main;
  bool _muteGlobalScope = false;

  @override
  Widget build(BuildContext context) {
    final friendsState = context.watch<FriendsProvider>();
    final argId = ModalRoute.of(context)?.settings.arguments as String?;
    final friend = friendsState.findById(argId) ??
        friendsState.activeFriend ??
        DemoSeed.initialFriends.first;
    final isMuted = friend.isEffectivelyMuted;
    final globalMuted = friendsState.globalMute.isCurrentlyActive;

    return Scaffold(
      backgroundColor: Colors.black.withValues(alpha: 0.9),
      body: SafeArea(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            Expanded(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => Navigator.maybePop(context),
                child: const SizedBox.expand(),
              ),
            ),
            KendaSquircleSheet(
              child: SingleChildScrollView(
                child: switch (_step) {
                  _SheetStep.main => _buildMain(context, friendsState, friend.id,
                      friend.displayName, friend.pin, friend.avatarEmoji, isMuted, globalMuted),
                  _SheetStep.duration =>
                    _buildDuration(context, friendsState, friend.id, friend.displayName),
                  _SheetStep.block =>
                    _buildBlock(context, friendsState, friend.id, friend.displayName),
                  _SheetStep.report =>
                    _buildReport(context, friendsState, friend.id, friend.displayName),
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMain(
    BuildContext context,
    FriendsProvider state,
    String friendId,
    String name,
    String pin,
    String? emoji,
    bool isMuted,
    bool globalMuted,
  ) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        KendaAvatar(name: name, size: 68, emoji: emoji, isMuted: isMuted),
        const SizedBox(height: 10),
        Text(name, style: KendaTypography.headlineMd()),
        Text(
          'PIN: $pin',
          style: KendaTypography.monoMd(KendaColors.onSurfaceVariant),
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: KendaPillButton(
                label: 'flag',
                variant: KendaButtonVariant.dark,
                height: 48,
                leading: const Icon(Icons.flag_rounded,
                    color: KendaColors.accentYellow, size: 18),
                onPressed: () => setState(() => _step = _SheetStep.report),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: KendaPillButton(
                label: 'block',
                variant: KendaButtonVariant.dark,
                height: 48,
                leading: const Icon(Icons.block_rounded,
                    color: KendaColors.error, size: 18),
                onPressed: () => setState(() => _step = _SheetStep.block),
              ),
            ),
          ],
        ),
        const SizedBox(height: 18),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: KendaColors.surfaceHigh,
            borderRadius: BorderRadius.circular(KendaRadii.lg),
          ),
          child: Column(
            children: [
              const Icon(Icons.volume_off_rounded,
                  color: KendaColors.tertiary, size: 28),
              const SizedBox(height: 6),
              Text('mute', style: KendaTypography.titleLg()),
              const SizedBox(height: 4),
              Text(
                'you will appear as "do not disturb"\nno sound will play out loud',
                textAlign: TextAlign.center,
                style: KendaTypography.bodySm(KendaColors.onSurfaceVariant),
              ),
              const SizedBox(height: 14),
              KendaPillButton(
                label: isMuted ? 'unmute $name' : 'mute $name',
                variant: isMuted
                    ? KendaButtonVariant.dark
                    : KendaButtonVariant.purple,
                height: 48,
                onPressed: () async {
                  if (isMuted) {
                    await state.unmuteFriend(friendId);
                    if (context.mounted) {
                      showKendaToast(context, '$name unmuted');
                      Navigator.maybePop(context);
                    }
                  } else {
                    setState(() {
                      _muteGlobalScope = false;
                      _step = _SheetStep.duration;
                    });
                  }
                },
              ),
              const SizedBox(height: 10),
              KendaPillButton(
                label: globalMuted ? 'unmute everyone' : 'mute everyone',
                variant: globalMuted
                    ? KendaButtonVariant.dark
                    : KendaButtonVariant.ghost,
                height: 48,
                onPressed: () async {
                  if (globalMuted) {
                    await state.unmuteEveryone();
                    if (context.mounted) {
                      showKendaToast(context, 'everyone unmuted');
                      Navigator.maybePop(context);
                    }
                  } else {
                    setState(() {
                      _muteGlobalScope = true;
                      _step = _SheetStep.duration;
                    });
                  }
                },
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        KendaPillButton(
          label: 'cancel',
          variant: KendaButtonVariant.dark,
          height: 48,
          onPressed: () => Navigator.maybePop(context),
        ),
      ],
    );
  }

  Widget _buildDuration(
    BuildContext context,
    FriendsProvider state,
    String friendId,
    String name,
  ) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          _muteGlobalScope ? 'mute everyone for:' : 'mute $name for:',
          style: KendaTypography.headlineMd(),
        ),
        const SizedBox(height: 16),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          alignment: WrapAlignment.center,
          children: MutePreset.friendSheetPresets.map((preset) {
            return KendaPillButton(
              label: preset.label,
              variant: preset.minutes == null
                  ? KendaButtonVariant.red
                  : KendaButtonVariant.purple,
              fullWidth: false,
              height: 46,
              onPressed: () async {
                if (_muteGlobalScope) {
                  await state.muteEveryone(durationMinutes: preset.minutes);
                } else {
                  await state.muteFriend(
                    friendId,
                    durationMinutes: preset.minutes,
                  );
                }
                if (context.mounted) {
                  showKendaToast(
                    context,
                    'muted for ${preset.shortLabel}',
                    backgroundColor: KendaColors.tertiary,
                    textColor: Colors.white,
                  );
                  Navigator.maybePop(context);
                }
              },
            );
          }).toList(),
        ),
        const SizedBox(height: 18),
        KendaPillButton(
          label: 'cancel',
          variant: KendaButtonVariant.dark,
          height: 48,
          onPressed: () => setState(() => _step = _SheetStep.main),
        ),
      ],
    );
  }

  Widget _buildBlock(
    BuildContext context,
    FriendsProvider state,
    String friendId,
    String name,
  ) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Icon(Icons.block_rounded, size: 36, color: KendaColors.error),
        const SizedBox(height: 10),
        Text(
          "by blocking, your friend won't be able to reach you.",
          textAlign: TextAlign.center,
          style: KendaTypography.bodyMd(KendaColors.onSurfaceVariant),
        ),
        const SizedBox(height: 18),
        KendaPillButton(
          label: 'block $name',
          variant: KendaButtonVariant.red,
          height: 48,
          onPressed: () async {
            await state.blockUser(friendId);
            if (context.mounted) {
              showKendaToast(context, '$name blocked');
              Navigator.maybePop(context);
            }
          },
        ),
        const SizedBox(height: 10),
        KendaPillButton(
          label: 'remove as friend',
          variant: KendaButtonVariant.dark,
          height: 48,
          onPressed: () async {
            await state.removeFriend(friendId);
            if (context.mounted) {
              showKendaToast(context, '$name removed');
              Navigator.maybePop(context);
            }
          },
        ),
        const SizedBox(height: 10),
        KendaPillButton(
          label: 'cancel',
          variant: KendaButtonVariant.ghost,
          height: 48,
          onPressed: () => setState(() => _step = _SheetStep.main),
        ),
      ],
    );
  }

  Widget _buildReport(
    BuildContext context,
    FriendsProvider state,
    String friendId,
    String name,
  ) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Icon(Icons.flag_rounded,
            size: 36, color: KendaColors.accentYellow),
        const SizedBox(height: 10),
        Text(
          'Are you sure you want to report $name?',
          textAlign: TextAlign.center,
          style: KendaTypography.headlineMd(),
        ),
        const SizedBox(height: 18),
        KendaPillButton(
          label: 'report',
          variant: KendaButtonVariant.red,
          height: 48,
          onPressed: () async {
            await state.reportUser(userId: friendId, reason: 'flagged in app');
            if (context.mounted) {
              showKendaToast(context, 'report submitted');
              Navigator.maybePop(context);
            }
          },
        ),
        const SizedBox(height: 10),
        KendaPillButton(
          label: 'cancel',
          variant: KendaButtonVariant.dark,
          height: 48,
          onPressed: () => setState(() => _step = _SheetStep.main),
        ),
      ],
    );
  }
}
