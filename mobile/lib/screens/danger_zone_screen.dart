import 'dart:async';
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

/// Screen 17 — Danger Zone (log out & delete account with 5s safety countdown modal).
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
            Text(widget.title, style: KendaTypography.headlineMd()),
            const SizedBox(height: 6),
            Text(
              widget.message,
              textAlign: TextAlign.center,
              style: KendaTypography.bodyMd(KendaColors.onSurfaceVariant),
            ),
            if (widget.requireDeleteWord) ...[
              const SizedBox(height: 14),
              TextField(
                controller: _deleteCtrl,
                textAlign: TextAlign.center,
                textCapitalization: TextCapitalization.characters,
                style: KendaTypography.monoLg(KendaColors.error),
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
                backgroundColor: KendaColors.surfaceHigh,
                valueColor: AlwaysStoppedAnimation<Color>(
                  widget.isDestructive
                      ? KendaColors.primary
                      : KendaColors.accentYellow,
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
