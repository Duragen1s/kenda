import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../models/demo_seed.dart';
import '../models/mute.dart';
import '../state/friends_provider.dart';
import '../theme/kenda_colors.dart';
import '../theme/kenda_palette.dart';
import '../theme/kenda_typography.dart';
import '../widgets/kenda_avatar.dart';
import '../widgets/kenda_button.dart';
import '../widgets/kenda_press_scale.dart';
import '../widgets/kenda_sheet.dart';
import '../widgets/kenda_toast.dart';

enum _SheetStep { main, duration, block, report, nickname }

/// Screen 11 — Friend Options & Timed Mute matching Google Stitch:
/// Dimmed full-bleed friend portrait behind rounded bottom sheet, small circular
/// `flag` button top-left, huge centered `#7C3AED` purple mute circle, bold `mute`,
/// subtitle `you will appear as "do not disturb" no sound will play out loud`,
/// giant purple pill `mute Devi`, subtle text button `mute everyone`,
/// plus favorite star toggle, private nickname editor, and two-step block/report.
class FriendOptionsMuteSheet extends StatefulWidget {
  const FriendOptionsMuteSheet({super.key});

  @override
  State<FriendOptionsMuteSheet> createState() => _FriendOptionsMuteSheetState();
}

class _FriendOptionsMuteSheetState extends State<FriendOptionsMuteSheet> {
  _SheetStep _step = _SheetStep.main;
  bool _muteGlobalScope = false;
  final _nicknameCtrl = TextEditingController();

