import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../models/demo_seed.dart';
import '../models/friend.dart';
import '../services/api_client.dart';
import '../state/auth_provider.dart';
import '../state/friends_provider.dart';
import '../theme/kenda_palette.dart';
import '../theme/kenda_theme.dart';
import '../theme/kenda_typography.dart';
import '../widgets/kenda_avatar.dart';
import '../widgets/kenda_button.dart';
import '../widgets/kenda_pin_pill.dart';
import '../widgets/kenda_qr_sheet.dart';
import '../widgets/kenda_sheet.dart';
import '../widgets/kenda_toast.dart';

/// Screen 09 — Add Friend by `#pin` OR `@username` with inline preview, QR card trigger, and invite copy.
class AddFriendPinScreen extends StatefulWidget {
  const AddFriendPinScreen({super.key});

  @override
  State<AddFriendPinScreen> createState() => _AddFriendPinScreenState();
}

class _AddFriendPinScreenState extends State<AddFriendPinScreen> {
  final _queryController = TextEditingController();
  LookupResult? _preview;
  String? _errorText;
  bool _loading = false;

  @override
  void dispose() {
    _queryController.dispose();
    super.dispose();
  }

  Future<void> _lookup() async {
    final raw = _queryController.text.trim();
    final me = context.read<AuthProvider>().currentOrDemoUser;
    if (DemoSeed.normalizePin(raw) == DemoSeed.normalizePin(me.pin) ||
        (me.username != null &&
            me.username!.isNotEmpty &&
            raw.toLowerCase().replaceFirst(RegExp(r'^@+'), '') ==
                me.username!.toLowerCase())) {
      setState(() {
        _preview = null;
        _errorText = "that's you — enter a friend's #pin or @username";
      });
      return;
    }
    setState(() {
      _loading = true;
      _errorText = null;
    });
    try {
      final res = await context.read<FriendsProvider>().lookupByQuery(raw);
      if (mounted) setState(() => _preview = res);
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _preview = null;
          _errorText = e.message;
        });
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _sendRequest() async {
    final targetPin = _preview?.pin ?? _queryController.text;
    setState(() => _loading = true);
    try {
      final req =
          await context.read<FriendsProvider>().sendFriendRequest(targetPin);
      if (!mounted) return;
      showKendaToast(context, 'request sent to ${req.displayName}!');
      setState(() {
        _preview = LookupResult(
          id: req.userId,
          pin: req.pin,
          displayName: req.displayName,
          username: req.username,
          avatarEmoji: req.avatarEmoji,
          relationship: 'outgoing_pending',
        );
      });
    } on ApiException catch (e) {
      if (mounted) setState(() => _errorText = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.kenda;
    final user = context.watch<AuthProvider>().currentOrDemoUser;

    return Scaffold(
      backgroundColor: p.bgCanvas,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: KendaSpacing.pageMargin,
            vertical: KendaSpacing.md,
          ),
          child: Column(
            children: [
              Row(
                children: [
                  KendaIconButton(
                    icon: Icons.close_rounded,
                    tooltip: 'Close',
                    onPressed: () => Navigator.maybePop(context),
                  ),
                ],
              ),
              Expanded(
                child: SingleChildScrollView(
                  child: Column(
                    children: [
                      const SizedBox(height: 24),
                      Text(
                        'add a friend',
                        style: KendaTypography.displayLgMobile(p.textPrimary),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'enter their #pin or @username',
                        style: KendaTypography.bodyMd(p.textSecondary),
                      ),
                      const SizedBox(height: 28),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _queryController,
                              autocorrect: false,
                              style: KendaTypography.monoLg(p.textPrimary),
                              decoration: InputDecoration(
                                hintText: 'M5Y-3N8 or @maya',
                                hintStyle: KendaTypography.bodyLg(
                                  p.textSecondary,
                                ),
                              ),
                              onChanged: (_) => setState(() {
                                _errorText = null;
                                _preview = null;
                              }),
                              onSubmitted: (_) => _lookup(),
                            ),
                          ),
                          const SizedBox(width: 12),
                          KendaIconButton(
                            icon: Icons.arrow_forward_rounded,
                            size: 56,
                            backgroundColor: p.inverseBg,
                            iconColor: p.inverseFg,
                            tooltip: 'Look up friend',
                            onPressed: _loading ? null : _lookup,
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 8,
                        children: ['#M5Y-3N8', '@leo'].map((chipVal) {
                          return ActionChip(
                            backgroundColor: p.bgSurface,
                            side: BorderSide(color: p.borderSubtle),
                            label: Text(
                              chipVal,
                              style: KendaTypography.monoMd(p.textSecondary),
                            ),
                            onPressed: () {
                              _queryController.text = chipVal;
                              _lookup();
                            },
                          );
                        }).toList(),
                      ),
                      if (_errorText != null) ...[
                        const SizedBox(height: 16),
                        Text(
                          _errorText!,
                          style: KendaTypography.labelLg(p.danger),
                        ),
                      ],
                      if (_preview != null) ...[
                        const SizedBox(height: 24),
                        KendaSquircleCard(
                          child: Column(
                            children: [
                              KendaAvatar(
                                name: _preview!.displayName,
                                size: 72,
                              ),
                              const SizedBox(height: 10),
                              Text(
                                _preview!.displayName,
                                style: KendaTypography.headlineMd(p.textPrimary),
                              ),
                              if (_preview!.username != null)
                                Text(
                                  '@${_preview!.username}',
                                  style: KendaTypography.bodySm(p.textSecondary),
                                ),
                              const SizedBox(height: 4),
                              Text(
                                'PIN: ${_preview!.pin}',
                                style: KendaTypography.monoMd(p.textSecondary),
                              ),
                              const SizedBox(height: 16),
                              KendaPillButton(
                                label: switch (_preview!.relationship) {
                                  'friend' => 'already friends',
                                  'outgoing_pending' => 'request sent ✓',
                                  'incoming_pending' => 'check requests!',
                                  _ => 'send friend request',
                                },
                                enabled: _preview!.relationship == 'none',
                                loading: _loading,
                                onPressed: _preview!.relationship == 'none'
                                    ? _sendRequest
                                    : null,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              Wrap(
                alignment: WrapAlignment.center,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 10,
                runSpacing: 10,
                children: [
                  KendaPinBadge(pin: user.pin),
                  KendaPillButton(
                    key: const Key('add_pin_scan_qr_btn'),
                    label: 'my qr',
                    height: 38,
                    fullWidth: false,
                    variant: KendaButtonVariant.dark,
                    leading: Icon(
                      Icons.qr_code_2_rounded,
                      size: 16,
                      color: p.textPrimary,
                    ),
                    onPressed: () => showKendaQrSheet(
                      context,
                      myPin: user.pin,
                      displayName: user.displayName,
                      onScannedPin: (scannedPin) async {
                        await context
                            .read<FriendsProvider>()
                            .sendFriendRequest(scannedPin);
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              KendaPillButton(
                label: 'invite your people',
                variant: KendaButtonVariant.dark,
                trailing: Icon(Icons.share_rounded,
                    color: p.textPrimary, size: 18),
                onPressed: () async {
                  final text = 'add me on kenda! my pin is #${user.pin}';
                  try {
                    await Clipboard.setData(ClipboardData(text: text));
                  } catch (_) {}
                  if (context.mounted) {
                    showKendaToast(context, 'invite copied to clipboard!');
                  }
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}
