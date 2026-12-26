import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../models/call_state.dart';
import '../models/demo_seed.dart';
import '../services/signaling_service.dart';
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

/// Screen 10 — Live Audio & Ghost Mode matching Google Stitch pixel-for-pixel:
/// Full-bleed friend portrait photo, top centered `KendaLogo` + `pull down to ghost ⌄`
/// translucent pill + top-right user portrait, bottom 3 huge circular buttons
/// (dark `mic_off`, bright red `×`, solid white `volume_up`).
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
    final user = context.watch<AuthProvider>().currentOrDemoUser;
    final friend = context.watch<FriendsProvider>().activeFriend ??
        DemoSeed.initialFriends.first;
    final call = callProvider.call;
    final peerName = call.peerName ?? friend.displayName;
    final isIncoming = call.isIncoming && call.phase == CallPhase.ringing;
    final isConnecting = call.phase == CallPhase.connecting;
    final portraitAsset = KendaPortraits.forFriend(peerName, id: friend.id);

    final qualityText = switch (callProvider.connectionState) {
      SignalingConnectionState.connected => 'hd audio',
      SignalingConnectionState.connecting => 'reconnecting',
      SignalingConnectionState.disconnected => 'demo audio',
    };

    return Scaffold(
      backgroundColor: Colors.black,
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
              // Full-bleed friend portrait matching Stitch Screen 10
              AnimatedOpacity(
                duration: const Duration(milliseconds: 220),
                opacity: _isGhosted ? 0.35 : 0.92,
                child: Image.asset(
                  portraitAsset,
                  fit: BoxFit.cover,
                  alignment: const Alignment(0, -0.55),
                  width: double.infinity,
                  height: double.infinity,
                  errorBuilder: (_, _, _) => Container(
                    color: KendaColors.avatarColorFor(peerName),
                  ),
                ),
              ),
              // Atmospheric dark vignette backdrop for focus
              Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.black.withValues(alpha: 0.45),
                      Colors.black.withValues(alpha: 0.25),
                      Colors.black.withValues(alpha: 0.65),
                      Colors.black.withValues(alpha: 0.94),
                    ],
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
                      // Stitch Header: Spacer | Centered Logo + pull down pill | User portrait
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.48),
                              borderRadius:
                                  BorderRadius.circular(KendaRadii.full),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  width: 6,
                                  height: 6,
                                  decoration: const BoxDecoration(
                                    color: KendaColors.secondary,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                const SizedBox(width: 5),
                                Text(
                                  qualityText,
                                  style: KendaTypography.labelSm(Colors.white)
                                      .copyWith(fontSize: 10),
                                ),
                              ],
                            ),
                          ),
                          const KendaLogo(size: 34, showShadow: false),
                          KendaAvatar(
                            name: user.displayName,
                            assetPath: KendaPortraits.currentUser,
                            size: 38,
                            borderColor: Colors.white70,
                            borderWidth: 2,
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      KendaPressScale(
                        onTap: _isGhosted ? _resumeFromGhost : _enterGhostMode,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 14, vertical: 6),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.45),
                            borderRadius:
                                BorderRadius.circular(KendaRadii.full),
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.14),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                _isGhosted
                                    ? 'pull up to resume'
                                    : 'pull down to ghost',
                                style: KendaTypography.labelMd(Colors.white),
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
                      ),
                      const SizedBox(height: 10),
                      if (!_isGhosted)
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
                                .withValues(alpha: 0.94),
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
                        Text(
                          isIncoming
                              ? '$peerName is calling'
                              : isConnecting
                                  ? 'connecting'
                                  : '... $peerName',
                          style: KendaTypography.displayLgMobile(
                            isConnecting
                                ? Colors.white.withValues(alpha: 0.7)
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
                          const SizedBox(height: 12),
                          KendaWaveform(
                            active: !call.micMuted,
                            barCount: 11,
                            height: 30,
                            color: call.isReplying
                                ? KendaColors.accentYellow
                                : KendaColors.secondary,
                          ),
                        ] else ...[
                          const SizedBox(height: 14),
                          const SizedBox(
                            width: 24,
                            height: 24,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.5,
                              color: Colors.white60,
                            ),
                          ),
                        ],
                        const SizedBox(height: 14),
                        // Quick emoji reaction strip
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            for (final emoji in const ['👋', '😂', '❤️', '🔥'])
                              GestureDetector(
                                onTap: () {
                                  callProvider.sendEmojiPing(friend, emoji);
                                  showKendaToast(context, 'sent $emoji');
                                },
                                child: Container(
                                  margin:
                                      const EdgeInsets.symmetric(horizontal: 5),
                                  padding: const EdgeInsets.all(8),
                                  decoration: BoxDecoration(
                                    color: Colors.black.withValues(alpha: 0.45),
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: Colors.white.withValues(alpha: 0.14),
                                    ),
                                  ),
                                  child: Text(
                                    emoji,
                                    style: const TextStyle(fontSize: 18),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ],
                      const SizedBox(height: 24),
                      if (_isGhosted)
                        const SizedBox.shrink()
                      else if (isIncoming)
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
                              iconColor: Colors.black,
                              tooltip: 'Accept call',
                              onPressed: callProvider.acceptIncomingCall,
                            ),
                          ],
                        )
                      else
                        // Stitch bottom 3 huge circular buttons: dark mic | bright red X | solid white speaker
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            KendaIconButton(
                              icon: call.micMuted
                                  ? Icons.mic_off_rounded
                                  : Icons.mic_rounded,
                              size: 68,
                              iconSize: 28,
                              backgroundColor: call.micMuted
                                  ? KendaColors.tertiary
                                  : const Color(0xFF1C1C1E),
                              iconColor: Colors.white,
                              tooltip: call.micMuted ? 'Unmute mic' : 'Mute mic',
                              onPressed: callProvider.toggleMicMute,
                            ),
                            const SizedBox(width: 28),
                            KendaIconButton(
                              icon: Icons.close_rounded,
                              size: 82,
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
                              size: 68,
                              iconSize: 28,
                              backgroundColor:
                                  call.speakerOn ? Colors.white : const Color(0xFF1C1C1E),
                              iconColor:
                                  call.speakerOn ? Colors.black : Colors.white,
                              tooltip: 'Toggle speaker',
                              onPressed: callProvider.toggleSpeaker,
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
          color: active ? Colors.white : Colors.transparent,
          borderRadius: BorderRadius.circular(KendaRadii.full),
        ),
        child: Text(
          label,
          style: KendaTypography.labelSm(
            active ? Colors.black : Colors.white70,
          ),
        ),
      ),
    );
  }
}
