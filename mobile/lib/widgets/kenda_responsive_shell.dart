import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../config/routes.dart';
import '../state/call_provider.dart';
import '../state/friends_provider.dart';
import '../state/settings_provider.dart';
import '../theme/kenda_palette.dart';
import '../theme/kenda_theme.dart';
import '../theme/kenda_typography.dart';
import 'kenda_avatar.dart';
import 'kenda_logo.dart';
import 'kenda_press_scale.dart';
import 'kenda_toast.dart';

enum KendaNavTab { talk, people, activity, settings }

class _TogglePttIntent extends Intent {
  const _TogglePttIntent();
}

class _MuteActiveIntent extends Intent {
  const _MuteActiveIntent();
}

class _BackIntent extends Intent {
  const _BackIntent();
}

/// Adaptive responsive shell strictly preserving Google Stitch on mobile (`<600px`):
/// - Mobile (`<600px`): Pure Stitch content — NO bottom navigation bar.
/// - Tablet (`600–1023px`): Left `NavigationRail` + centered content (`maxWidth: 760`).
/// - Desktop/Web (`>=1024px`): `260px` Sidebar with logo, online count, favorites,
///   theme toggle, shortcut legend + centered content (`maxWidth: 1120`).
class KendaResponsiveShell extends StatelessWidget {
  const KendaResponsiveShell({
    super.key,
    required this.activeTab,
    required this.child,
    this.mobileFullBleed = false,
  });

  final KendaNavTab activeTab;
  final Widget child;
  final bool mobileFullBleed;

  void _navigateToTab(BuildContext context, KendaNavTab tab) {
    if (tab == activeTab) return;
    final route = switch (tab) {
      KendaNavTab.talk => AppRoutes.home,
      KendaNavTab.people => AppRoutes.friendsDrawer,
      KendaNavTab.activity => AppRoutes.activity,
      KendaNavTab.settings => AppRoutes.settings,
    };
    Navigator.pushReplacementNamed(context, route);
  }

