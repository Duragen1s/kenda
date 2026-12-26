import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../config/routes.dart';
import '../state/auth_provider.dart';
import '../state/friends_provider.dart';
import '../state/settings_provider.dart';
import '../theme/kenda_palette.dart';
import '../theme/kenda_theme.dart';
import '../theme/kenda_typography.dart';
import '../widgets/kenda_avatar.dart';
import '../widgets/kenda_button.dart';
import '../widgets/kenda_empty_state.dart';
import '../widgets/kenda_pin_pill.dart';
import '../widgets/kenda_press_scale.dart';
import '../widgets/kenda_qr_sheet.dart';
import '../widgets/kenda_responsive_shell.dart';
import '../widgets/kenda_sheet.dart';
import '../widgets/kenda_skeleton.dart';

/// Screen 04 — Friends & PIN Drawer faithful to Google Stitch:
/// Top bar (`qr_code_scanner` left, centered Home icon, `settings` gear right),
/// user profile + `PIN: K9X-4M2`, `+ add friends` card, plus seamlessly integrated
/// smart search/filter chips, friend requests banner (w/ live red badge), and activity shortcut.
class FriendsPinDrawerScreen extends StatefulWidget {
  const FriendsPinDrawerScreen({super.key});

  @override
  State<FriendsPinDrawerScreen> createState() => _FriendsPinDrawerScreenState();
}

