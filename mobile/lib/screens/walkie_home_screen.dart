import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../config/routes.dart';
import '../models/activity_event.dart';
import '../models/call_state.dart';
import '../models/demo_seed.dart';
import '../services/signaling_service.dart';
import '../state/activity_provider.dart';
import '../state/auth_provider.dart';
import '../state/call_provider.dart';
import '../state/friends_provider.dart';
import '../state/settings_provider.dart';
import '../theme/kenda_colors.dart';
import '../theme/kenda_palette.dart';
import '../theme/kenda_theme.dart';
import '../theme/kenda_typography.dart';
import '../widgets/kenda_avatar.dart';
import '../widgets/kenda_button.dart';
import '../widgets/kenda_logo.dart';
import '../widgets/kenda_press_scale.dart';
import '../widgets/kenda_responsive_shell.dart';
import '../widgets/kenda_toast.dart';
import '../widgets/kenda_waveform.dart';

/// Screen 03 — Walkie-Talkie Home matching Google Stitch pixel-for-pixel on mobile:
/// Full-bleed portrait photo, centered `KendaLogo` + top-right user portrait,
/// `👋 Devi ⌄` pill, white `hold to talk` speech bubble, and 3-slot portrait carousel.
/// Supports Hold-to-Talk & Tap-to-Toggle PTT, quick emoji pings, and connection status dot.
/// NO bottom nav bar on mobile (`<600px`); tablet/desktop wrap via `KendaResponsiveShell`.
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
  bool _showEmojiBar = false;
  String? _floatingEmoji;
  int _lastSeenNonce = 0;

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

  void _triggerEmoji(String emoji) {
    setState(() => _floatingEmoji = emoji);
    Future.delayed(const Duration(milliseconds: 1200), () {
      if (mounted && _floatingEmoji == emoji) {
        setState(() => _floatingEmoji = null);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = context.kenda;
    final friendsState = context.watch<FriendsProvider>();
    final callState = context.watch<CallProvider>();
    final auth = context.watch<AuthProvider>();
    final settings = context.watch<SettingsProvider>();
    final user = auth.currentOrDemoUser;

    if (callState.emojiPingNonce != _lastSeenNonce &&
        callState.lastEmojiPing != null) {
      _lastSeenNonce = callState.emojiPingNonce;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _triggerEmoji(callState.lastEmojiPing!);
      });
    }

    final activeFriend =
        friendsState.activeFriend ?? DemoSeed.initialFriends.first;
    final prevFriend = friendsState.previousFriend;
    final nextFriend = friendsState.nextFriend;
    final isMuted = activeFriend.isEffectivelyMuted ||
        friendsState.globalMute.isCurrentlyActive;
    final isTalking = callState.isHoldingPtt;
    final isTapMode = settings.isTapToTogglePtt;

    final presetColors =
        KendaColors.wallpaperPresets[settings.wallpaperPreset] ??
            KendaColors.wallpaperPresets['default']!;
    final isDefaultWallpaper = settings.wallpaperPreset == 'default';

    if (isTalking && !_rippleController.isAnimating) {
      _rippleController.repeat();
    } else if (!isTalking && _rippleController.isAnimating) {
      _rippleController.stop();
      _rippleController.reset();
    }

    final bubbleText = switch (callState.pttStatus) {
      PttStatus.speaking => 'speaking live...',
      PttStatus.receiving => '${activeFriend.label} is talking',
      PttStatus.mutedBlocked => 'muted — tap to unmute',
      PttStatus.idle => isMuted
          ? 'muted (dnd)'
          : (isTapMode ? 'tap to talk' : 'hold to talk'),
    };

    final connStatus = (auth.isDemoActive || friendsState.usingDemoData)
        ? ('demo', KendaColors.accentYellow)
        : switch (callState.connectionState) {
            SignalingConnectionState.connected => ('live', KendaColors.secondary),
            SignalingConnectionState.connecting =>
              ('reconnecting', KendaColors.accentYellow),
            SignalingConnectionState.disconnected =>
              ('offline', KendaColors.error),
          };

    final portraitAsset = KendaPortraits.forFriend(
      activeFriend.displayName,
      id: activeFriend.id,
    );

    final content = Scaffold(
      backgroundColor: isDefaultWallpaper ? Colors.black : presetColors.last,
      body: Stack(
        fit: StackFit.expand,
        children: [
          // Full-bleed Stitch portrait photo (or custom wallpaper preset)
          if (isDefaultWallpaper)
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 280),
              child: Image.asset(
                portraitAsset,
                key: ValueKey(portraitAsset),
                fit: BoxFit.cover,
                alignment: const Alignment(0, -0.55),
                width: double.infinity,
                height: double.infinity,
                errorBuilder: (_, _, _) => Container(
                  color: KendaColors.avatarColorFor(activeFriend.displayName),
                ),
              ),
            )
          else
            AnimatedContainer(
              duration: const Duration(milliseconds: 300),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    presetColors.first,
                    Color.lerp(presetColors.first, presetColors.last, 0.55) ??
                        presetColors.last,
                    presetColors.last,
                  ],
                ),
              ),
            ),
          // Stitch atmospheric gradient scrim so portrait stays crisp & HUD pops
          Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Colors.black.withValues(alpha: 0.35),
                  Colors.black.withValues(alpha: 0.12),
                  Colors.black.withValues(alpha: 0.48),
                  Colors.black.withValues(alpha: 0.90),
                ],
                stops: const [0.0, 0.35, 0.68, 1.0],
              ),
            ),
          ),
          // Floating emoji ping animation
          if (_floatingEmoji != null)
            Center(
              child: Padding(
                padding: const EdgeInsets.only(bottom: 120),
                child: TweenAnimationBuilder<double>(
                  key: ValueKey('emoji_${callState.emojiPingNonce}'),
                  tween: Tween(begin: 0.6, end: 1.35),
                  duration: const Duration(milliseconds: 500),
                  curve: Curves.elasticOut,
                  builder: (_, scale, child) => Transform.scale(
                    scale: scale,
                    child: child,
                  ),
                  child: Text(
                    _floatingEmoji!,
                    style: const TextStyle(fontSize: 84),
                  ),
                ),
              ),
            ),
          // Waveform while speaking live
          if (isTalking)
            const Center(
              child: Padding(
                padding: EdgeInsets.only(bottom: 100),
                child: KendaWaveform(
                  active: true,
                  barCount: 11,
                  height: 38,
                  color: KendaColors.secondary,
                ),
              ),
            ),
          // Foreground Stitch HUD
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: KendaSpacing.pageMargin,
                vertical: KendaSpacing.md,
              ),
              child: Column(
                children: [
                  // Top Bar: subtle add-friend left | centered KendaLogo + live dot | user portrait right
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      KendaIconButton(
                        icon: Icons.person_add_alt_1_rounded,
                        tooltip: 'Add friend by #PIN',
                        size: 40,
                        iconSize: 20,
                        backgroundColor: Colors.black.withValues(alpha: 0.38),
                        iconColor: Colors.white,
                        onPressed: () => Navigator.pushNamed(
                          context,
                          AppRoutes.addFriendPin,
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
                            const KendaLogo(size: 36, showShadow: false),
                            const SizedBox(height: 4),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 8, vertical: 2),
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: 0.45),
                                borderRadius:
                                    BorderRadius.circular(KendaRadii.full),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Container(
                                    width: 6,
                                    height: 6,
                                    decoration: BoxDecoration(
                                      color: connStatus.$2,
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    connStatus.$1,
                                    style: KendaTypography.labelSm(Colors.white)
                                        .copyWith(fontSize: 10),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      // Right: current user circular portrait opening Friends Drawer (Stitch Screen 03!)
                      KendaPressScale(
                        semanticLabel: 'Open friends and settings',
                        onTap: () => Navigator.pushNamed(
                          context,
                          AppRoutes.friendsDrawer,
                        ),
                        child: KendaAvatar(
                          name: user.displayName,
                          assetPath: KendaPortraits.currentUser,
                          size: 42,
                          borderColor: Colors.white.withValues(alpha: 0.85),
                          borderWidth: 2,
                        ),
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
                              style: KendaTypography.labelLg(Colors.white),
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
                            iconColor: Colors.black,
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
                  // Friend name pill matching Stitch: `👋 Devi ⌄`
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
                        color: Colors.black.withValues(alpha: 0.48),
                        borderRadius: BorderRadius.circular(KendaRadii.full),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.16),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (activeFriend.isFavorite) ...[
                            const Icon(
                              Icons.star_rounded,
                              color: KendaColors.accentYellow,
                              size: 18,
                            ),
                            const SizedBox(width: 4),
                          ] else ...[
                            const Text('👋', style: TextStyle(fontSize: 20)),
                            const SizedBox(width: 8),
                          ],
                          Flexible(
                            child: Text(
                              activeFriend.label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: KendaTypography.headlineLgMobile(
                                Colors.white,
                              ),
                            ),
                          ),
                          const SizedBox(width: 4),
                          const Icon(
                            Icons.keyboard_arrow_down_rounded,
                            color: Colors.white70,
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (activeFriend.statusText != null &&
                      activeFriend.statusText!.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Text(
                      activeFriend.statusText!,
                      style: KendaTypography.bodySm(
                        Colors.white.withValues(alpha: 0.78),
                      ),
                    ),
                  ],
                  const SizedBox(height: 10),
                  // Subtle Stitch action row: emoji ping toggle | live call | activity
                  Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      _FrostedMiniPill(
                        icon: Icons.bolt_rounded,
                        iconColor: KendaColors.secondary,
                        label: 'live call',
                        onTap: () async {
                          await callState.startLiveCall(activeFriend);
                          if (context.mounted) {
                            Navigator.pushNamed(context, AppRoutes.liveCall);
                          }
                        },
                      ),
                      _FrostedMiniPill(
                        icon: Icons.mood_rounded,
                        iconColor: KendaColors.accentYellow,
                        label: 'ping',
                        onTap: () =>
                            setState(() => _showEmojiBar = !_showEmojiBar),
                      ),
                      _FrostedMiniPill(
                        icon: Icons.history_rounded,
                        iconColor: Colors.white,
                        label: 'activity',
                        onTap: () =>
                            Navigator.pushNamed(context, AppRoutes.activity),
                      ),
                    ],
                  ),
                  if (_showEmojiBar) ...[
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.65),
                        borderRadius: BorderRadius.circular(KendaRadii.full),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.16),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          for (final emoji in const ['👋', '⚡', '😂', '❤️', '🔥', '👍'])
                            GestureDetector(
                              onTap: () {
                                callState.sendEmojiPing(activeFriend, emoji);
                                context.read<ActivityProvider>().addLocalEvent(
                                      ActivityEvent(
                                        id: 'act-${DateTime.now().millisecondsSinceEpoch}',
                                        type: ActivityEventType.emojiPing,
                                        peerId: activeFriend.id,
                                        peerName: activeFriend.label,
                                        peerPin: activeFriend.pin,
                                        emoji: emoji,
                                        createdAt: DateTime.now(),
                                      ),
                                    );
                                _triggerEmoji(emoji);
                                setState(() => _showEmojiBar = false);
                                showKendaToast(
                                  context,
                                  'sent $emoji to ${activeFriend.label.toLowerCase()}',
                                );
                              },
                              child: Padding(
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 8),
                                child: Text(
                                  emoji,
                                  style: const TextStyle(fontSize: 22),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),
                  // Iconic Stitch white speech bubble tooltip (`hold to talk`)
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
                                  : Colors.white,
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
                            isMuted ? Colors.white : Colors.black,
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
                                    : Colors.white,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  // Exact Stitch 3-slot Avatar Carousel & Giant Tactile PTT Button
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      // Left Slot: Previous Friend (only when distinct from right slot), otherwise lock-screen preview
                      if (prevFriend != null &&
                          prevFriend.id != activeFriend.id &&
                          prevFriend.id != nextFriend?.id)
                        Opacity(
                          opacity: 0.75,
                          child: KendaPressScale(
                            semanticLabel: 'Switch to ${prevFriend.label}',
                            onTap: friendsState.cyclePreviousFriend,
                            child: KendaAvatar(
                              name: prevFriend.displayName,
                              assetPath: KendaPortraits.forFriend(
                                prevFriend.displayName,
                                id: prevFriend.id,
                              ),
                              size: 64,
                              isOnline: prevFriend.isOnline,
                              borderColor: Colors.white24,
                              borderWidth: 2,
                            ),
                          ),
                        )
                      else
                        KendaIconButton(
                          icon: Icons.add_rounded,
                          size: 64,
                          backgroundColor: Colors.black.withValues(alpha: 0.45),
                          borderColor: Colors.white24,
                          iconColor: Colors.white,
                          tooltip: 'Add friend',
                          onPressed: () => Navigator.pushNamed(
                            context,
                            AppRoutes.addFriendPin,
                          ),
                        ),
                      const SizedBox(width: 24),
                      // Center: Giant 98px active friend portrait with white ring & green online dot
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
                                    width: 98 + (32 * t),
                                    height: 98 + (32 * t),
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
                              label: isTapMode
                                  ? 'Tap to talk to ${activeFriend.label}'
                                  : 'Hold to talk to ${activeFriend.label}',
                              child: GestureDetector(
                                onTap: isTapMode
                                    ? () {
                                        if (isTalking) {
                                          callState.stopPtt(activeFriend);
                                        } else {
                                          callState.startPtt(
                                            activeFriend,
                                            isMuted: isMuted,
                                          );
                                        }
                                      }
                                    : null,
                                onTapDown: isTapMode
                                    ? null
                                    : (_) => callState.startPtt(
                                          activeFriend,
                                          isMuted: isMuted,
                                        ),
                                onTapUp: isTapMode
                                    ? null
                                    : (_) => callState.stopPtt(activeFriend),
                                onTapCancel: isTapMode
                                    ? null
                                    : () => callState.stopPtt(activeFriend),
                                child: AnimatedScale(
                                  scale: isTalking ? 0.94 : 1.0,
                                  duration: KendaMotion.stateChange,
                                  child: KendaAvatar(
                                    name: activeFriend.displayName,
                                    assetPath: portraitAsset,
                                    size: 98,
                                    isOnline: activeFriend.isOnline,
                                    showOnlineDot: true,
                                    isMuted: isMuted,
                                    isSpeaking: isTalking,
                                    borderColor: Colors.white,
                                    borderWidth: 4,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 24),
                      // Right Slot: Next Friend Switcher (or Mute toggle if only 1 friend)
                      if (nextFriend != null && nextFriend.id != activeFriend.id)
                        Opacity(
                          opacity: 0.75,
                          child: KendaPressScale(
                            semanticLabel: 'Switch to ${nextFriend.label}',
                            onTap: friendsState.cycleNextFriend,
                            child: KendaAvatar(
                              name: nextFriend.displayName,
                              assetPath: KendaPortraits.forFriend(
                                nextFriend.displayName,
                                id: nextFriend.id,
                              ),
                              size: 64,
                              isOnline: nextFriend.isOnline,
                              borderColor: Colors.white24,
                              borderWidth: 2,
                            ),
                          ),
                        )
                      else
                        KendaIconButton(
                          icon: isMuted
                              ? Icons.volume_off_rounded
                              : Icons.volume_up_rounded,
                          size: 64,
                          backgroundColor: isMuted
                              ? p.actionMute
                              : Colors.black.withValues(alpha: 0.45),
                          borderColor: Colors.white24,
                          iconColor: Colors.white,
                          tooltip: isMuted ? 'Unmute' : 'Mute',
                          onPressed: () {
                            if (isMuted) {
                              friendsState.unmuteFriend(activeFriend.id);
                            } else {
                              friendsState.muteFriend(
                                activeFriend.id,
                                durationMinutes: 60,
                              );
                            }
                          },
                        ),
                    ],
                  ),
                  const SizedBox(height: 14),
                ],
              ),
            ),
          ),
        ],
      ),
    );

    return KendaResponsiveShell(
      activeTab: KendaNavTab.talk,
      mobileFullBleed: true,
      child: content,
    );
  }
}

class _FrostedMiniPill extends StatelessWidget {
  const _FrostedMiniPill({
    required this.icon,
    required this.iconColor,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final Color iconColor;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return KendaPressScale(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.48),
          borderRadius: BorderRadius.circular(KendaRadii.full),
          border: Border.all(color: Colors.white.withValues(alpha: 0.16)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 15, color: iconColor),
            const SizedBox(width: 4),
            Text(label, style: KendaTypography.labelSm(Colors.white)),
          ],
        ),
      ),
    );
  }
}
