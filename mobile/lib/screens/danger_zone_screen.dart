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
import '../widgets/kenda_sheet.dart';
import '../widgets/kenda_toast.dart';

/// Screen 18 — Danger Zone (log out confirmation, delete account with typed confirmation modal).
class DangerZoneScreen extends StatelessWidget {
  const DangerZoneScreen({super.key});

  Future<void> _confirmLogout(BuildContext context) async {
    final confirmed = await showModalBottomSheet<bool>(
      context: context,
      builder: (_) => KendaSquircleSheet(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.logout_rounded,
                size: 36, color: KendaColors.accentYellow),
            const SizedBox(height: 10),
            Text('are you sure?', style: KendaTypography.headlineMd()),
            const SizedBox(height: 6),
            Text(
              'you can sign back in anytime.',
              textAlign: TextAlign.center,
              style: KendaTypography.bodyMd(KendaColors.onSurfaceVariant),
            ),
            const SizedBox(height: 20),
            KendaPillButton(
              label: 'log out',
              variant: KendaButtonVariant.primaryWhite,
              onPressed: () => Navigator.pop(context, true),
            ),
            const SizedBox(height: 10),
            KendaPillButton(
              label: 'cancel',
              variant: KendaButtonVariant.dark,
              onPressed: () => Navigator.pop(context, false),
            ),
          ],
        ),
      ),
    );
    if (confirmed == true && context.mounted) {
      await context.read<AuthProvider>().logout();
      if (context.mounted) {
        context.read<FriendsProvider>().resetToDemo();
        showKendaToast(context, 'logged out');
        Navigator.pushNamedAndRemoveUntil(
          context,
          AppRoutes.welcome,
          (_) => false,
        );
      }
    }
  }

  Future<void> _confirmDeleteAccount(BuildContext context) async {
    final ctrl = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setLocalState) {
          final canDelete = ctrl.text.trim().toUpperCase() == 'DELETE';
          return Dialog(
            backgroundColor: KendaColors.surfaceContainer,
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.delete_forever_rounded,
                      color: KendaColors.error, size: 40),
                  const SizedBox(height: 10),
                  Text('delete account?', style: KendaTypography.headlineMd()),
                  const SizedBox(height: 8),
                  Text(
                    'type DELETE to permanently erase your profile, friend list, and PIN.',
                    textAlign: TextAlign.center,
                    style: KendaTypography.bodySm(KendaColors.onSurfaceVariant),
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: ctrl,
                    textAlign: TextAlign.center,
                    textCapitalization: TextCapitalization.characters,
                    style: KendaTypography.monoLg(KendaColors.error),
                    decoration: const InputDecoration(hintText: 'DELETE'),
                    onChanged: (_) => setLocalState(() {}),
                  ),
                  const SizedBox(height: 18),
                  KendaPillButton(
                    label: 'permanently delete',
                    variant: KendaButtonVariant.red,
                    enabled: canDelete,
                    height: 48,
                    onPressed: canDelete
                        ? () => Navigator.pop(dialogContext, true)
                        : null,
                  ),
                  const SizedBox(height: 8),
                  KendaPillButton(
                    label: 'cancel',
                    variant: KendaButtonVariant.dark,
                    height: 46,
                    onPressed: () => Navigator.pop(dialogContext, false),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
    ctrl.dispose();

    if (confirmed == true && context.mounted) {
      await context.read<AuthProvider>().deleteAccount();
      if (context.mounted) {
        context.read<FriendsProvider>().resetToDemo();
        showKendaToast(context, 'account deleted');
        Navigator.pushNamedAndRemoveUntil(
          context,
          AppRoutes.welcome,
          (_) => false,
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthProvider>().currentOrDemoUser;

    return Scaffold(
      backgroundColor: KendaColors.background,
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
                  onPressed: () => Navigator.maybePop(context),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text('danger zone', style: KendaTypography.displayLgMobile()),
            const SizedBox(height: 6),
            Text(
              'manage your session or delete your account',
              style: KendaTypography.bodyMd(KendaColors.onSurfaceVariant),
            ),
            const SizedBox(height: 20),
            KendaSquircleCard(
              child: Row(
                children: [
                  KendaAvatar(
                    name: user.displayName,
                    size: 52,
                    colorHex: user.avatarColorHex,
                    emoji: user.avatarEmoji,
                    isOnline: true,
                    showOnlineDot: true,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(user.displayName,
                            style: KendaTypography.titleLg()),
                        Text(
                          'PIN: ${user.pin}',
                          style: KendaTypography.monoMd(
                            KendaColors.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: KendaColors.secondary.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(KendaRadii.full),
                    ),
                    child: Text(
                      'active',
                      style: KendaTypography.labelSm(KendaColors.secondary),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            KendaSquircleCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('log out of KENDA', style: KendaTypography.titleLg()),
                  const SizedBox(height: 4),
                  Text(
                    'you will stop receiving live voice calls until you sign back in.',
                    style: KendaTypography.bodySm(KendaColors.onSurfaceVariant),
                  ),
                  const SizedBox(height: 14),
                  KendaPillButton(
                    label: 'log out',
                    variant: KendaButtonVariant.dark,
                    onPressed: () => _confirmLogout(context),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            KendaSquircleCard(
              color: KendaColors.errorContainer.withValues(alpha: 0.25),
              borderColor: KendaColors.error.withValues(alpha: 0.4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'delete account',
                    style: KendaTypography.titleLg(KendaColors.error),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'permanently erase your profile, friend list, and PIN. this cannot be undone.',
                    style: KendaTypography.bodySm(KendaColors.onSurfaceVariant),
                  ),
                  const SizedBox(height: 14),
                  KendaPillButton(
                    label: 'delete account',
                    variant: KendaButtonVariant.red,
                    onPressed: () => _confirmDeleteAccount(context),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
