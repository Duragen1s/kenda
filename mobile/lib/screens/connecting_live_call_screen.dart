import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../models/call_state.dart';
import '../models/demo_seed.dart';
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

/// Screen 11 — Connecting & Live Call (`pull down to ghost` drag gesture, live timer,
/// animated waveform, mic mute, hold to reply PTT, speaker toggle, `#FF0000` end call).
class ConnectingLiveCallScreen extends StatefulWidget {
  const ConnectingLiveCallScreen({super.key});

  @override
  State<ConnectingLiveCallScreen> createState() =>
      _ConnectingLiveCallScreenState();
}

class _ConnectingLiveCallScreenState extends State<ConnectingLiveCallScreen> {
  double _dragOffset = 0;
  bool _isGhosted = false;

  void _enterGhostMode() {
    setState(() {
      _isGhosted = true;
      _dragOffset = 0;
    });
  }

  void _resumeFromGhost() {
    setState(() {
      _isGhosted = false;
      _dragOffset = 0;
    });
  }

  Future<void> _leaveGhostHome() async {
    final callProvider = context.read<CallProvider>();
    await callProvider.ghostCall();
    if (!mounted) return;
    showKendaToast(context, 'ghosted silently 👻');
    Navigator.maybePop(context);
  }

  Future<void> _endCall() async {
    final callProvider = context.read<CallProvider>();
    await callProvider.endCall();
    if (mounted) Navigator.maybePop(context);
  }

