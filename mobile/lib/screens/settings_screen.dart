import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../config/env.dart';
import '../config/routes.dart';
import '../state/auth_provider.dart';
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
import '../widgets/kenda_sheet.dart';
import '../widgets/kenda_toast.dart';
import '../widgets/kenda_toggle_row.dart';

/// Screen 06 — Settings & Permissions matching Google Stitch pixel-for-pixel above the fold:
/// Centered circular user portrait + bold name, sleek pill theme toggle directly under name,
/// ONE unified rounded card (28px radius, hairline dividers) with 5 colorful circular-icon rows
/// (edit profile, power moves ↗, legal stuff, send feedback, danger zone),
/// plus compact secondary cards below for safety & privacy, accent color, permissions, and server.
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late TextEditingController _urlController;

  @override
  void initState() {
    super.initState();
    _urlController = TextEditingController(
      text: context.read<SettingsProvider>().apiBaseUrl,
    );
  }

  @override
  void dispose() {
    _urlController.dispose();
    super.dispose();
  }

  void _showServerUrlDialog() {
    final p = context.kenda;
    final settings = context.read<SettingsProvider>();
    _urlController.text = settings.apiBaseUrl;
    String? errorText;
    showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => Dialog(
          backgroundColor: p.bgSurface,
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('server url',
                    style: KendaTypography.headlineMd(p.textPrimary)),
                const SizedBox(height: 6),
                Text(
                  'point to your local kenda server (default 10.0.2.2:4000 on android emulator)',
                  style: KendaTypography.bodySm(p.textSecondary),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: _urlController,
                  keyboardType: TextInputType.url,
                  style: KendaTypography.monoMd(p.textPrimary),
                  onChanged: (_) {
                    if (errorText != null) {
                      setDialogState(() => errorText = null);
                    }
                  },
                  decoration: InputDecoration(
                    hintText: 'http://10.0.2.2:4000',
                    errorText: errorText,
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: KendaPillButton(
                        label: 'cancel',
                        variant: KendaButtonVariant.dark,
                        height: 44,
                        onPressed: () => Navigator.pop(dialogContext),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: KendaPillButton(
                        label: 'save',
                        height: 44,
                        onPressed: () async {
                          final validationError =
                              SettingsProvider.validateApiBaseUrl(
                            _urlController.text,
                          );
                          if (validationError != null) {
                            setDialogState(() => errorText = validationError);
                            return;
                          }
                          final auth = context.read<AuthProvider>();
                          final nav = Navigator.of(dialogContext);
                          try {
                            await settings.setApiBaseUrl(_urlController.text);
                          } on ArgumentError catch (e) {
                            setDialogState(
                              () => errorText = e.message?.toString(),
                            );
                            return;
                          }
                          auth.api.updateBaseUrl(settings.apiBaseUrl);
                          if (auth.isAuthenticated &&
                              !auth.isDemoActive &&
                              !settings.demoMode) {
                            auth.reconnectSignaling(settings.apiBaseUrl);
                          }
                          if (!mounted) return;
                          nav.pop();
                          showKendaToast(context, 'server url updated');
                        },
                      ),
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

  @override
  Widget build(BuildContext context) {
    final p = context.kenda;
    final user = context.watch<AuthProvider>().currentOrDemoUser;
    final auth = context.watch<AuthProvider>();
    final settings = context.watch<SettingsProvider>();
    final isDark = settings.themeModePref != 'light';

    final body = Scaffold(
      backgroundColor: p.bgCanvas,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.symmetric(
            horizontal: KendaSpacing.pageMargin,
            vertical: KendaSpacing.md,
          ),
          children: [
            // Stitch Top Header: Back < left + centered grabber handle
            Row(
              children: [
                KendaIconButton(
                  icon: Icons.chevron_left_rounded,
                  tooltip: 'Back',
                  backgroundColor: p.bgSurface,
                  iconColor: p.textPrimary,
                  size: 36,
                  iconSize: 22,
                  onPressed: () => Navigator.maybePop(context),
                ),
                const Spacer(),
                Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: p.borderSubtle,
                    borderRadius: BorderRadius.circular(KendaRadii.full),
                  ),
                ),
                const Spacer(),
                const SizedBox(width: 36),
              ],
            ),
            const SizedBox(height: 20),
            // Centered Circular User Portrait + Bold Name (Stitch Screen 06!)
            Center(
              child: GestureDetector(
                onTap: () => Navigator.pushNamed(context, AppRoutes.editProfile),
                child: KendaAvatar(
                  name: user.displayName,
                  assetPath: KendaPortraits.currentUser,
                  size: 86,
                  borderColor: p.borderSubtle,
                  borderWidth: 2,
                ),
              ),
            ),
            const SizedBox(height: 12),
            Center(
              child: Text(
                user.displayName,
                style: KendaTypography.headlineMd(p.textPrimary),
              ),
            ),
            const SizedBox(height: 12),
            // Sleek centered pill toggle `☾ dark theme` directly under name
            Center(
              child: KendaPressScale(
                key: const Key('theme_toggle_row'),
                onTap: () => settings.setThemeModePref(
                  isDark ? 'light' : 'dark',
                ),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 16, vertical: 8),
                  decoration: BoxDecoration(
                    color: p.bgSurface,
                    borderRadius: BorderRadius.circular(KendaRadii.full),
                    border: Border.all(color: p.borderSubtle),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        isDark
                            ? Icons.dark_mode_rounded
                            : Icons.light_mode_rounded,
                        size: 16,
                        color: p.textPrimary,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        isDark ? 'dark theme' : 'light theme',
                        style: KendaTypography.labelMd(p.textPrimary),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 22),
            // ONE unified Stitch card (28px radius, hairline dividers) with 5 colorful rows!
            Container(
              decoration: BoxDecoration(
                color: p.bgSurface,
                borderRadius: BorderRadius.circular(KendaRadii.lg),
                border: Border.all(color: p.borderSubtle),
              ),
              clipBehavior: Clip.antiAlias,
              child: Column(
                children: [
                  _UnifiedRow(
                    icon: Icons.edit_rounded,
                    iconColor: KendaColors.accentBlue,
                    title: 'edit profile',
                    onTap: () =>
                        Navigator.pushNamed(context, AppRoutes.editProfile),
                  ),
                  Divider(height: 1, color: p.borderSubtle),
                  _UnifiedRow(
                    icon: Icons.auto_awesome_rounded,
                    iconColor: KendaColors.accentYellow,
                    title: 'power moves ↗',
                    onTap: () =>
                        Navigator.pushNamed(context, AppRoutes.powerMoves),
                  ),
                  Divider(height: 1, color: p.borderSubtle),
                  _UnifiedRow(
                    icon: Icons.lock_rounded,
                    iconColor: KendaColors.secondary,
                    title: 'legal stuff',
                    onTap: () =>
                        Navigator.pushNamed(context, AppRoutes.legalStuff),
                  ),
                  Divider(height: 1, color: p.borderSubtle),
                  _UnifiedRow(
                    icon: Icons.favorite_rounded,
                    iconColor: KendaColors.error,
                    title: 'send feedback',
                    onTap: () =>
                        Navigator.pushNamed(context, AppRoutes.sendFeedback),
                  ),
                  Divider(height: 1, color: p.borderSubtle),
                  _UnifiedRow(
                    icon: Icons.warning_amber_rounded,
                    iconColor: KendaColors.tertiary,
                    title: 'danger zone',
                    onTap: () =>
                        Navigator.pushNamed(context, AppRoutes.dangerZone),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 22),
            // Secondary Phase 6 grouped sections below the fold
            Text(
              'safety & privacy',
              style: KendaTypography.labelMd(p.textSecondary),
            ),
            const SizedBox(height: 8),
            Container(
              decoration: BoxDecoration(
                color: p.bgSurface,
                borderRadius: BorderRadius.circular(KendaRadii.lg),
                border: Border.all(color: p.borderSubtle),
              ),
              clipBehavior: Clip.antiAlias,
              child: Column(
                children: [
                  _UnifiedRow(
                    icon: Icons.shield_rounded,
                    iconColor: p.brandPrimary,
                    title: 'safety & privacy',
                    subtitle: 'blocks, active sessions, rotate #pin, export',
                    onTap: () =>
                        Navigator.pushNamed(context, AppRoutes.safetyPrivacy),
                  ),
                  Divider(height: 1, color: p.borderSubtle),
                  _UnifiedRow(
                    icon: Icons.history_rounded,
                    iconColor: p.accentInfo,
                    title: 'activity',
                    subtitle: 'calls, pings & friend events (no audio saved)',
                    onTap: () =>
                        Navigator.pushNamed(context, AppRoutes.activity),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            Text(
              'appearance & audio',
              style: KendaTypography.labelMd(p.textSecondary),
            ),
            const SizedBox(height: 8),
            KendaSquircleCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('theme mode', style: KendaTypography.labelSm(p.textSecondary)),
                  const SizedBox(height: 8),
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
                              key: Key('theme_mode_$mode'),
                              onTap: () => settings.setThemeModePref(mode),
                              child: Container(
                                padding: const EdgeInsets.symmetric(vertical: 8),
                                decoration: BoxDecoration(
                                  color: settings.themeModePref == mode
                                      ? p.inverseBg
                                      : Colors.transparent,
                                  borderRadius:
                                      BorderRadius.circular(KendaRadii.full),
                                ),
                                child: Text(
                                  mode,
                                  textAlign: TextAlign.center,
                                  style: KendaTypography.labelMd(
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
                  const SizedBox(height: 14),
                  Text('accent color',
                      style: KendaTypography.labelSm(p.textSecondary)),
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      for (final preset in KendaAccentPreset.all)
                        GestureDetector(
                          key: Key('accent_${preset.id}'),
                          onTap: () => settings.setAccentPreset(preset.id),
                          child: AnimatedContainer(
                            duration: KendaMotion.stateChange,
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: preset.color,
                              shape: BoxShape.circle,
                              border: settings.accentPreset == preset.id
                                  ? Border.all(color: p.textPrimary, width: 3)
                                  : null,
                            ),
                            child: settings.accentPreset == preset.id
                                ? const Icon(Icons.check_rounded,
                                    color: Colors.white, size: 18)
                                : null,
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'permissions',
              style: KendaTypography.labelMd(p.textSecondary),
            ),
            const SizedBox(height: 8),
            KendaToggleRow(
              icon: Icons.mic_rounded,
              iconColor: KendaColors.secondary,
              title: 'microphone',
              subtitle: 'required for live walkie-talkie voice',
              value: settings.micPermission,
              onChanged: settings.setMicPermission,
            ),
            const SizedBox(height: 8),
            KendaToggleRow(
              icon: Icons.notifications_active_rounded,
              iconColor: KendaColors.accentBlue,
              title: 'notifications',
              subtitle: 'alerts for incoming friend requests & voice',
              value: settings.notifPermission,
              onChanged: settings.setNotifPermission,
            ),
            const SizedBox(height: 8),
            KendaToggleRow(
              icon: Icons.bolt_rounded,
              iconColor: KendaColors.accentYellow,
              title: 'background audio',
              subtitle: 'hear friends even while multitasking',
              value: settings.bgPermission,
              onChanged: settings.setBgPermission,
            ),
            const SizedBox(height: 20),
            Text(
              'developer & server',
              style: KendaTypography.labelMd(p.textSecondary),
            ),
            const SizedBox(height: 8),
            KendaToggleRow(
              icon: Icons.science_rounded,
              iconColor: KendaColors.tertiary,
              title: 'demo / offline mode',
              subtitle: (settings.demoMode || auth.isDemoActive)
                  ? 'active — local seeded friends'
                  : 'live server mode enabled',
              value: settings.demoMode,
              activeColor: KendaColors.tertiary,
              onChanged: settings.setDemoMode,
            ),
            const SizedBox(height: 8),
            Container(
              decoration: BoxDecoration(
                color: p.bgSurface,
                borderRadius: BorderRadius.circular(KendaRadii.lg),
                border: Border.all(color: p.borderSubtle),
              ),
              child: _UnifiedRow(
                icon: Icons.dns_rounded,
                iconColor: p.textSecondary,
                title: 'server url',
                subtitle: settings.apiBaseUrl,
                onTap: _showServerUrlDialog,
              ),
            ),
            const SizedBox(height: 28),
            // Subtle Stitch footer: KendaLogo + version
            Center(
              child: KendaLogo(
                size: 32,
                fillColor: p.brandPrimary,
                showShadow: false,
              ),
            ),
            const SizedBox(height: 6),
            Center(
              child: Text(
                'v${KendaEnv.appVersion} (${KendaEnv.buildNumber})',
                style: KendaTypography.monoMd(p.textSecondary),
              ),
            ),
            const SizedBox(height: 16),
          ],
        ),
      ),
    );

    return KendaResponsiveShell(
      activeTab: KendaNavTab.settings,
      child: body,
    );
  }
}

class _UnifiedRow extends StatelessWidget {
  const _UnifiedRow({
    required this.icon,
    required this.iconColor,
    required this.title,
    this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final Color iconColor;
  final String title;
  final String? subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.kenda;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: iconColor.withValues(alpha: 0.16),
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, color: iconColor, size: 19),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: KendaTypography.titleMd(p.textPrimary),
                    ),
                    if (subtitle != null) ...[
                      const SizedBox(height: 2),
                      Text(
                        subtitle!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: KendaTypography.bodySm(p.textSecondary),
                      ),
                    ],
                  ],
                ),
              ),
              Icon(Icons.chevron_right_rounded, color: p.textSecondary),
            ],
          ),
        ),
      ),
    );
  }
}
