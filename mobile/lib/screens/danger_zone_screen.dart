import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../config/routes.dart';
import '../state/auth_provider.dart';
import '../state/friends_provider.dart';
import '../theme/kenda_colors.dart';
import '../theme/kenda_palette.dart';
import '../theme/kenda_theme.dart';
import '../theme/kenda_typography.dart';
import '../widgets/kenda_avatar.dart';
import '../widgets/kenda_button.dart';
import '../widgets/kenda_sheet.dart';
import '../widgets/kenda_toast.dart';

/// Screen 17 — Danger Zone matching Google Stitch pixel-for-pixel:
/// Top drag handle, huge centered purple `×` circle, `danger zone`, compact profile pill (`active`),
/// card 1 (`log out of KENDA` + solid red `log out` pill),
/// card 2 (`delete account` + red-outlined dark `delete account` pill),
/// link to export data, and bottom `close` text.
/// Keeps the 5-second countdown + `DELETE` confirmation sheet!
class DangerZoneScreen extends StatelessWidget {
  const DangerZoneScreen({super.key});

  Future<void> _confirmLogout(BuildContext context) async {
    final confirmed = await showModalBottomSheet<bool>(
      context: context,
      builder: (_) => const _CountdownConfirmSheet(
        icon: Icons.logout_rounded,
        iconColor: KendaColors.accentYellow,
        title: 'are you sure?',
        message: 'you can sign back in anytime.',
        actionLabel: 'log out',
        isDestructive: false,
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
    final confirmed = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (_) => const _CountdownConfirmSheet(
        icon: Icons.delete_forever_rounded,
        iconColor: KendaColors.error,
        title: 'are you sure?',
        message:
            'permanently erase your profile, friend list, and PIN. this cannot be undone.',
        actionLabel: 'delete account',
        isDestructive: true,
        requireDeleteWord: true,
      ),
    );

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
    final p = context.kenda;
    final user = context.watch<AuthProvider>().currentOrDemoUser;

    return Scaffold(
      backgroundColor: p.bgCanvas,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.symmetric(
            horizontal: KendaSpacing.pageMargin,
            vertical: KendaSpacing.md,
          ),
          children: [
            // Stitch top drag handle
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: p.borderSubtle,
                  borderRadius: BorderRadius.circular(KendaRadii.full),
                ),
              ),
            ),
            const SizedBox(height: 22),
            // Huge centered purple X circle (Stitch Screen 17!)
            Center(
              child: Container(
                width: 72,
                height: 72,
                decoration: const BoxDecoration(
                  color: KendaColors.tertiary,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.close_rounded,
                  color: Colors.white,
                  size: 38,
                ),
              ),
            ),
            const SizedBox(height: 14),
            Center(
              child: Text(
                'danger zone',
                style: KendaTypography.displayLgMobile(p.textPrimary),
              ),
            ),
            const SizedBox(height: 6),
            Center(
              child: Text(
                'manage your session or delete your account',
                style: KendaTypography.bodyMd(p.textSecondary),
              ),
            ),
            const SizedBox(height: 18),
            // Compact profile pill (`active`)
            KendaSquircleCard(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              radius: KendaRadii.full,
              child: Row(
                children: [
                  KendaAvatar(
                    name: user.displayName,
                    assetPath: KendaPortraits.currentUser,
                    size: 40,
                    isOnline: true,
                    showOnlineDot: true,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(user.displayName,
                            style: KendaTypography.titleMd(p.textPrimary)),
                        Text(
                          'PIN: ${user.pin}',
                          style: KendaTypography.monoMd(p.textSecondary),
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
                      style: KendaTypography.labelSm(p.statusOnline),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            // Card 1: Log out with solid red `log out` pill (Stitch Screen 17)
            KendaSquircleCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('log out of KENDA',
                      style: KendaTypography.titleLg(p.textPrimary)),
                  const SizedBox(height: 4),
                  Text(
                    'you will stop receiving live voice calls until you sign back in.',
                    style: KendaTypography.bodySm(p.textSecondary),
                  ),
                  const SizedBox(height: 14),
                  KendaPillButton(
                    label: 'log out',
                    variant: KendaButtonVariant.red,
                    onPressed: () => _confirmLogout(context),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            // Card 2: Delete account with red-outlined dark `delete account` pill (Stitch Screen 17)
            KendaSquircleCard(
              borderColor: p.danger.withValues(alpha: 0.5),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'delete account',
                    style: KendaTypography.titleLg(p.danger),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'permanently erase your profile, friend list, and PIN. this cannot be undone.',
                    style: KendaTypography.bodySm(p.textSecondary),
                  ),
                  const SizedBox(height: 14),
                  GestureDetector(
                    onTap: () => _confirmDeleteAccount(context),
                    child: Container(
                      width: double.infinity,
                      height: 54,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: p.bgSurfaceElevated,
                        borderRadius: BorderRadius.circular(KendaRadii.full),
                        border: Border.all(color: p.danger, width: 1.5),
                      ),
                      child: Text(
                        'delete account',
                        style: KendaTypography.titleLg(p.danger),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Center(
              child: TextButton.icon(
                onPressed: () =>
                    Navigator.pushNamed(context, AppRoutes.safetyPrivacy),
                icon: Icon(Icons.download_rounded,
                    size: 16, color: p.textSecondary),
                label: Text(
                  'export my data first →',
                  style: KendaTypography.labelMd(p.textSecondary),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Center(
              child: TextButton(
                onPressed: () => Navigator.maybePop(context),
                child: Text(
                  'close',
                  style: KendaTypography.titleMd(p.textSecondary),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CountdownConfirmSheet extends StatefulWidget {
  const _CountdownConfirmSheet({
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.message,
    required this.actionLabel,
    required this.isDestructive,
    this.requireDeleteWord = false,
  });

  final IconData icon;
  final Color iconColor;
  final String title;
  final String message;
  final String actionLabel;
  final bool isDestructive;
  final bool requireDeleteWord;

  @override
  State<_CountdownConfirmSheet> createState() => _CountdownConfirmSheetState();
}

class _CountdownConfirmSheetState extends State<_CountdownConfirmSheet> {
  static const int _initialSeconds = 5;
  int _secondsLeft = _initialSeconds;
  Timer? _timer;
  final _deleteCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      setState(() {
        if (_secondsLeft > 1) {
          _secondsLeft -= 1;
        } else {
          _secondsLeft = 0;
          t.cancel();
        }
      });
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _deleteCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.kenda;
    final wordOk = !widget.requireDeleteWord ||
        _deleteCtrl.text.trim().toUpperCase() == 'DELETE';
    final canConfirm = _secondsLeft == 0 && wordOk;
    final progress = (_initialSeconds - _secondsLeft) / _initialSeconds;

    return Padding(
      padding:
          EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: KendaSquircleSheet(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(widget.icon, size: 36, color: widget.iconColor),
            const SizedBox(height: 10),
            Text(widget.title,
                style: KendaTypography.headlineMd(p.textPrimary)),
            const SizedBox(height: 6),
            Text(
              widget.message,
              textAlign: TextAlign.center,
              style: KendaTypography.bodyMd(p.textSecondary),
            ),
            if (widget.requireDeleteWord) ...[
              const SizedBox(height: 14),
              TextField(
                controller: _deleteCtrl,
                textAlign: TextAlign.center,
                textCapitalization: TextCapitalization.characters,
                style: KendaTypography.monoLg(p.danger),
                decoration: const InputDecoration(hintText: 'DELETE'),
                onChanged: (_) => setState(() {}),
              ),
            ],
            const SizedBox(height: 18),
            ClipRRect(
              borderRadius: BorderRadius.circular(KendaRadii.full),
              child: LinearProgressIndicator(
                value: progress,
                minHeight: 4,
                backgroundColor: p.bgSurfaceElevated,
                valueColor: AlwaysStoppedAnimation<Color>(
                  widget.isDestructive ? p.brandPrimary : p.accentWarn,
                ),
              ),
            ),
            const SizedBox(height: 12),
            KendaPillButton(
              key: const Key('danger_confirm_action_btn'),
              label: _secondsLeft > 0
                  ? '${widget.actionLabel} (${_secondsLeft}s)'
                  : widget.actionLabel,
              variant: widget.isDestructive
                  ? KendaButtonVariant.red
                  : KendaButtonVariant.primaryWhite,
              enabled: canConfirm,
              onPressed: canConfirm ? () => Navigator.pop(context, true) : null,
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
  }
}