  @override
  Widget build(BuildContext context) {
    final callProvider = context.watch<CallProvider>();
    final friend = context.watch<FriendsProvider>().activeFriend ??
        DemoSeed.initialFriends.first;
    final call = callProvider.call;
    final peerName = call.peerName ?? friend.displayName;
    final isIncoming = call.isIncoming && call.phase == CallPhase.ringing;
    final isConnecting = call.phase == CallPhase.connecting;
    final bgColor = KendaColors.avatarColorFor(peerName);

    return Scaffold(
      backgroundColor: KendaColors.background,
      body: GestureDetector(
        onVerticalDragUpdate: (details) {
          if (details.delta.dy > 0 || _dragOffset > 0) {
            setState(() {
              _dragOffset = (_dragOffset + details.delta.dy).clamp(0, 180);
            });
          }
        },
        onVerticalDragEnd: (_) {
          if (_dragOffset > 100) {
            if (_isGhosted) {
              _resumeFromGhost();
            } else {
              _enterGhostMode();
            }
          } else {
            setState(() => _dragOffset = 0);
          }
        },
        child: Transform.translate(
          offset: Offset(0, _dragOffset * 0.6),
          child: Stack(
            fit: StackFit.expand,
            children: [
              // Friend portrait color wash beneath dark overlay
              AnimatedOpacity(
                duration: const Duration(milliseconds: 220),
                opacity: _isGhosted ? 0.45 : 1.0,
                child: Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Color.lerp(bgColor, Colors.black, 0.55) ??
                            KendaColors.background,
                        KendaColors.background.withValues(alpha: 0.92),
                      ],
                    ),
                  ),
                ),
              ),
              SafeArea(
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: KendaSpacing.pageMargin,
                    vertical: KendaSpacing.md,
                  ),
                  child: Column(
                    children: [
                      const KendaLogo(size: 32, showShadow: false),
                      const SizedBox(height: 8),
                      KendaPressScale(
                        onTap: _isGhosted ? _resumeFromGhost : _enterGhostMode,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              _isGhosted
                                  ? 'pull up to resume'
                                  : 'pull down to ghost',
                              style: KendaTypography.labelMd(
                                Colors.white.withValues(alpha: 0.85),
                              ),
                            ),
                            Icon(
                              _isGhosted
                                  ? Icons.keyboard_arrow_up_rounded
                                  : Icons.keyboard_arrow_down_rounded,
                              color: Colors.white70,
                              size: 18,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      if (!_isGhosted)
                        // State toggle pill (live audio / connecting) matching updated spec
                        Container(
                          padding: const EdgeInsets.all(4),
                          decoration: BoxDecoration(
                            color: KendaColors.surfaceContainer
                                .withValues(alpha: 0.85),
                            borderRadius:
                                BorderRadius.circular(KendaRadii.full),
                            border:
                                Border.all(color: KendaColors.outlineVariant),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              _PhaseChip(
                                label: 'live audio',
                                active: !isConnecting,
                                onTap: () =>
                                    callProvider.setCallPhase(CallPhase.live),
                              ),
                              _PhaseChip(
                                label: 'connecting',
                                active: isConnecting,
                                onTap: () => callProvider
                                    .setCallPhase(CallPhase.connecting),
                              ),
                            ],
                          ),
                        ),
                      const Spacer(),
                      if (_isGhosted) ...[
                        Container(
                          key: const Key('ghost_mode_overlay'),
                          width: double.infinity,
                          padding: const EdgeInsets.all(KendaSpacing.lg),
                          decoration: BoxDecoration(
                            color: KendaColors.surfaceContainer
                                .withValues(alpha: 0.92),
                            borderRadius: BorderRadius.circular(KendaRadii.xl),
                            border: Border.all(
                              color: KendaColors.outlineVariant,
                            ),
                          ),
                          child: Column(
                            children: [
                              const Icon(
                                Icons.visibility_off_rounded,
                                color: KendaColors.onSurfaceVariant,
                                size: 44,
                              ),
                              const SizedBox(height: KendaSpacing.sm),
                              Text(
                                'ghost mode',
                                style: KendaTypography.headlineLgMobile(
                                  Colors.white,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                "you're ghosting $peerName",
                                style: KendaTypography.titleMd(
                                  Colors.white.withValues(alpha: 0.9),
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'audio is paused while you step away',
                                textAlign: TextAlign.center,
                                style: KendaTypography.bodyMd(
                                  KendaColors.onSurfaceVariant,
                                ),
                              ),
                              const SizedBox(height: KendaSpacing.lg),
                              KendaPillButton(
                                key: const Key('ghost_resume_btn'),
                                label: 'resume',
                                onPressed: _resumeFromGhost,
                              ),
                              const SizedBox(height: KendaSpacing.sm),
                              KendaPillButton(
                                key: const Key('ghost_home_btn'),
                                label: 'home',
                                variant: KendaButtonVariant.dark,
                                onPressed: _leaveGhostHome,
                              ),
                            ],
                          ),
                        ),
                      ] else ...[
                        KendaAvatar(
                          name: peerName,
                          size: 108,
                          emoji: friend.avatarEmoji,
                          isOnline: !isConnecting,
                          showOnlineDot: true,
                          isSpeaking:
                              !isIncoming && !isConnecting && !call.micMuted,
                          borderColor: KendaColors.inverseSurface,
                          borderWidth: 3,
                        ),
                        const SizedBox(height: 18),
                        Text(
                          isIncoming
                              ? '$peerName is calling'
                              : isConnecting
                                  ? 'connecting'
                                  : '... $peerName',
                          style: KendaTypography.displayLgMobile(
                            isConnecting
                                ? Colors.white.withValues(alpha: 0.65)
                                : Colors.white,
                          ),
                        ),
                        const SizedBox(height: 8),
                        if (isIncoming) ...[
                          Text(
                            'incoming live audio',
                            style: KendaTypography.labelLg(
                              KendaColors.secondary,
                            ),
                          ),
                        ] else if (!isConnecting) ...[
                          Text(
                            call.formattedTimer,
                            style: KendaTypography.monoLg(
                              KendaColors.secondary,
                            ),
                          ),
                          const SizedBox(height: 14),
                          KendaWaveform(
                            active: !call.micMuted,
                            barCount: 11,
                            height: 32,
                            color: call.isReplying
                                ? KendaColors.accentYellow
                                : KendaColors.secondary,
                          ),
                        ] else ...[
                          const SizedBox(height: 16),
                          const SizedBox(
                            width: 24,
                            height: 24,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.5,
                              color: Colors.white60,
                            ),
                          ),
                        ],
                      ],
                      const Spacer(),
                      if (_isGhosted)
                        const SizedBox.shrink()
                      else if (isIncoming)
                        Column(
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                KendaIconButton(
                                  icon: Icons.call_end_rounded,
                                  size: 76,
                                  iconSize: 32,
                                  backgroundColor: KendaColors.primaryBright,
                                  iconColor: Colors.white,
                                  tooltip: 'Decline call',
                                  onPressed: () async {
                                    await callProvider.declineIncomingCall();
                                    if (context.mounted) {
                                      Navigator.maybePop(context);
                                    }
                                  },
                                ),
                                const SizedBox(width: 48),
                                KendaIconButton(
                                  icon: Icons.call_rounded,
                                  size: 76,
                                  iconSize: 32,
                                  backgroundColor: KendaColors.secondary,
                                  iconColor: KendaColors.inverseOnSurface,
                                  tooltip: 'Accept call',
                                  onPressed: callProvider.acceptIncomingCall,
                                ),
                              ],
                            ),
                            const SizedBox(height: 16),
                          ],
                        )
                      else if (isConnecting)
                        Column(
                          children: [
                            Container(
                              width: 80,
                              height: 80,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: KendaColors.surfaceContainer,
                                border: Border.all(
                                  color: Colors.white.withValues(alpha: 0.5),
                                  width: 4,
                                ),
                              ),
                              child: IconButton(
                                icon: const Icon(Icons.close_rounded,
                                    color: Colors.white, size: 28),
                                onPressed: _endCall,
                              ),
                            ),
                            const SizedBox(height: 12),
                          ],
                        )
                      else
                        Column(
                          children: [
                            // Hold to reply interactive PTT bubble above end-call
                            GestureDetector(
                              onTapDown: (_) => callProvider.setReplying(true),
                              onTapUp: (_) => callProvider.setReplying(false),
                              onTapCancel: () =>
                                  callProvider.setReplying(false),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 20, vertical: 10),
                                decoration: BoxDecoration(
                                  color: call.isReplying
                                      ? KendaColors.secondary
                                      : KendaColors.inverseSurface,
                                  borderRadius:
                                      BorderRadius.circular(KendaRadii.full),
                                ),
                                child: Text(
                                  call.isReplying
                                      ? 'replying live...'
                                      : 'hold to reply',
                                  style: KendaTypography.labelLg(
                                    KendaColors.inverseOnSurface,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 16),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                KendaIconButton(
                                  icon: call.micMuted
                                      ? Icons.mic_off_rounded
                                      : Icons.mic_rounded,
                                  size: 64,
                                  iconSize: 28,
                                  backgroundColor: call.micMuted
                                      ? KendaColors.tertiary
                                      : KendaColors.surfaceHigh,
                                  tooltip: call.micMuted
                                      ? 'Unmute mic'
                                      : 'Mute mic',
                                  onPressed: callProvider.toggleMicMute,
                                ),
                                const SizedBox(width: 28),
                                KendaIconButton(
                                  icon: Icons.close_rounded,
                                  size: 80,
                                  iconSize: 34,
                                  backgroundColor: KendaColors.primaryBright,
                                  iconColor: Colors.white,
                                  tooltip: 'End call',
                                  onPressed: _endCall,
                                ),
                                const SizedBox(width: 28),
                                KendaIconButton(
                                  icon: call.speakerOn
                                      ? Icons.volume_up_rounded
                                      : Icons.hearing_rounded,
                                  size: 64,
                                  iconSize: 28,
                                  backgroundColor: call.speakerOn
                                      ? KendaColors.inverseSurface
                                      : KendaColors.surfaceHigh,
                                  iconColor: call.speakerOn
                                      ? KendaColors.inverseOnSurface
                                      : Colors.white,
                                  tooltip: 'Toggle speaker',
                                  onPressed: callProvider.toggleSpeaker,
                                ),
                              ],
                            ),
                            const SizedBox(height: 16),
                          ],
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PhaseChip extends StatelessWidget {
  const _PhaseChip({
    required this.label,
    required this.active,
    required this.onTap,
  });

  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return KendaPressScale(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        decoration: BoxDecoration(
          color: active ? KendaColors.inverseSurface : Colors.transparent,
          borderRadius: BorderRadius.circular(KendaRadii.full),
        ),
        child: Text(
          label,
          style: KendaTypography.labelSm(
            active
                ? KendaColors.inverseOnSurface
                : KendaColors.onSurfaceVariant,
          ),
        ),
      ),
    );
  }
}
