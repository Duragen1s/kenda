import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../config/routes.dart';
import '../state/friends_provider.dart';
import '../theme/kenda_colors.dart';
import '../theme/kenda_theme.dart';
import '../theme/kenda_typography.dart';
import '../widgets/kenda_avatar.dart';
import '../widgets/kenda_button.dart';
import '../widgets/kenda_sheet.dart';
import '../widgets/kenda_toast.dart';

/// Screen 10 — Incoming Friend Request list/card with accept / decline actions.
class IncomingFriendRequestScreen extends StatelessWidget {
  const IncomingFriendRequestScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final friendsState = context.watch<FriendsProvider>();
    final requests = friendsState.incomingRequests;

    return Scaffold(
      backgroundColor: KendaColors.background,
      body: SafeArea(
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
                  KendaIconButton(
                    icon: Icons.close_rounded,
                    tooltip: 'Close',
                    onPressed: () => Navigator.maybePop(context),
                  ),
                  Text(
                    'friend requests',
                    style: KendaTypography.titleLg(),
                  ),
                  const SizedBox(width: 44),
                ],
              ),
              const SizedBox(height: 24),
              Expanded(
                child: requests.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.inbox_rounded,
                                size: 52, color: KendaColors.outline),
                            const SizedBox(height: 12),
                            Text(
                              'all caught up!',
                              style: KendaTypography.headlineMd(),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'no pending friend requests right now',
                              style: KendaTypography.bodyMd(
                                KendaColors.onSurfaceVariant,
                              ),
                            ),
                            const SizedBox(height: 24),
                            KendaPillButton(
                              label: 'add friends by #pin',
                              fullWidth: false,
                              onPressed: () => Navigator.pushNamed(
                                context,
                                AppRoutes.addFriendPin,
                              ),
                            ),
                          ],
                        ),
                      )
                    : ListView.separated(
                        itemCount: requests.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 16),
                        itemBuilder: (context, i) {
                          final req = requests[i];
                          return KendaSquircleCard(
                            padding: const EdgeInsets.all(24),
                            child: Column(
                              children: [
                                KendaAvatar(
                                  name: req.displayName,
                                  size: 92,
                                  emoji: req.avatarEmoji,
                                  borderColor: KendaColors.inverseSurface,
                                  borderWidth: 3,
                                ),
                                const SizedBox(height: 14),
                                Text(
                                  req.displayName,
                                  style: KendaTypography.headlineLgMobile(),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  'PIN: ${req.pin}',
                                  style: KendaTypography.monoMd(
                                    KendaColors.onSurfaceVariant,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  'wants to be your friend',
                                  style: KendaTypography.bodyMd(
                                    KendaColors.onSurfaceVariant,
                                  ),
                                ),
                                const SizedBox(height: 22),
                                KendaPillButton(
                                  label: 'accept',
                                  variant: KendaButtonVariant.primaryWhite,
                                  onPressed: () async {
                                    await friendsState.acceptRequest(req.id);
                                    if (!context.mounted) return;
                                    showKendaToast(
                                      context,
                                      '${req.displayName} added!',
                                      backgroundColor: KendaColors.secondary,
                                      textColor: Colors.black,
                                    );
                                    if (friendsState.incomingRequests.isEmpty) {
                                      Navigator.pushNamedAndRemoveUntil(
                                        context,
                                        AppRoutes.home,
                                        (_) => false,
                                      );
                                    }
                                  },
                                ),
                                const SizedBox(height: 10),
                                KendaPillButton(
                                  label: 'decline',
                                  variant: KendaButtonVariant.dark,
                                  onPressed: () async {
                                    await friendsState.declineRequest(req.id);
                                    if (context.mounted) {
                                      showKendaToast(
                                        context,
                                        'request declined',
                                      );
                                    }
                                  },
                                ),
                              ],
                            ),
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
