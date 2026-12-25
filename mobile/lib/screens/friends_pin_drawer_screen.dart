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
import '../widgets/kenda_sheet.dart';

/// Screen 04 — Friends & PIN Drawer (search, settings, profile + PIN copy, add friends,
/// incoming requests badge, friends list with online dots & friend options).
class FriendsPinDrawerScreen extends StatefulWidget {
  const FriendsPinDrawerScreen({super.key});

  @override
  State<FriendsPinDrawerScreen> createState() => _FriendsPinDrawerScreenState();
}

class _FriendsPinDrawerScreenState extends State<FriendsPinDrawerScreen> {
  final _searchController = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthProvider>().currentOrDemoUser;
    final friendsState = context.watch<FriendsProvider>();
    final filtered = friendsState.friends
        .where((f) =>
            _query.isEmpty ||
            f.displayName.toLowerCase().contains(_query.toLowerCase()) ||
            f.pin.toLowerCase().contains(_query.toLowerCase()))
        .toList();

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
              // Header: back/close + search input + settings gear
              Row(
                children: [
                  KendaIconButton(
                    icon: Icons.close_rounded,
                    tooltip: 'Close drawer',
                    onPressed: () => Navigator.maybePop(context),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextField(
                      controller: _searchController,
                      onChanged: (v) => setState(() => _query = v.trim()),
                      style: KendaTypography.bodyMd(),
                      decoration: InputDecoration(
                        hintText: 'search',
                        prefixIcon: const Icon(Icons.search_rounded,
                            color: KendaColors.onSurfaceVariant, size: 20),
                        contentPadding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 10),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(KendaRadii.full),
                          borderSide: BorderSide.none,
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(KendaRadii.full),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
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
              const SizedBox(height: 12),
              // Incoming Requests row with `#FF0000` badge
              KendaPressScale(
                onTap: () =>
                    Navigator.pushNamed(context, AppRoutes.incomingRequest),
                child: KendaSquircleCard(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                  child: Row(
                    children: [
                      Container(
                        width: 30,
                        height: 30,
                        decoration: BoxDecoration(
                          color: friendsState.pendingRequestCount > 0
                              ? KendaColors.primaryBright
                              : KendaColors.surfaceHigh,
                          shape: BoxShape.circle,
                        ),
                        child: Center(
                          child: Text(
                            '${friendsState.pendingRequestCount}',
                            style: KendaTypography.labelLg(Colors.white),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'friend requests',
                          style: KendaTypography.titleMd(),
                        ),
                      ),
                      const Icon(Icons.chevron_right_rounded,
                          color: KendaColors.onSurfaceVariant),
                    ],
                  ),
                ),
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
