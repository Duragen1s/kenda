import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../config/routes.dart';
import '../models/demo_seed.dart';
import '../state/call_provider.dart';
import '../state/friends_provider.dart';
import '../theme/kenda_colors.dart';
import '../theme/kenda_theme.dart';
import '../theme/kenda_typography.dart';
import '../widgets/kenda_avatar.dart';
import '../widgets/kenda_button.dart';
import '../widgets/kenda_waveform.dart';

/// Screen 05 — Locked-Screen Live Activity (interactive in-app preview with atmospheric dark backdrop).
class LockedScreenActivityScreen extends StatelessWidget {
  const LockedScreenActivityScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final friend = context.watch<FriendsProvider>().activeFriend ??
        DemoSeed.initialFriends.first;
    final callState = context.watch<CallProvider>();
    final muted = callState.previewMuted;
    final speaking = callState.previewSpeaking && !muted;

    return Scaffold(
      backgroundColor: Colors.black,
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Color(0xFF141418),
              Color(0xFF000000),
              Color(0xFF100814),
            ],
          ),
        ),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: KendaSpacing.pageMargin,
              vertical: KendaSpacing.md,
            ),
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        color: KendaColors.accentYellow.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(KendaRadii.full),
                        border: Border.all(
                          color:
                              KendaColors.accentYellow.withValues(alpha: 0.4),
                        ),
                      ),
                      child: Text(
                        'in-app live activity preview',
                        style: KendaTypography.labelSm(
                          KendaColors.accentYellow,
                        ),
                      ),
                    ),
                    KendaIconButton(
                      icon: Icons.close_rounded,
                      backgroundColor: const Color(0xFF1C1C1E),
                      iconColor: Colors.white,
                      tooltip: 'Close preview',
                      onPressed: () => Navigator.maybePop(context),
                    ),
                  ],
                ),
                const SizedBox(height: 28),
                const Icon(Icons.lock_rounded, color: Colors.white70, size: 22),
                const SizedBox(height: 8),
                Text(
                  'Friday, December 25',
                  style: KendaTypography.titleMd(Colors.white70),
                ),
                Text(
                  '10:24',
                  style: KendaTypography.displayLg(Colors.white).copyWith(
                    fontSize: 64,
                    height: 1.05,
                    letterSpacing: -1.5,
                  ),
                ),
                const Spacer(),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: const Color(0xFF1C1C1E),
                    borderRadius: BorderRadius.circular(KendaRadii.xl),
                    border: Border.all(color: const Color(0xFF2C2C2E)),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.6),
                        blurRadius: 24,
                        offset: const Offset(0, 10),
                      ),
                    ],
                  ),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          KendaAvatar(
                            name: friend.displayName,
                            assetPath: KendaPortraits.forFriend(
                              friend.displayName,
                              id: friend.id,
                            ),
                            size: 52,
                            isOnline: true,
                            showOnlineDot: true,
                            isMuted: muted,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  friend.displayName,
                                  style: KendaTypography.headlineMd(
                                    Colors.white,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  muted ? 'mic muted' : 'speaking live...',
                                  style: KendaTypography.bodySm(
                                    muted
                                        ? KendaColors.tertiary
                                        : KendaColors.secondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          KendaWaveform(
                            active: speaking,
                            barCount: 6,
                            height: 26,
                            color: muted
                                ? KendaColors.outline
                                : KendaColors.secondary,
                          ),
                        ],
                      ),
                      const SizedBox(height: 18),
                      Row(
                        children: [
                          Expanded(
                            child: KendaPillButton(
                              label: muted ? 'unmute' : 'mute',
                              variant: muted
                                  ? KendaButtonVariant.purple
                                  : KendaButtonVariant.dark,
                              height: 48,
                              leading: Icon(
                                muted
                                    ? Icons.volume_off_rounded
                                    : Icons.mic_off_rounded,
                                color: Colors.white,
                                size: 18,
                              ),
                              onPressed: callState.togglePreviewMute,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: KendaPillButton(
                              label: 'reply live',
                              variant: KendaButtonVariant.primaryWhite,
                              height: 48,
                              leading: const Icon(
                                Icons.mic_rounded,
                                color: Colors.black,
                                size: 18,
                              ),
                              onPressed: () async {
                                await callState.startLiveCall(
                                  friend,
                                  startInConnecting: false,
                                );
                                if (context.mounted) {
                                  Navigator.pushNamed(
                                    context,
                                    AppRoutes.liveCall,
                                  );
                                }
                              },
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  'native iOS ActivityKit / Android foreground service required outside preview',
                  textAlign: TextAlign.center,
                  style: KendaTypography.bodySm(const Color(0xFF98989F)),
                ),
                const Spacer(),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    KendaIconButton(
                      icon: Icons.flashlight_on_rounded,
                      backgroundColor: Colors.white.withValues(alpha: 0.14),
                      iconColor: Colors.white,
                      size: 50,
                      onPressed: () {},
                    ),
                    KendaIconButton(
                      icon: Icons.photo_camera_rounded,
                      backgroundColor: Colors.white.withValues(alpha: 0.14),
                      iconColor: Colors.white,
                      size: 50,
                      onPressed: () {},
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