  @override
  void dispose() {
    _nicknameCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.kenda;
    final friendsState = context.watch<FriendsProvider>();
    final argId = ModalRoute.of(context)?.settings.arguments as String?;
    final friend = friendsState.findById(argId) ??
        friendsState.activeFriend ??
        DemoSeed.initialFriends.first;
    final isMuted = friend.isEffectivelyMuted;
    final globalMuted = friendsState.globalMute.isCurrentlyActive;
    final portraitAsset =
        KendaPortraits.forFriend(friend.displayName, id: friend.id);

    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        fit: StackFit.expand,
        children: [
          // Dimmed full-bleed friend portrait behind sheet (Stitch Screen 11!)
          Opacity(
            opacity: 0.45,
            child: Image.asset(
              portraitAsset,
              fit: BoxFit.cover,
              alignment: const Alignment(0, -0.55),
              width: double.infinity,
              height: double.infinity,
              errorBuilder: (_, _, _) => const SizedBox.shrink(),
            ),
          ),
          SafeArea(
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
                      _SheetStep.main => _buildMain(
                          context,
                          p,
                          friendsState,
                          friend.id,
                          friend.label,
                          friend.displayName,
                          friend.pin,
                          friend.isFavorite,
                          friend.nickname,
                          friend.muteRemainingLabel,
                          isMuted,
                          globalMuted,
                        ),
                      _SheetStep.duration => _buildDuration(
                          context,
                          p,
                          friendsState,
                          friend.id,
                          friend.label,
                        ),
                      _SheetStep.block => _buildBlock(
                          context,
                          p,
                          friendsState,
                          friend.id,
                          friend.label,
                        ),
                      _SheetStep.report => _buildReport(
                          context,
                          p,
                          friendsState,
                          friend.id,
                          friend.label,
                        ),
                      _SheetStep.nickname => _buildNickname(
                          context,
                          p,
                          friendsState,
                          friend.id,
                          friend.displayName,
                        ),
                    },
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMain(
    BuildContext context,
    KendaPalette p,
    FriendsProvider state,
    String friendId,
    String label,
    String displayName,
    String pin,
    bool isFavorite,
    String? nickname,
    String muteRemaining,
    bool isMuted,
    bool globalMuted,
  ) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // Top row: small circular flag button left | favorite & nickname right
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            KendaIconButton(
              icon: Icons.flag_rounded,
              backgroundColor: p.bgSurfaceElevated,
              iconColor: p.textSecondary,
              size: 40,
              iconSize: 20,
              tooltip: 'Report $label',
              onPressed: () => setState(() => _step = _SheetStep.report),
            ),
            Row(
              children: [
                KendaIconButton(
                  icon: isFavorite
                      ? Icons.star_rounded
                      : Icons.star_outline_rounded,
                  backgroundColor: p.bgSurfaceElevated,
                  iconColor: isFavorite
                      ? KendaColors.accentYellow
                      : p.textSecondary,
                  size: 40,
                  iconSize: 20,
                  tooltip: isFavorite ? 'Unfavorite' : 'Favorite',
                  onPressed: () async {
                    await state.toggleFavorite(friendId);
                    if (context.mounted) {
                      showKendaToast(
                        context,
                        isFavorite
                            ? 'removed from favorites'
                            : 'added to favorites ★',
                      );
                    }
                  },
                ),
                const SizedBox(width: 8),
                KendaIconButton(
                  icon: Icons.edit_rounded,
                  backgroundColor: p.bgSurfaceElevated,
                  iconColor: p.textSecondary,
                  size: 40,
                  iconSize: 18,
                  tooltip: 'Set nickname',
                  onPressed: () {
                    _nicknameCtrl.text = nickname ?? '';
                    setState(() => _step = _SheetStep.nickname);
                  },
                ),
                const SizedBox(width: 8),
                KendaIconButton(
                  icon: Icons.block_rounded,
                  backgroundColor: p.bgSurfaceElevated,
                  iconColor: p.danger,
                  size: 40,
                  iconSize: 18,
                  tooltip: 'Block or remove',
                  onPressed: () => setState(() => _step = _SheetStep.block),
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 8),
        // Huge centered #7C3AED purple mute circle (Stitch Screen 11!)
        Container(
          width: 72,
          height: 72,
          decoration: const BoxDecoration(
            color: KendaColors.tertiary,
            shape: BoxShape.circle,
          ),
          child: const Icon(
            Icons.volume_off_rounded,
            color: Colors.white,
            size: 36,
          ),
        ),
        const SizedBox(height: 14),
        Text(
          'mute',
          style: KendaTypography.displayLgMobile(p.textPrimary),
        ),
        const SizedBox(height: 6),
        Text(
          isMuted && muteRemaining.isNotEmpty
              ? '$muteRemaining · #$pin'
              : 'you will appear as "do not disturb"\nno sound will play out loud',
          textAlign: TextAlign.center,
          style: KendaTypography.bodyMd(p.textSecondary),
        ),
        const SizedBox(height: 20),
        // Giant purple pill `mute Devi`
        KendaPillButton(
          label: isMuted ? 'unmute $label' : 'mute $label',
          variant: isMuted
              ? KendaButtonVariant.dark
              : KendaButtonVariant.purple,
          onPressed: () async {
            if (isMuted) {
              await state.unmuteFriend(friendId);
              if (context.mounted) {
                showKendaToast(context, '$label unmuted');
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
        const SizedBox(height: 12),
        // Subtle text button `mute everyone`
        KendaPressScale(
          onTap: () async {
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
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 16),
            child: Text(
              globalMuted ? 'unmute everyone' : 'mute everyone',
              style: KendaTypography.titleMd(p.textSecondary),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildNickname(
    BuildContext context,
    KendaPalette p,
    FriendsProvider state,
    String friendId,
    String displayName,
  ) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          'private nickname',
          style: KendaTypography.headlineMd(p.textPrimary),
        ),
        const SizedBox(height: 6),
        Text(
          'only you see this name for $displayName',
          style: KendaTypography.bodySm(p.textSecondary),
        ),
        const SizedBox(height: 16),
        TextField(
          key: const Key('friend_nickname_input'),
          controller: _nicknameCtrl,
          maxLength: 24,
          style: KendaTypography.titleLg(p.textPrimary),
          textAlign: TextAlign.center,
          decoration: InputDecoration(
            counterText: '',
            hintText: displayName,
          ),
        ),
        const SizedBox(height: 16),
        KendaPillButton(
          label: 'save nickname',
          height: 48,
          onPressed: () async {
            await state.setNickname(friendId, _nicknameCtrl.text);
            if (context.mounted) {
              showKendaToast(context, 'nickname saved');
              setState(() => _step = _SheetStep.main);
            }
          },
        ),
        const SizedBox(height: 8),
        KendaPillButton(
          label: 'cancel',
          variant: KendaButtonVariant.dark,
          height: 46,
          onPressed: () => setState(() => _step = _SheetStep.main),
        ),
      ],
    );
  }

  Widget _buildDuration(
    BuildContext context,
    KendaPalette p,
    FriendsProvider state,
    String friendId,
    String name,
  ) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          _muteGlobalScope ? 'mute everyone for:' : 'mute $name for:',
          style: KendaTypography.headlineMd(p.textPrimary),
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
    KendaPalette p,
    FriendsProvider state,
    String friendId,
    String name,
  ) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(Icons.block_rounded, size: 36, color: p.danger),
        const SizedBox(height: 10),
        Text(
          "by blocking, your friend won't be able to reach you.",
          textAlign: TextAlign.center,
          style: KendaTypography.bodyMd(p.textSecondary),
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
    KendaPalette p,
    FriendsProvider state,
    String friendId,
    String name,
  ) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(Icons.flag_rounded, size: 36, color: p.accentWarn),
        const SizedBox(height: 10),
        Text(
          'are you sure you want to report $name?',
          textAlign: TextAlign.center,
          style: KendaTypography.headlineMd(p.textPrimary),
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
