import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../config/routes.dart';
import '../models/call_state.dart';
import '../models/demo_seed.dart';
import '../state/auth_provider.dart';
import '../state/call_provider.dart';
import '../state/friends_provider.dart';
import '../theme/kenda_colors.dart';
import '../theme/kenda_theme.dart';
import '../theme/kenda_typography.dart';
import '../widgets/kenda_avatar.dart';
import '../widgets/kenda_button.dart';
import '../widgets/kenda_logo.dart';
import '../widgets/kenda_press_scale.dart';
import '../widgets/kenda_toast.dart';
import '../widgets/kenda_waveform.dart';

/// Screen 03 — Walkie-Talkie Home (active friend full-bleed backdrop, giant tactile PTT button w/ ripple,
/// `#FF0000` request count badge, `#7C3AED` mute toggle, live activity preview trigger, drawer button).
class WalkieHomeScreen extends StatefulWidget {
  const WalkieHomeScreen({super.key});

  @override
  State<WalkieHomeScreen> createState() => _WalkieHomeScreenState();
}

class _WalkieHomeScreenState extends State<WalkieHomeScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _rippleController = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  );

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<AuthProvider>().ensureDemoSession();
    });
  }

  @override
  void dispose() {
    _rippleController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final friendsState = context.watch<FriendsProvider>();
    final callState = context.watch<CallProvider>();
    final auth = context.watch<AuthProvider>();

    final activeFriend =
        friendsState.activeFriend ?? DemoSeed.initialFriends.first;
    final nextFriend = friendsState.nextFriend;
    final isMuted = activeFriend.isEffectivelyMuted ||
        friendsState.globalMute.isCurrentlyActive;
    final isTalking = callState.isHoldingPtt;
    final bgColor = KendaColors.avatarColorFor(activeFriend.displayName);

    if (isTalking && !_rippleController.isAnimating) {
      _rippleController.repeat();
    } else if (!isTalking && _rippleController.isAnimating) {
      _rippleController.stop();
      _rippleController.reset();
    }

    final bubbleText = switch (callState.pttStatus) {
      PttStatus.speaking => 'speaking live...',
      PttStatus.receiving => '${activeFriend.displayName} is talking',
      PttStatus.mutedBlocked => 'muted — tap to unmute',
      PttStatus.idle => isMuted ? 'muted (dnd)' : 'hold to talk',
    };

    return Scaffold(
      backgroundColor: KendaColors.background,
      body: Stack(
        fit: StackFit.expand,
        children: [
          // Full-bleed gradient portrait backdrop representing the active friend
          AnimatedContainer(
            duration: const Duration(milliseconds: 300),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Color.lerp(bgColor, Colors.black, 0.25) ?? bgColor,
                  Color.lerp(bgColor, Colors.black, 0.65) ?? KendaColors.background,
                  KendaColors.background,
                ],
                stops: const [0.0, 0.55, 1.0],
              ),
            ),
          ),
          // Ambient large portrait monogram/emoji in center backdrop
          Center(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 140),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (activeFriend.avatarEmoji != null)
                    Text(
                      activeFriend.avatarEmoji!,
                      style: const TextStyle(fontSize: 96),
                    )
                  else
                    Text(
                      activeFriend.displayName.substring(0, 1).toUpperCase(),
                      style: KendaTypography.displayLg(
                        Colors.white.withValues(alpha: 0.2),
                      ).copyWith(fontSize: 132, height: 1),
                    ),
                  if (isTalking) ...[
                    const SizedBox(height: 16),
                    const KendaWaveform(
                      active: true,
                      barCount: 11,
                      height: 36,
                      color: KendaColors.secondary,
                    ),
                  ],
                ],
              ),
            ),
          ),
          // Foreground HUD
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: KendaSpacing.pageMargin,
                vertical: KendaSpacing.md,
              ),
              child: Column(
                children: [
                  // Top Bar: live activity preview | center logo (opens drawer) | mute toggle
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      KendaIconButton(
                        icon: Icons.lock_clock_rounded,
                        tooltip: 'Lock screen live activity preview',
                        backgroundColor: Colors.black.withValues(alpha: 0.45),
                        onPressed: () => Navigator.pushNamed(
                          context,
                          AppRoutes.lockedPreview,
                        ),
                      ),
                      KendaPressScale(
                        semanticLabel: 'Open profile and friends drawer',
                        onTap: () => Navigator.pushNamed(
                          context,
                          AppRoutes.friendsDrawer,
                        ),
                        child: Column(
                          children: [
                            const KendaLogo(size: 40, showShadow: false),
                            if (auth.isDemoActive ||
                                friendsState.usingDemoData) ...[
                              const SizedBox(height: 4),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 8, vertical: 2),
                                decoration: BoxDecoration(
                                  color: Colors.black.withValues(alpha: 0.5),
                                  borderRadius:
                                      BorderRadius.circular(KendaRadii.full),
                                ),
                                child: Text(
                                  'demo mode',
                                  style: KendaTypography.labelSm(
                                    KendaColors.accentYellow,
                                  ).copyWith(fontSize: 10),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      KendaIconButton(
                        icon: isMuted
                            ? Icons.volume_off_rounded
                            : Icons.volume_up_rounded,
                        tooltip: isMuted ? 'Unmute' : 'Mute / DND',
                        backgroundColor: isMuted
                            ? KendaColors.tertiary
                            : Colors.black.withValues(alpha: 0.45),
                        onPressed: () async {
                          if (friendsState.globalMute.isCurrentlyActive) {
                            await friendsState.unmuteEveryone();
                            if (context.mounted) {
                              showKendaToast(context, 'everyone unmuted');
                            }
                          } else if (activeFriend.isEffectivelyMuted) {
                            await friendsState.unmuteFriend(activeFriend.id);
                            if (context.mounted) {
                              showKendaToast(
                                  context, '${activeFriend.displayName} unmuted');
                            }
                          } else {
                            await friendsState.muteFriend(
                              activeFriend.id,
                              durationMinutes: 60,
                            );
                            if (context.mounted) {
                              showKendaToast(
                                context,
                                'muted ${activeFriend.displayName} (1h)',
                                backgroundColor: KendaColors.tertiary,
                                textColor: Colors.white,
                              );
                            }
                          }
                        },
                      ),
                    ],
                  ),
                  if (callState.call.isIncoming) ...[
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: KendaColors.surfaceContainer
                            .withValues(alpha: 0.94),
                        borderRadius: BorderRadius.circular(KendaRadii.full),
                        border: Border.all(
                          color: KendaColors.secondary.withValues(alpha: 0.6),
                        ),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.ring_volume_rounded,
                            color: KendaColors.secondary,
                            size: 20,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              '${callState.call.peerName ?? 'friend'} is calling',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: KendaTypography.labelLg(
                                KendaColors.onSurface,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          KendaIconButton(
                            icon: Icons.call_end_rounded,
                            size: 38,
                            iconSize: 18,
                            backgroundColor: KendaColors.primaryBright,
                            iconColor: Colors.white,
                            tooltip: 'Decline incoming call',
                            onPressed: callState.declineIncomingCall,
                          ),
                          const SizedBox(width: 8),
                          KendaIconButton(
                            icon: Icons.call_rounded,
                            size: 38,
                            iconSize: 18,
                            backgroundColor: KendaColors.secondary,
                            iconColor: KendaColors.inverseOnSurface,
                            tooltip: 'Accept incoming call',
                            onPressed: () async {
                              await callState.acceptIncomingCall();
                              if (context.mounted) {
                                Navigator.pushNamed(context, AppRoutes.liveCall);
                              }
                            },
                          ),
                        ],
                      ),
                    ),
                  ],
                  const Spacer(),
                  // Active friend selector pill (`👋 Devi ⌄` opens Friend Options 12)
                  KendaPressScale(
                    onTap: () => Navigator.pushNamed(
                      context,
                      AppRoutes.friendOptions,
                      arguments: activeFriend.id,
                    ),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 18, vertical: 8),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.45),
                        borderRadius: BorderRadius.circular(KendaRadii.full),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.14),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Text('👋', style: TextStyle(fontSize: 20)),
                          const SizedBox(width: 8),
                          Flexible(
                            child: Text(
                              activeFriend.displayName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: KendaTypography.headlineLgMobile(),
                            ),
                          ),
                          const SizedBox(width: 4),
                          const Icon(
                            Icons.keyboard_arrow_down_rounded,
                            color: KendaColors.onSurfaceVariant,
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  // Quick Live Call button
                  KendaPressScale(
                    onTap: () async {
                      await callState.startLiveCall(activeFriend);
                      if (context.mounted) {
                        Navigator.pushNamed(context, AppRoutes.liveCall);
                      }
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 6),
                      decoration: BoxDecoration(
                        color: KendaColors.surfaceContainer.withValues(alpha: 0.85),
                        borderRadius: BorderRadius.circular(KendaRadii.full),
                        border: Border.all(color: KendaColors.outlineVariant),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.bolt_rounded,
                              size: 16, color: KendaColors.secondary),
                          const SizedBox(width: 4),
                          Text(
                            'start live call',
                            style: KendaTypography.labelSm(KendaColors.onSurface),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  // Speech bubble tooltip (`hold to talk`)
                  Column(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 18, vertical: 10),
                        decoration: BoxDecoration(
                          color: isTalking
                              ? KendaColors.secondary
                              : isMuted
                                  ? KendaColors.tertiary
                                  : KendaColors.inverseSurface,
                          borderRadius: BorderRadius.circular(KendaRadii.full),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.35),
                              blurRadius: 12,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: Text(
                          bubbleText,
                          style: KendaTypography.labelLg(
                            isMuted
                                ? Colors.white
                                : KendaColors.inverseOnSurface,
                          ),
                        ),
                      ),
                      Transform.rotate(
                        angle: 0.785398,
                        child: Transform.translate(
                          offset: const Offset(-3, -3),
                          child: Container(
                            width: 10,
                            height: 10,
                            color: isTalking
                                ? KendaColors.secondary
                                : isMuted
                                    ? KendaColors.tertiary
                                    : KendaColors.inverseSurface,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  // Bottom 3-slot Avatar Carousel & Giant Tactile PTT Button
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      // Left Slot: Pending Friend Request Badge (`#FF0000` when >0)
                      KendaPressScale(
                        semanticLabel:
                            '${friendsState.pendingRequestCount} pending friend requests',
                        onTap: () => Navigator.pushNamed(
                          context,
                          AppRoutes.incomingRequest,
                        ),
                        child: Container(
                          width: 64,
                          height: 64,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: friendsState.pendingRequestCount > 0
                                ? KendaColors.primaryBright
                                : KendaColors.surfaceContainer,
                            border: Border.all(
                              color: friendsState.pendingRequestCount > 0
                                  ? Colors.white.withValues(alpha: 0.4)
                                  : KendaColors.outlineVariant,
                              width: 1.5,
                            ),
                          ),
                          child: Center(
                            child: friendsState.pendingRequestCount > 0
                                ? Text(
                                    '${friendsState.pendingRequestCount}',
                                    style: KendaTypography.headlineMd(
                                      Colors.white,
                                    ),
                                  )
                                : const Icon(
                                    Icons.person_add_alt_1_rounded,
                                    color: KendaColors.onSurfaceVariant,
                                  ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 24),
                      // Center: Giant tactile PTT hold-to-talk avatar button with animated ripple
                      SizedBox(
                        width: 120,
                        height: 120,
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            if (isTalking)
                              AnimatedBuilder(
                                animation: _rippleController,
                                builder: (context, _) {
                                  final t = _rippleController.value;
                                  return Container(
                                    width: 96 + (32 * t),
                                    height: 96 + (32 * t),
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                        color: KendaColors.secondary
                                            .withValues(alpha: 1.0 - t),
                                        width: 4,
                                      ),
                                    ),
                                  );
                                },
                              ),
                            Semantics(
                              button: true,
                              label: 'Hold to talk to ${activeFriend.displayName}',
                              child: GestureDetector(
                                onTapDown: (_) => callState.startPtt(
                                  activeFriend,
                                  isMuted: isMuted,
                                ),
                                onTapUp: (_) =>
                                    callState.stopPtt(activeFriend),
                                onTapCancel: () =>
                                    callState.stopPtt(activeFriend),
                                child: AnimatedScale(
                                  scale: isTalking ? 0.94 : 1.0,
                                  duration: KendaMotion.stateChange,
                                  child: KendaAvatar(
                                    name: activeFriend.displayName,
                                    size: 98,
                                    colorHex: activeFriend.avatarColorHex,
                                    emoji: activeFriend.avatarEmoji,
                                    isOnline: activeFriend.isOnline,
                                    showOnlineDot: true,
                                    isMuted: isMuted,
                                    isSpeaking: isTalking,
                                    borderColor: KendaColors.inverseSurface,
                                    borderWidth: 4,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 24),
                      // Right Slot: Next Friend Switcher
                      if (nextFriend != null)
                        KendaPressScale(
                          semanticLabel: 'Switch to ${nextFriend.displayName}',
                          onTap: friendsState.cycleNextFriend,
                          child: KendaAvatar(
                            name: nextFriend.displayName,
                            size: 64,
                            colorHex: nextFriend.avatarColorHex,
                            emoji: nextFriend.avatarEmoji,
                            isOnline: nextFriend.isOnline,
                            showOnlineDot: true,
                            borderColor: KendaColors.outlineVariant,
                            borderWidth: 2,
                          ),
                        )
                      else
                        KendaIconButton(
                          icon: Icons.add_rounded,
                          size: 64,
                          backgroundColor: KendaColors.surfaceContainer,
                          borderColor: KendaColors.outlineVariant,
                          tooltip: 'Add friend',
                          onPressed: () => Navigator.pushNamed(
                            context,
                            AppRoutes.addFriendPin,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 16),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
