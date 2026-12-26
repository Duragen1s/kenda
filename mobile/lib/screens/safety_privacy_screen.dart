import 'dart:convert';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../state/auth_provider.dart';
import '../state/friends_provider.dart';
import '../theme/kenda_palette.dart';
import '../theme/kenda_theme.dart';
import '../theme/kenda_typography.dart';
import '../widgets/kenda_avatar.dart';
import '../widgets/kenda_button.dart';
import '../widgets/kenda_empty_state.dart';
import '../widgets/kenda_pin_pill.dart';
import '../widgets/kenda_sheet.dart';
import '../widgets/kenda_toast.dart';
import '../widgets/kenda_toggle_row.dart';
import '../widgets/kenda_top_bar.dart';

/// Phase 6 — Safety & Privacy Hub:
/// - Discoverable by @username toggle (with teen-mode note)
/// - Rotate my #PIN with confirmation dialog
/// - Blocked Users list + 1-tap Unblock
/// - Active Sessions list + Revoke / Revoke all others
/// - Export my data (JSON) preview + copy button
class SafetyPrivacyScreen extends StatefulWidget {
  const SafetyPrivacyScreen({super.key});

  @override
  State<SafetyPrivacyScreen> createState() => _SafetyPrivacyScreenState();
}

class _SafetyPrivacyScreenState extends State<SafetyPrivacyScreen> {
  bool _loading = true;
  bool _rotating = false;
  bool _exporting = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadAll());
  }

  Future<void> _loadAll() async {
    if (!mounted) return;
    setState(() => _loading = true);
    final auth = context.read<AuthProvider>();
    final friends = context.read<FriendsProvider>();
    try {
      await Future.wait([
        auth.fetchSessions(),
        friends.fetchBlocks(),
      ]);
    } catch (_) {}
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _confirmRotatePin() async {
    final p = context.kenda;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: p.bgSurface,
        title: Text('rotate your #pin?',
            style: KendaTypography.headlineMd(p.textPrimary)),
        content: Text(
          'your old #pin will stop working immediately. current friends stay connected.',
          style: KendaTypography.bodyMd(p.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text('cancel', style: KendaTypography.labelLg(p.textSecondary)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text('rotate pin', style: KendaTypography.labelLg(p.brandPrimary)),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _rotating = true);
    try {
      final updated = await context.read<AuthProvider>().rotatePin();
      if (mounted) {
        showKendaToast(context, 'new pin: #${updated.pin}');
      }
    } catch (e) {
      if (mounted) {
        showKendaToast(context, 'could not rotate pin');
      }
    } finally {
      if (mounted) setState(() => _rotating = false);
    }
  }

  Future<void> _exportData() async {
    setState(() => _exporting = true);
    try {
      final data = await context.read<AuthProvider>().exportMyData();
      if (!mounted) return;
      final pretty = const JsonEncoder.withIndent('  ').convert(data);
      final p = context.kenda;
      await showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        builder: (ctx) => KendaSquircleSheet(
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('my data export (json)',
                    style: KendaTypography.headlineMd(p.textPrimary)),
                const SizedBox(height: 6),
                Text(
                  'redacted summary — zero audio is ever recorded or stored.',
                  style: KendaTypography.bodySm(p.textSecondary),
                ),
                const SizedBox(height: 12),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: p.bgCanvas,
                    borderRadius: BorderRadius.circular(KendaRadii.base),
                    border: Border.all(color: p.borderSubtle),
                  ),
                  child: SelectableText(
                    pretty,
                    style: KendaTypography.monoMd(p.textPrimary),
                  ),
                ),
                const SizedBox(height: 16),
                KendaPillButton(
                  label: 'copy json',
                  leading: Icon(Icons.content_copy_rounded,
                      color: p.inverseFg, size: 18),
                  onPressed: () {
                    Clipboard.setData(ClipboardData(text: pretty));
                    showKendaToast(context, 'data copied!');
                  },
                ),
                const SizedBox(height: 8),
                KendaPillButton(
                  label: 'close',
                  variant: KendaButtonVariant.dark,
                  onPressed: () => Navigator.pop(ctx),
                ),
              ],
            ),
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.kenda;
    final auth = context.watch<AuthProvider>();
    final friends = context.watch<FriendsProvider>();
    final user = auth.currentOrDemoUser;
    final blocks = friends.blockedUsers;
    final sessions = auth.sessions;
    final hasOtherSessions = sessions.any((s) => !s.isCurrent);

    return Scaffold(
      backgroundColor: p.bgCanvas,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.symmetric(
            horizontal: KendaSpacing.pageMargin,
            vertical: KendaSpacing.md,
          ),
          children: [
            const KendaTopBar(title: 'safety & privacy'),
            const SizedBox(height: 16),
            // Discoverable by @username
            KendaToggleRow(
              key: const Key('discoverable_toggle'),
              icon: Icons.alternate_email_rounded,
              iconColor: p.accentInfo,
              title: 'discoverable by @username',
              subtitle: user.isTeenMode
                  ? 'teen mode default: off — only your #pin can add you'
                  : 'let friends find you by @handle in add friend',
              value: user.discoverableByUsername,
              onChanged: (next) async {
                await auth.updateProfile(discoverableByUsername: next);
                if (context.mounted) {
                  showKendaToast(
                    context,
                    next
                        ? 'discoverable by @username'
                        : 'only #pin lookup enabled',
                  );
                }
              },
            ),
            const SizedBox(height: 16),
            // Rotate my #PIN card
            KendaSquircleCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'your private #pin',
                          style: KendaTypography.titleLg(p.textPrimary),
                        ),
                      ),
                      KendaPinBadge(pin: user.pin, prefix: '#'),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'if your pin leaked, rotate it anytime to block future invites from the old code.',
                    style: KendaTypography.bodySm(p.textSecondary),
                  ),
                  const SizedBox(height: 12),
                  KendaPillButton(
                    key: const Key('rotate_pin_btn'),
                    label: 'rotate my #pin',
                    variant: KendaButtonVariant.dark,
                    height: 46,
                    loading: _rotating,
                    onPressed: _confirmRotatePin,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            // Blocked Users
            Text(
              'blocked users (${blocks.length})',
              style: KendaTypography.labelMd(p.textSecondary),
            ),
            const SizedBox(height: 8),
            if (blocks.isEmpty)
              const KendaEmptyState(
                icon: Icons.verified_user_rounded,
                title: 'no blocked users',
                subtitle: 'anyone you block will appear here so you can unblock them anytime',
              )
            else
              for (final b in blocks)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: KendaSquircleCard(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 10),
                    child: Row(
                      children: [
                        KendaAvatar(name: b.displayName, size: 40),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(b.displayName,
                                  style: KendaTypography.titleMd(p.textPrimary)),
                              Text('#${b.pin}',
                                  style: KendaTypography.monoMd(p.textSecondary)),
                            ],
                          ),
                        ),
                        KendaPillButton(
                          label: 'unblock',
                          fullWidth: false,
                          height: 36,
                          variant: KendaButtonVariant.dark,
                          onPressed: () async {
                            await friends.unblockUser(b.id);
                            if (context.mounted) {
                              showKendaToast(context, '${b.displayName} unblocked');
                            }
                          },
                        ),
                      ],
                    ),
                  ),
                ),
            const SizedBox(height: 20),
            // Active Sessions
            Row(
              children: [
                Expanded(
                  child: Text(
                    'active sessions (${sessions.length})',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: KendaTypography.labelMd(p.textSecondary),
                  ),
                ),
                if (hasOtherSessions)
                  GestureDetector(
                    onTap: () async {
                      await auth.revokeOtherSessions();
                      if (context.mounted) {
                        showKendaToast(context, 'signed out other devices');
                      }
                    },
                    child: Text(
                      'revoke all others',
                      style: KendaTypography.labelSm(p.danger),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            if (_loading)
              const Padding(
                padding: EdgeInsets.all(16),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (sessions.isEmpty)
              const KendaEmptyState(
                icon: Icons.devices_rounded,
                title: 'no sessions listed',
                subtitle: 'sign in on a live server to manage device sessions',
              )
            else
              for (final s in sessions)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: KendaSquircleCard(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 12),
                    child: Row(
                      children: [
                        Icon(
                          s.isCurrent
                              ? Icons.smartphone_rounded
                              : Icons.laptop_rounded,
                          color: s.isCurrent ? p.statusOnline : p.textSecondary,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(s.label,
                                  style: KendaTypography.titleMd(p.textPrimary)),
                              Text(
                                s.isCurrent ? 'current device' : 'active session',
                                style: KendaTypography.bodySm(
                                  s.isCurrent ? p.statusOnline : p.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (!s.isCurrent)
                          TextButton(
                            onPressed: () async {
                              await auth.revokeSession(s.id);
                              if (context.mounted) {
                                showKendaToast(context, 'session revoked');
                              }
                            },
                            child: Text(
                              'revoke',
                              style: KendaTypography.labelMd(p.danger),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
            const SizedBox(height: 20),
            // Export my data (JSON)
            KendaSquircleCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('export my data',
                      style: KendaTypography.titleLg(p.textPrimary)),
                  const SizedBox(height: 4),
                  Text(
                    'download a redacted JSON copy of your profile & metadata.',
                    style: KendaTypography.bodySm(p.textSecondary),
                  ),
                  const SizedBox(height: 12),
                  KendaPillButton(
                    key: const Key('export_data_btn'),
                    label: 'export my data (json)',
                    variant: KendaButtonVariant.dark,
                    height: 46,
                    loading: _exporting,
                    onPressed: _exportData,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }
}
