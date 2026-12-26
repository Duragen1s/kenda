import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../config/env.dart';
import '../config/routes.dart';
import '../state/auth_provider.dart';
import '../state/settings_provider.dart';
import '../theme/kenda_colors.dart';
import '../theme/kenda_theme.dart';
import '../theme/kenda_typography.dart';
import '../widgets/kenda_avatar.dart';
import '../widgets/kenda_button.dart';
import '../widgets/kenda_press_scale.dart';
import '../widgets/kenda_sheet.dart';
import '../widgets/kenda_toast.dart';
import '../widgets/kenda_toggle_row.dart';

/// Screen 06 — Settings & Permissions (menu rows, permission toggles, server URL & demo mode toggle).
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
    final settings = context.read<SettingsProvider>();
    _urlController.text = settings.apiBaseUrl;
    String? errorText;
    showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => Dialog(
          backgroundColor: KendaColors.surfaceContainer,
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('server url', style: KendaTypography.headlineMd()),
                const SizedBox(height: 6),
                Text(
                  'point to your local kenda server (default 10.0.2.2:4000 on android emulator)',
                  style: KendaTypography.bodySm(KendaColors.onSurfaceVariant),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: _urlController,
                  keyboardType: TextInputType.url,
                  style: KendaTypography.monoMd(),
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
    final user = context.watch<AuthProvider>().currentOrDemoUser;
    final auth = context.watch<AuthProvider>();
    final settings = context.watch<SettingsProvider>();

    final scheme = Theme.of(context).colorScheme;
    final isDark = settings.isDarkMode;

    return Scaffold(
      backgroundColor: scheme.surface,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.symmetric(
            horizontal: KendaSpacing.pageMargin,
            vertical: KendaSpacing.md,
          ),
          children: [
            Row(
              children: [
                KendaIconButton(
                  icon: Icons.chevron_left_rounded,
                  tooltip: 'Back',
                  backgroundColor: scheme.surfaceContainer,
                  iconColor: scheme.onSurface,
                  onPressed: () => Navigator.maybePop(context),
                ),
                const SizedBox(width: 12),
                Text(
                  'settings',
                  style: KendaTypography.headlineMd(scheme.onSurface),
                ),
              ],
            ),
            const SizedBox(height: 18),
            // Profile Header
            KendaSquircleCard(
              color: scheme.surfaceContainer,
              child: Row(
                children: [
                  KendaAvatar(
                    name: user.displayName,
                    size: 56,
                    colorHex: user.avatarColorHex,
                    emoji: user.avatarEmoji,
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          user.displayName,
                          style: KendaTypography.headlineMd(scheme.onSurface),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'PIN: ${user.pin}',
                          style: KendaTypography.monoMd(
                            scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: (settings.demoMode || auth.isDemoActive)
                          ? KendaColors.accentYellow.withValues(alpha: 0.16)
                          : KendaColors.secondary.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(KendaRadii.full),
                    ),
                    child: Text(
                      (settings.demoMode || auth.isDemoActive) ? 'demo' : 'live',
                      style: KendaTypography.labelSm(
                        (settings.demoMode || auth.isDemoActive)
                            ? KendaColors.accentYellow
                            : KendaColors.secondary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            KendaToggleRow(
              key: const Key('theme_toggle_row'),
              icon: isDark ? Icons.dark_mode_rounded : Icons.light_mode_rounded,
              iconColor: isDark ? KendaColors.tertiary : KendaColors.accentYellow,
              title: isDark ? 'dark theme' : 'light theme',
              subtitle: 'switch between dark and light surfaces',
              value: isDark,
              activeColor: KendaColors.tertiary,
              onChanged: settings.setDarkMode,
            ),
            const SizedBox(height: 10),
            _MenuRow(
              icon: Icons.edit_rounded,
              iconColor: KendaColors.accentBlue,
              title: 'edit profile',
              onTap: () => Navigator.pushNamed(context, AppRoutes.editProfile),
            ),
            const SizedBox(height: 10),
            _MenuRow(
              icon: Icons.auto_awesome_rounded,
              iconColor: KendaColors.accentYellow,
              title: 'power moves ↗',
              onTap: () => Navigator.pushNamed(context, AppRoutes.powerMoves),
            ),
            const SizedBox(height: 10),
            _MenuRow(
              icon: Icons.lock_rounded,
              iconColor: KendaColors.secondary,
              title: 'legal stuff',
              onTap: () => Navigator.pushNamed(context, AppRoutes.legalStuff),
            ),
            const SizedBox(height: 10),
            _MenuRow(
              icon: Icons.favorite_rounded,
              iconColor: KendaColors.error,
              title: 'send feedback',
              onTap: () => Navigator.pushNamed(context, AppRoutes.sendFeedback),
            ),
            const SizedBox(height: 20),
            Text(
              'permissions',
              style: KendaTypography.labelMd(KendaColors.onSurfaceVariant),
            ),
            const SizedBox(height: 10),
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
              'connection & testing',
              style: KendaTypography.labelMd(KendaColors.onSurfaceVariant),
            ),
            const SizedBox(height: 10),
            KendaToggleRow(
              icon: Icons.science_rounded,
              iconColor: KendaColors.tertiary,
              title: 'demo / offline mode',
              subtitle: 'use local seeded friends without a server',
              value: settings.demoMode,
              activeColor: KendaColors.tertiary,
              onChanged: settings.setDemoMode,
            ),
            const SizedBox(height: 8),
            _MenuRow(
              icon: Icons.dns_rounded,
              iconColor: KendaColors.onSurfaceVariant,
              title: 'server url',
              subtitle: settings.apiBaseUrl,
              onTap: _showServerUrlDialog,
            ),
            const SizedBox(height: 20),
            _MenuRow(
              icon: Icons.warning_amber_rounded,
              iconColor: KendaColors.error,
              title: 'danger zone',
              titleColor: KendaColors.error,
              onTap: () => Navigator.pushNamed(context, AppRoutes.dangerZone),
            ),
            const SizedBox(height: 24),
            Center(
              child: Text(
                'v${KendaEnv.appVersion} (${KendaEnv.buildNumber})',
                style: KendaTypography.monoMd(KendaColors.onSurfaceVariant),
              ),
            ),
            const SizedBox(height: 12),
          ],
        ),
      ),
    );
  }
}

class _MenuRow extends StatelessWidget {
  const _MenuRow({
    required this.icon,
    required this.iconColor,
    required this.title,
    this.subtitle,
    this.titleColor = KendaColors.onSurface,
    required this.onTap,
  });

  final IconData icon;
  final Color iconColor;
  final String title;
  final String? subtitle;
  final Color titleColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final resolvedTitleColor =
        titleColor == KendaColors.onSurface ? scheme.onSurface : titleColor;
    return KendaPressScale(
      onTap: onTap,
      child: KendaSquircleCard(
        color: scheme.surfaceContainer,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: iconColor.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: iconColor, size: 20),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: KendaTypography.titleMd(resolvedTitleColor),
                  ),
                  if (subtitle != null) ...[
                    const SizedBox(height: 2),
                    Text(
                      subtitle!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: KendaTypography.bodySm(
                        scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            Icon(Icons.chevron_right_rounded, color: scheme.onSurfaceVariant),
          ],
        ),
      ),
    );
  }
}
