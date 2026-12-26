import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../config/routes.dart';
import '../models/activity_event.dart';
import '../state/activity_provider.dart';
import '../state/call_provider.dart';
import '../state/friends_provider.dart';
import '../state/settings_provider.dart';
import '../theme/kenda_colors.dart';
import '../theme/kenda_palette.dart';
import '../theme/kenda_theme.dart';
import '../theme/kenda_typography.dart';
import '../widgets/kenda_avatar.dart';
import '../widgets/kenda_button.dart';
import '../widgets/kenda_empty_state.dart';
import '../widgets/kenda_responsive_shell.dart';
import '../widgets/kenda_sheet.dart';
import '../widgets/kenda_skeleton.dart';
import '../widgets/kenda_toast.dart';
import '../widgets/kenda_top_bar.dart';

/// Phase 6 — Metadata-only Activity timeline (zero audio recorded).
class ActivityScreen extends StatefulWidget {
  const ActivityScreen({super.key});

  @override
  State<ActivityScreen> createState() => _ActivityScreenState();
}

class _ActivityScreenState extends State<ActivityScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<ActivityProvider>().refresh(
            preferDemo: context.read<SettingsProvider>().demoMode,
          );
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = context.kenda;
    final activity = context.watch<ActivityProvider>();
    final friends = context.watch<FriendsProvider>();
    final calls = context.read<CallProvider>();
    final settings = context.watch<SettingsProvider>();
    final events = activity.filteredEvents;

    final body = Scaffold(
      backgroundColor: p.bgCanvas,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: KendaSpacing.pageMargin,
            vertical: KendaSpacing.md,
          ),
          child: Column(
            children: [
              const KendaTopBar(title: 'activity'),
              const SizedBox(height: 6),
              Text(
                'metadata only — zero audio is ever recorded',
                style: KendaTypography.bodySm(p.textSecondary),
              ),
              const SizedBox(height: 14),
              // Filter chips: all | missed | calls
              Row(
                children: [
                  for (final f in const ['all', 'missed', 'calls'])
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        key: Key('activity_filter_$f'),
                        label: Text(f),
                        selected: activity.filter == f,
                        onSelected: (_) => activity.setFilter(f),
                        showCheckmark: false,
                        labelStyle: KendaTypography.labelSm(
                          activity.filter == f ? p.inverseFg : p.textSecondary,
                        ),
                        backgroundColor: p.bgSurface,
                        selectedColor: p.inverseBg,
                        side: BorderSide(color: p.borderSubtle),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              Expanded(
                child: RefreshIndicator(
                  onRefresh: () =>
                      activity.refresh(preferDemo: settings.demoMode),
                  child: activity.loading
                      ? const SingleChildScrollView(
                          physics: AlwaysScrollableScrollPhysics(),
                          child: KendaSkeletonList(count: 5),
                        )
                      : events.isEmpty
                          ? ListView(
                              children: [
                                KendaEmptyState(
                                  icon: Icons.history_rounded,
                                  title: 'no activity yet',
                                  subtitle:
                                      'your calls, voice pings, and emoji pings will appear here',
                                  ctaLabel: 'start talking',
                                  onCta: () => Navigator.pushReplacementNamed(
                                    context,
                                    AppRoutes.home,
                                  ),
                                ),
                              ],
                            )
                          : ListView.separated(
                              itemCount: events.length,
                              separatorBuilder: (_, _) =>
                                  const SizedBox(height: 10),
                              itemBuilder: (context, idx) {
                                final e = events[idx];
                                final (badgeIcon, badgeColor) =
                                    switch (e.type) {
                                  ActivityEventType.callMissed => (
                                      Icons.call_missed_rounded,
                                      p.danger,
                                    ),
                                  ActivityEventType.callCompleted => (
                                      Icons.call_rounded,
                                      p.statusOnline,
                                    ),
                                  ActivityEventType.pttPing => (
                                      Icons.mic_rounded,
                                      p.accentInfo,
                                    ),
                                  ActivityEventType.emojiPing => (
                                      Icons.mood_rounded,
                                      KendaColors.accentYellow,
                                    ),
                                  ActivityEventType.friendAccepted => (
                                      Icons.person_add_rounded,
                                      p.actionMute,
                                    ),
                                };
                                final matchedFriend =
                                    friends.findById(e.peerId);
                                return KendaSquircleCard(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 14, vertical: 12),
                                  child: Row(
                                    children: [
                                      Stack(
                                        clipBehavior: Clip.none,
                                        children: [
                                          KendaAvatar(
                                            name: e.peerName,
                                            assetPath: KendaPortraits.forFriend(
                                              e.peerName,
                                              id: e.peerId,
                                            ),
                                            size: 46,
                                          ),
                                          Positioned(
                                            right: -3,
                                            bottom: -3,
                                            child: Container(
                                              width: 20,
                                              height: 20,
                                              decoration: BoxDecoration(
                                                color: badgeColor,
                                                shape: BoxShape.circle,
                                                border: Border.all(
                                                  color: p.bgSurface,
                                                  width: 2,
                                                ),
                                              ),
                                              child: Icon(
                                                badgeIcon,
                                                size: 11,
                                                color: Colors.white,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              e.peerName,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: KendaTypography.titleMd(
                                                p.textPrimary,
                                              ),
                                            ),
                                            const SizedBox(height: 2),
                                            Text(
                                              '${e.summaryLabel} · ${e.relativeTime}',
                                              style: KendaTypography.bodySm(
                                                e.type ==
                                                        ActivityEventType
                                                            .callMissed
                                                    ? p.danger
                                                    : p.textSecondary,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      if (matchedFriend != null) ...[
                                        KendaIconButton(
                                          icon: Icons.waving_hand_rounded,
                                          size: 36,
                                          iconSize: 17,
                                          backgroundColor: p.bgSurfaceElevated,
                                          iconColor: p.textPrimary,
                                          tooltip: 'Ping ${e.peerName}',
                                          onPressed: () {
                                            calls.sendEmojiPing(
                                              matchedFriend,
                                              '👋',
                                            );
                                            activity.addLocalEvent(
                                              ActivityEvent(
                                                id: 'act-${DateTime.now().millisecondsSinceEpoch}',
                                                type:
                                                    ActivityEventType.emojiPing,
                                                peerId: matchedFriend.id,
                                                peerName: matchedFriend.label,
                                                peerPin: matchedFriend.pin,
                                                emoji: '👋',
                                                createdAt: DateTime.now(),
                                              ),
                                            );
                                            showKendaToast(
                                              context,
                                              'pinged ${matchedFriend.label.toLowerCase()} 👋',
                                            );
                                          },
                                        ),
                                        const SizedBox(width: 6),
                                        KendaIconButton(
                                          icon: Icons.call_rounded,
                                          size: 36,
                                          iconSize: 17,
                                          backgroundColor:
                                              p.statusOnline.withValues(
                                            alpha: 0.16,
                                          ),
                                          iconColor: p.statusOnline,
                                          tooltip: 'Call ${e.peerName}',
                                          onPressed: () async {
                                            friends.selectFriendById(
                                              matchedFriend.id,
                                            );
                                            await calls
                                                .startLiveCall(matchedFriend);
                                            if (context.mounted) {
                                              Navigator.pushNamed(
                                                context,
                                                AppRoutes.liveCall,
                                              );
                                            }
                                          },
                                        ),
                                      ],
                                    ],
                                  ),
                                );
                              },
                            ),
                ),
              ),
            ],
          ),
        ),
      ),
    );

    return KendaResponsiveShell(
      activeTab: KendaNavTab.activity,
      child: body,
    );
  }
}
