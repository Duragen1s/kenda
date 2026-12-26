import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../config/routes.dart';
import '../state/auth_provider.dart';
import '../state/friends_provider.dart';
import '../theme/kenda_colors.dart';
import '../theme/kenda_theme.dart';
import '../theme/kenda_typography.dart';
import '../widgets/kenda_avatar.dart';
import '../widgets/kenda_button.dart';
import '../widgets/kenda_pin_pill.dart';
import '../widgets/kenda_press_scale.dart';
import '../widgets/kenda_qr_sheet.dart';
import '../widgets/kenda_sheet.dart';

/// Screen 04 — Friends & PIN Drawer (QR scanner, settings, profile + PIN copy,
/// add friends, friends list with online dots & friend options).
class FriendsPinDrawerScreen extends StatefulWidget {
  const FriendsPinDrawerScreen({super.key});

  @override
  State<FriendsPinDrawerScreen> createState() => _FriendsPinDrawerScreenState();
}

class _FriendsPinDrawerScreenState extends State<FriendsPinDrawerScreen> {
  Future<void> _openQrSheet(BuildContext context, String pin, String name) {
    final friendsState = context.read<FriendsProvider>();
    return showKendaQrSheet(
      context,
      myPin: pin,
      displayName: name,
      onScannedPin: (scannedPin) async {
        try {
          await friendsState.sendFriendRequest(scannedPin);
        } catch (_) {}
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthProvider>().currentOrDemoUser;
    final friendsState = context.watch<FriendsProvider>();
    final filtered = friendsState.friends;

    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.surface,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: KendaSpacing.pageMargin,
            vertical: KendaSpacing.md,
          ),
          child: Column(
            children: [
              // Header: QR scanner button left, close/back optional, settings gear right
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      KendaIconButton(
                        key: const Key('drawer_qr_btn'),
                        icon: Icons.qr_code_scanner_rounded,
                        tooltip: 'QR code & scanner',
                        onPressed: () =>
                            _openQrSheet(context, user.pin, user.displayName),
                      ),
                      const SizedBox(width: 10),
                      KendaIconButton(
                        icon: Icons.close_rounded,
                        tooltip: 'Close drawer',
                        onPressed: () => Navigator.maybePop(context),
                      ),
                    ],
                  ),
                  KendaIconButton(
                    icon: Icons.settings_rounded,
                    tooltip: 'Settings',
                    onPressed: () =>
                        Navigator.pushNamed(context, AppRoutes.settings),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              // Profile Card
              KendaSquircleCard(
                child: Row(
                  children: [
                    KendaAvatar(
                      name: user.displayName,
                      size: 56,
                      colorHex: user.avatarColorHex,
                      emoji: user.avatarEmoji,
                      isOnline: true,
                      showOnlineDot: true,
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            user.displayName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: KendaTypography.headlineMd(),
                          ),
                          const SizedBox(height: 6),
                          KendaPinBadge(
                            pin: user.pin,
                            backgroundColor: KendaColors.surfaceHigh,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              // Add Friends CTA
              KendaPillButton(
                label: 'add friends',
                leading: const Icon(Icons.person_add_rounded,
                    color: Colors.black, size: 20),
                onPressed: () =>
                    Navigator.pushNamed(context, AppRoutes.addFriendPin),
              ),
              const SizedBox(height: 18),
              Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'your friends (${filtered.length})',
                  style: KendaTypography.labelMd(KendaColors.onSurfaceVariant),
                ),
              ),
              const SizedBox(height: 10),
              Expanded(
                child: filtered.isEmpty
                    ? Center(
                        child: Text(
                          'no matching friends yet',
                          style: KendaTypography.bodyMd(
                              KendaColors.onSurfaceVariant),
                        ),
                      )
                    : ListView.separated(
                        itemCount: filtered.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 10),
                        itemBuilder: (context, i) {
                          final friend = filtered[i];
                          final muted = friend.isEffectivelyMuted;
                          return KendaPressScale(
                            onTap: () {
                              friendsState.selectFriendById(friend.id);
                              Navigator.pushNamedAndRemoveUntil(
                                context,
                                AppRoutes.home,
                                (_) => false,
                              );
                            },
                            onLongPress: () => Navigator.pushNamed(
                              context,
                              AppRoutes.friendOptions,
                              arguments: friend.id,
                            ),
                            child: KendaSquircleCard(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 14, vertical: 12),
                              child: Row(
                                children: [
                                  KendaAvatar(
                                    name: friend.displayName,
                                    size: 48,
                                    colorHex: friend.avatarColorHex,
                                    emoji: friend.avatarEmoji,
                                    isOnline: friend.isOnline,
                                    showOnlineDot: true,
                                    isMuted: muted,
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          friend.displayName,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: KendaTypography.titleLg(),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          muted
                                              ? 'muted · #${friend.pin}'
                                              : friend.isOnline
                                                  ? 'online · #${friend.pin}'
                                                  : 'offline · #${friend.pin}',
                                          style: KendaTypography.bodySm(
                                            muted
                                                ? KendaColors.tertiary
                                                : friend.isOnline
                                                    ? KendaColors.secondary
                                                    : KendaColors
                                                        .onSurfaceVariant,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  KendaIconButton(
                                    icon: Icons.more_horiz_rounded,
                                    backgroundColor: KendaColors.surfaceHigh,
                                    tooltip: 'Friend options',
                                    onPressed: () => Navigator.pushNamed(
                                      context,
                                      AppRoutes.friendOptions,
                                      arguments: friend.id,
                                    ),
                                  ),
                                ],
                              ),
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