class _FriendsPinDrawerScreenState extends State<FriendsPinDrawerScreen> {
  final _searchCtrl = TextEditingController();
  String _filter = 'all'; // 'all' | 'online' | 'muted' | 'favorites'
  bool _showSearch = false;

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _openQrSheet(BuildContext context, String pin, String name) {
    final friendsState = context.read<FriendsProvider>();
    return showKendaQrSheet(
      context,
      myPin: pin,
      displayName: name,
      onScannedPin: (scannedPin) async {
        await friendsState.sendFriendRequest(scannedPin);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.kenda;
    final user = context.watch<AuthProvider>().currentOrDemoUser;
    final friendsState = context.watch<FriendsProvider>();
    final settings = context.watch<SettingsProvider>();
    final query = _searchCtrl.text.trim().toLowerCase();

    final filtered = friendsState.friends.where((f) {
      if (_filter == 'online' && !f.isOnline) return false;
      if (_filter == 'muted' && !f.isEffectivelyMuted) return false;
      if (_filter == 'favorites' && !f.isFavorite) return false;
      if (query.isEmpty) return true;
      return f.displayName.toLowerCase().contains(query) ||
          (f.nickname?.toLowerCase().contains(query) ?? false) ||
          (f.username?.toLowerCase().contains(query) ?? false) ||
          f.pin.toLowerCase().contains(query);
    }).toList();

    final pendingCount = friendsState.pendingRequestCount;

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
              // Stitch Header: QR scanner left | Home center | Settings gear right
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  KendaIconButton(
                    key: const Key('drawer_qr_btn'),
                    icon: Icons.qr_code_scanner_rounded,
                    tooltip: 'My QR code & add by PIN',
                    onPressed: () =>
                        _openQrSheet(context, user.pin, user.displayName),
                  ),
                  KendaIconButton(
                    icon: Icons.home_rounded,
                    backgroundColor: p.bgSurface,
                    borderColor: p.borderSubtle,
                    tooltip: 'Back to walkie-talkie home',
                    onPressed: () => Navigator.pushNamedAndRemoveUntil(
                      context,
                      AppRoutes.home,
                      (_) => false,
                    ),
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
              // Stitch User Header: Name + PIN Pill Left, Circular Portrait Right
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          user.displayName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: KendaTypography.headlineLgMobile(p.textPrimary),
                        ),
                        if (user.username != null && user.username!.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(top: 2),
                            child: Text(
                              '@${user.username}',
                              style: KendaTypography.bodySm(p.textSecondary),
                            ),
                          ),
                        const SizedBox(height: 8),
                        KendaPinBadge(pin: user.pin),
                      ],
                    ),
                  ),
                  GestureDetector(
                    onTap: () =>
                        Navigator.pushNamed(context, AppRoutes.editProfile),
                    child: KendaAvatar(
                      name: user.displayName,
                      assetPath: KendaPortraits.currentUser,
                      size: 64,
                      isOnline: true,
                      showOnlineDot: true,
                      borderColor: p.borderSubtle,
                      borderWidth: 2,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              // Big Card Button: + add friends (Stitch Screen 04)
              KendaPressScale(
                onTap: () =>
                    Navigator.pushNamed(context, AppRoutes.addFriendPin),
                child: KendaSquircleCard(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 16, vertical: 14),
                  child: Row(
                    children: [
                      Icon(Icons.add_rounded, color: p.textPrimary, size: 24),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'add friends',
                          style: KendaTypography.titleLg(p.textPrimary),
                        ),
                      ),
                      SizedBox(
                        width: 50,
                        height: 28,
                        child: Stack(
                          children: [
                            Positioned(
                              right: 20,
                              child: KendaAvatar(
                                name: 'Maya',
                                size: 26,
                                borderColor: p.bgSurface,
                                borderWidth: 1.5,
                              ),
                            ),
                            Positioned(
                              right: 0,
                              child: KendaAvatar(
                                name: 'Dev',
                                size: 26,
                                borderColor: p.bgSurface,
                                borderWidth: 1.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 10),
              // Requests Banner & Activity Quick Row
              Row(
                children: [
                  Expanded(
                    child: KendaPressScale(
                      key: const Key('drawer_requests_banner'),
                      onTap: () => Navigator.pushNamed(
                        context,
                        AppRoutes.incomingRequest,
                      ),
                      child: KendaSquircleCard(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 12),
                        child: Row(
                          children: [
                            Icon(Icons.mark_email_unread_rounded,
                                size: 18, color: p.textPrimary),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'requests',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: KendaTypography.labelLg(p.textPrimary),
                              ),
                            ),
                            if (pendingCount > 0)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 7, vertical: 2),
                                decoration: BoxDecoration(
                                  color: p.brandPrimary,
                                  borderRadius:
                                      BorderRadius.circular(KendaRadii.full),
                                ),
                                child: Text(
                                  '$pendingCount',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: KendaPressScale(
                      onTap: () =>
                          Navigator.pushNamed(context, AppRoutes.activity),
                      child: KendaSquircleCard(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 12),
                        child: Row(
                          children: [
                            Icon(Icons.history_rounded,
                                size: 18, color: p.textPrimary),
                            const SizedBox(width: 8),
                            Flexible(
                              child: Text(
                                'activity',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: KendaTypography.labelLg(p.textPrimary),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              // Friends Header + Smart Search Toggle
              Row(
                children: [
                  Text(
                    'friends (${filtered.length})',
                    style: KendaTypography.labelMd(p.textSecondary),
                  ),
                  const Spacer(),
                  GestureDetector(
                    onTap: () => setState(() => _showSearch = !_showSearch),
                    child: Icon(
                      _showSearch ? Icons.close_rounded : Icons.search_rounded,
                      size: 20,
                      color: p.textSecondary,
                    ),
                  ),
                ],
              ),
              if (_showSearch || query.isNotEmpty) ...[
                const SizedBox(height: 8),
                TextField(
                  key: const Key('friends_search_input'),
                  controller: _searchCtrl,
                  onChanged: (_) => setState(() {}),
                  style: KendaTypography.bodyMd(p.textPrimary),
                  decoration: InputDecoration(
                    isDense: true,
                    prefixIcon: Icon(Icons.search_rounded,
                        size: 18, color: p.textSecondary),
                    hintText: 'search name, @username, or #pin',
                  ),
                ),
              ],
              const SizedBox(height: 8),
              // Filter Chips
              SizedBox(
                height: 34,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  children: [
                    for (final chip in const [
                      ('all', 'all'),
                      ('online', 'online'),
                      ('favorites', 'favorites'),
                      ('muted', 'muted'),
                    ])
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          label: Text(chip.$2),
                          selected: _filter == chip.$1,
                          onSelected: (_) =>
                              setState(() => _filter = chip.$1),
                          labelStyle: KendaTypography.labelSm(
                            _filter == chip.$1 ? p.inverseFg : p.textSecondary,
                          ),
                          backgroundColor: p.bgSurface,
                          selectedColor: p.inverseBg,
                          side: BorderSide(color: p.borderSubtle),
                          showCheckmark: false,
                          padding: const EdgeInsets.symmetric(horizontal: 6),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              // Friends List with pull-to-refresh & skeleton/empty states
              Expanded(
                child: RefreshIndicator(
                  onRefresh: () => friendsState.refresh(
                    preferDemo: settings.demoMode,
                  ),
                  child: friendsState.loading
                      ? const SingleChildScrollView(
                          physics: AlwaysScrollableScrollPhysics(),
                          child: KendaSkeletonList(count: 4),
                        )
                      : filtered.isEmpty
                          ? ListView(
                              children: [
                                KendaEmptyState(
                                  icon: Icons.people_outline_rounded,
                                  title: 'no friends match',
                                  subtitle: query.isNotEmpty
                                      ? 'try another name, @username, or #pin'
                                      : 'invite friends with your #pin or qr code',
                                  ctaLabel: 'add friends',
                                  onCta: () => Navigator.pushNamed(
                                    context,
                                    AppRoutes.addFriendPin,
                                  ),
                                ),
                              ],
                            )
                          : ListView.separated(
                              itemCount: filtered.length,
                              separatorBuilder: (_, _) =>
                                  const SizedBox(height: 10),
                              itemBuilder: (context, i) {
                                final friend = filtered[i];
                                final muted = friend.isEffectivelyMuted;
                                final subtitleParts = <String>[
                                  muted
                                      ? friend.muteRemainingLabel
                                      : (friend.isOnline
                                          ? 'online'
                                          : 'offline'),
                                  if (friend.username != null &&
                                      friend.username!.isNotEmpty)
                                    '@${friend.username}'
                                  else
                                    '#${friend.pin}',
                                ];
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
                                          assetPath: KendaPortraits.forFriend(
                                            friend.displayName,
                                            id: friend.id,
                                          ),
                                          size: 48,
                                          isOnline: friend.isOnline,
                                          showOnlineDot: true,
                                          isMuted: muted,
                                          isFavorite: friend.isFavorite,
                                        ),
                                        const SizedBox(width: 12),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                friend.label,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: KendaTypography.titleLg(
                                                  p.textPrimary,
                                                ),
                                              ),
                                              const SizedBox(height: 2),
                                              Text(
                                                subtitleParts.join(' · '),
                                                style: KendaTypography.bodySm(
                                                  muted
                                                      ? p.actionMute
                                                      : friend.isOnline
                                                          ? p.statusOnline
                                                          : p.textSecondary,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        KendaIconButton(
                                          icon: Icons.more_horiz_rounded,
                                          backgroundColor: p.bgSurfaceElevated,
                                          iconColor: p.textPrimary,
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
              ),
            ],
          ),
        ),
      ),
    );

    return KendaResponsiveShell(
      activeTab: KendaNavTab.people,
      child: body,
    );
  }
}