  Widget _buildWithShortcuts(BuildContext context, Widget content) {
    return Shortcuts(
      shortcuts: const <ShortcutActivator, Intent>{
        SingleActivator(LogicalKeyboardKey.space): _TogglePttIntent(),
        SingleActivator(LogicalKeyboardKey.keyM): _MuteActiveIntent(),
        SingleActivator(LogicalKeyboardKey.escape): _BackIntent(),
      },
      child: Actions(
        actions: <Type, Action<Intent>>{
          _TogglePttIntent: CallbackAction<_TogglePttIntent>(
            onInvoke: (_) {
              final focused = FocusManager.instance.primaryFocus?.context?.widget;
              if (focused is EditableText) return null;
              final friends = context.read<FriendsProvider>();
              final calls = context.read<CallProvider>();
              final active = friends.activeFriend;
              if (active == null) return null;
              if (calls.isHoldingPtt) {
                calls.stopPtt(active);
              } else {
                calls.startPtt(
                  active,
                  isMuted: active.isEffectivelyMuted ||
                      friends.globalMute.isCurrentlyActive,
                );
              }
              return null;
            },
          ),
          _MuteActiveIntent: CallbackAction<_MuteActiveIntent>(
            onInvoke: (_) {
              final focused = FocusManager.instance.primaryFocus?.context?.widget;
              if (focused is EditableText) return null;
              final friends = context.read<FriendsProvider>();
              final active = friends.activeFriend;
              if (active == null) return null;
              if (active.isEffectivelyMuted) {
                friends.unmuteFriend(active.id);
                showKendaToast(context, '${active.label.toLowerCase()} unmuted');
              } else {
                friends.muteFriend(active.id, durationMinutes: 60);
                showKendaToast(
                  context,
                  'muted ${active.label.toLowerCase()} for 1h',
                );
              }
              return null;
            },
          ),
          _BackIntent: CallbackAction<_BackIntent>(
            onInvoke: (_) {
              Navigator.maybePop(context);
              return null;
            },
          ),
        },
        child: content,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.kenda;
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;

        // MOBILE (<600px): PURE Stitch layout with ZERO bottom nav bar!
        if (width < 600) {
          return _buildWithShortcuts(context, child);
        }

        final friends = context.watch<FriendsProvider>();
        final pending = friends.pendingRequestCount;

        // TABLET (600–1023px): NavigationRail + centered pane
        if (width < 1024) {
          return _buildWithShortcuts(
            context,
            Scaffold(
              backgroundColor: p.bgCanvas,
              body: Row(
                children: [
                  Container(
                    decoration: BoxDecoration(
                      color: p.bgSurface,
                      border: Border(right: BorderSide(color: p.borderSubtle)),
                    ),
                    child: NavigationRail(
                      backgroundColor: Colors.transparent,
                      selectedIndex: activeTab.index,
                      onDestinationSelected: (idx) =>
                          _navigateToTab(context, KendaNavTab.values[idx]),
                      labelType: NavigationRailLabelType.all,
                      indicatorColor: p.brandPrimary.withValues(alpha: 0.16),
                      selectedIconTheme: IconThemeData(color: p.brandPrimary),
                      unselectedIconTheme: IconThemeData(color: p.textSecondary),
                      selectedLabelTextStyle:
                          KendaTypography.labelSm(p.textPrimary),
                      unselectedLabelTextStyle:
                          KendaTypography.labelSm(p.textSecondary),
                      leading: Padding(
                        padding: const EdgeInsets.only(top: 12, bottom: 20),
                        child: KendaLogo(
                          size: 32,
                          fillColor: p.brandPrimary,
                          showShadow: false,
                        ),
                      ),
                      destinations: [
                        const NavigationRailDestination(
                          icon: Icon(Icons.mic_none_rounded),
                          selectedIcon: Icon(Icons.mic_rounded),
                          label: Text('talk'),
                        ),
                        NavigationRailDestination(
                          icon: _BadgedIcon(
                            icon: Icons.people_outline_rounded,
                            count: pending,
                          ),
                          selectedIcon: _BadgedIcon(
                            icon: Icons.people_rounded,
                            count: pending,
                          ),
                          label: const Text('people'),
                        ),
                        const NavigationRailDestination(
                          icon: Icon(Icons.history_rounded),
                          selectedIcon: Icon(Icons.history_rounded),
                          label: Text('activity'),
                        ),
                        const NavigationRailDestination(
                          icon: Icon(Icons.settings_outlined),
                          selectedIcon: Icon(Icons.settings_rounded),
                          label: Text('settings'),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 760),
                        child: child,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        }

        // DESKTOP/WEB (>=1024px): 260px Sidebar + centered pane (maxWidth: 1120)
        return _buildWithShortcuts(
          context,
          Scaffold(
            backgroundColor: p.bgCanvas,
            body: Row(
              children: [
                _DesktopSidebar(
                  activeTab: activeTab,
                  onSelectTab: (t) => _navigateToTab(context, t),
                ),
                Expanded(
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 1120),
                      child: child,
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _BadgedIcon extends StatelessWidget {
  const _BadgedIcon({required this.icon, required this.count});

  final IconData icon;
  final int count;

  @override
  Widget build(BuildContext context) {
    if (count <= 0) return Icon(icon);
    final p = context.kenda;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Icon(icon),
        Positioned(
          top: -4,
          right: -6,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
            decoration: BoxDecoration(
              color: p.brandPrimary,
              borderRadius: BorderRadius.circular(KendaRadii.full),
            ),
            child: Text(
              count > 9 ? '9+' : '$count',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 10,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _DesktopSidebar extends StatelessWidget {
  const _DesktopSidebar({
    required this.activeTab,
    required this.onSelectTab,
  });

  final KendaNavTab activeTab;
  final ValueChanged<KendaNavTab> onSelectTab;

  @override
  Widget build(BuildContext context) {
    final p = context.kenda;
    final friendsState = context.watch<FriendsProvider>();
    final settings = context.watch<SettingsProvider>();
    final friends = friendsState.friends;
    final pending = friendsState.pendingRequestCount;
    final online = friendsState.onlineCount;

    return Container(
      width: 260,
      decoration: BoxDecoration(
        color: p.bgSurface,
        border: Border(right: BorderSide(color: p.borderSubtle)),
      ),
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              KendaLogo(
                size: 32,
                fillColor: p.brandPrimary,
                showShadow: false,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'kenda',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: KendaTypography.headlineMd(p.textPrimary),
                ),
              ),
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                decoration: BoxDecoration(
                  color: p.statusOnline.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(KendaRadii.full),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 6,
                      height: 6,
                      decoration: BoxDecoration(
                        color: p.statusOnline,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 4),
                    Text(
                      '$online',
                      style: KendaTypography.labelSm(p.statusOnline),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          _SidebarNavTile(
            icon: Icons.mic_rounded,
            label: 'talk',
            selected: activeTab == KendaNavTab.talk,
            onTap: () => onSelectTab(KendaNavTab.talk),
          ),
          _SidebarNavTile(
            icon: Icons.people_rounded,
            label: 'people',
            selected: activeTab == KendaNavTab.people,
            badgeCount: pending,
            onTap: () => onSelectTab(KendaNavTab.people),
          ),
          _SidebarNavTile(
            icon: Icons.history_rounded,
            label: 'activity',
            selected: activeTab == KendaNavTab.activity,
            onTap: () => onSelectTab(KendaNavTab.activity),
          ),
          _SidebarNavTile(
            icon: Icons.settings_rounded,
            label: 'settings',
            selected: activeTab == KendaNavTab.settings,
            onTap: () => onSelectTab(KendaNavTab.settings),
          ),
          const SizedBox(height: 20),
          Text(
            'quick switch',
            style: KendaTypography.labelSm(p.textSecondary),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: ListView.separated(
              itemCount: friends.length.clamp(0, 8),
              separatorBuilder: (_, _) => const SizedBox(height: 4),
              itemBuilder: (_, idx) {
                final f = friends[idx];
                final isSelected = friendsState.activeFriend?.id == f.id;
                return KendaPressScale(
                  onTap: () {
                    friendsState.selectFriendById(f.id);
                    if (activeTab != KendaNavTab.talk) {
                      onSelectTab(KendaNavTab.talk);
                    }
                  },
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                    decoration: BoxDecoration(
                      color: isSelected
                          ? p.bgSurfaceElevated
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(KendaRadii.base),
                    ),
                    child: Row(
                      children: [
                        KendaAvatar(
                          name: f.displayName,
                          emoji: f.avatarEmoji,
                          colorHex: f.avatarColorHex,
                          size: 32,
                          isOnline: f.isOnline,
                          showOnlineDot: true,
                          isMuted: f.isEffectivelyMuted,
                          isFavorite: f.isFavorite,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                f.label,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: KendaTypography.labelMd(p.textPrimary),
                              ),
                              Text(
                                f.isOnline ? 'online' : 'offline',
                                style: KendaTypography.bodySm(
                                  f.isOnline ? p.statusOnline : p.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 12),
          // Theme mode toggle
          Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: p.bgSurfaceElevated,
              borderRadius: BorderRadius.circular(KendaRadii.full),
            ),
            child: Row(
              children: [
                for (final mode in const ['dark', 'light', 'system'])
                  Expanded(
                    child: GestureDetector(
                      onTap: () => settings.setThemeModePref(mode),
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        decoration: BoxDecoration(
                          color: settings.themeModePref == mode
                              ? p.inverseBg
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(KendaRadii.full),
                        ),
                        child: Text(
                          mode,
                          textAlign: TextAlign.center,
                          style: KendaTypography.labelSm(
                            settings.themeModePref == mode
                                ? p.inverseFg
                                : p.textSecondary,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          // Shortcut legend
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: p.bgCanvas,
              borderRadius: BorderRadius.circular(KendaRadii.base),
              border: Border.all(color: p.borderSubtle),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _ShortcutRow(keyLabel: 'Space', desc: 'talk / stop'),
                const SizedBox(height: 4),
                _ShortcutRow(keyLabel: 'M', desc: 'mute friend'),
                const SizedBox(height: 4),
                _ShortcutRow(keyLabel: 'Esc', desc: 'back / close'),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SidebarNavTile extends StatelessWidget {
  const _SidebarNavTile({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
    this.badgeCount = 0,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final int badgeCount;

  @override
  Widget build(BuildContext context) {
    final p = context.kenda;
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: KendaPressScale(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: selected
                ? p.brandPrimary.withValues(alpha: 0.14)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(KendaRadii.base),
          ),
          child: Row(
            children: [
              Icon(
                icon,
                size: 20,
                color: selected ? p.brandPrimary : p.textSecondary,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  label,
                  style: KendaTypography.labelLg(
                    selected ? p.textPrimary : p.textSecondary,
                  ),
                ),
              ),
              if (badgeCount > 0)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                  decoration: BoxDecoration(
                    color: p.brandPrimary,
                    borderRadius: BorderRadius.circular(KendaRadii.full),
                  ),
                  child: Text(
                    badgeCount > 9 ? '9+' : '$badgeCount',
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
    );
  }
}

class _ShortcutRow extends StatelessWidget {
  const _ShortcutRow({required this.keyLabel, required this.desc});

  final String keyLabel;
  final String desc;

  @override
  Widget build(BuildContext context) {
    final p = context.kenda;
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
          decoration: BoxDecoration(
            color: p.bgSurfaceElevated,
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: p.borderSubtle),
          ),
          child: Text(keyLabel, style: KendaTypography.labelSm(p.textPrimary)),
        ),
        const SizedBox(width: 8),
        Flexible(
          child: Text(
            desc,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: KendaTypography.bodySm(p.textSecondary),
          ),
        ),
      ],
    );
  }
}
