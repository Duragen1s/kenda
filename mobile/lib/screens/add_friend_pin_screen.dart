import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../models/demo_seed.dart';
import '../models/friend.dart';
import '../services/api_client.dart';
import '../state/auth_provider.dart';
import '../state/friends_provider.dart';
import '../theme/kenda_colors.dart';
import '../theme/kenda_theme.dart';
import '../theme/kenda_typography.dart';
import '../widgets/kenda_avatar.dart';
import '../widgets/kenda_button.dart';
import '../widgets/kenda_pin_pill.dart';
import '../widgets/kenda_qr_sheet.dart';
import '../widgets/kenda_sheet.dart';
import '../widgets/kenda_toast.dart';

/// Screen 09 — Add Friend by `#pin` (`XXX-XXX` auto-hyphen input, lookup preview, send request, copy/share).
class AddFriendPinScreen extends StatefulWidget {
  const AddFriendPinScreen({super.key});

  @override
  State<AddFriendPinScreen> createState() => _AddFriendPinScreenState();
}

class _AddFriendPinScreenState extends State<AddFriendPinScreen> {
  final _pinController = TextEditingController();
  LookupResult? _preview;
  String? _errorText;
  bool _loading = false;

  @override
  void dispose() {
    _pinController.dispose();
    super.dispose();
  }

  void _onPinChanged(String value) {
    final normalized = DemoSeed.normalizePin(value);
    if (normalized != value) {
      _pinController.value = TextEditingValue(
        text: normalized,
        selection: TextSelection.collapsed(offset: normalized.length),
      );
    }
    setState(() {
      _errorText = null;
      if (normalized.length < 7) _preview = null;
    });
  }

  Future<void> _lookup() async {
    final userPin = DemoSeed.normalizePin(
      context.read<AuthProvider>().currentOrDemoUser.pin,
    );
    final enteredPin = DemoSeed.normalizePin(_pinController.text);
    if (enteredPin.isNotEmpty && enteredPin == userPin) {
      setState(() {
        _preview = null;
        _errorText = "that's your own pin — enter a friend's pin instead";
      });
      return;
    }
    setState(() {
      _loading = true;
      _errorText = null;
    });
    try {
      final res =
          await context.read<FriendsProvider>().lookupByPin(_pinController.text);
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
    setState(() => _loading = true);
    try {
      final req = await context
          .read<FriendsProvider>()
          .sendFriendRequest(_pinController.text);
      if (!mounted) return;
      showKendaToast(context, 'request sent to ${req.displayName}!');
      setState(() {
        _preview = LookupResult(
          id: req.userId,
          pin: req.pin,
          displayName: req.displayName,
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
    final user = context.watch<AuthProvider>().currentOrDemoUser;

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
                        'add by #pin',
                        style: KendaTypography.displayLgMobile(),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'ask your friend for their pin',
                        style: KendaTypography.bodyMd(
                          KendaColors.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 28),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _pinController,
                              textCapitalization: TextCapitalization.characters,
                              inputFormatters: [
                                LengthLimitingTextInputFormatter(7),
                              ],
                              style: KendaTypography.monoLg(),
                              decoration: InputDecoration(
                                prefixText: '# ',
                                prefixStyle: KendaTypography.monoLg(
                                  KendaColors.onSurfaceVariant,
                                ),
                                hintText: 'M5Y-3N8',
                                hintStyle: KendaTypography.monoLg(
                                  KendaColors.outline,
                                ),
                              ),
                              onChanged: _onPinChanged,
                              onSubmitted: (_) => _lookup(),
                            ),
                          ),
                          const SizedBox(width: 12),
                          KendaIconButton(
                            icon: Icons.arrow_forward_rounded,
                            size: 56,
                            backgroundColor: KendaColors.inverseSurface,
                            iconColor: KendaColors.inverseOnSurface,
                            tooltip: 'Look up PIN',
                            onPressed: _loading ? null : _lookup,
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 8,
                        children: ['M5Y-3N8', 'L7O-6R5'].map((pin) {
                          return ActionChip(
                            backgroundColor: KendaColors.surfaceContainer,
                            side: const BorderSide(
                                color: KendaColors.outlineVariant),
                            label: Text(
                              'demo #$pin',
                              style: KendaTypography.monoMd(
                                KendaColors.onSurfaceVariant,
                              ),
                            ),
                            onPressed: () {
                              _pinController.text = pin;
                              _lookup();
                            },
                          );
                        }).toList(),
                      ),
                      if (_errorText != null) ...[
                        const SizedBox(height: 16),
                        Text(
                          _errorText!,
                          style: KendaTypography.labelLg(KendaColors.error),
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
                                emoji: _preview!.avatarEmoji,
                              ),
                              const SizedBox(height: 10),
                              Text(
                                _preview!.displayName,
                                style: KendaTypography.headlineMd(),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'PIN: ${_preview!.pin}',
                                style: KendaTypography.monoMd(
                                  KendaColors.onSurfaceVariant,
                                ),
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
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  KendaPinBadge(pin: user.pin),
                  const SizedBox(width: 10),
                  KendaPillButton(
                    key: const Key('add_pin_scan_qr_btn'),
                    label: 'scan',
                    height: 38,
                    fullWidth: false,
                    variant: KendaButtonVariant.dark,
                    leading: const Icon(
                      Icons.qr_code_scanner_rounded,
                      size: 16,
                      color: KendaColors.onSurface,
                    ),
                    onPressed: () => showKendaQrSheet(
                      context,
                      myPin: user.pin,
                      displayName: user.displayName,
                      startInScanner: true,
                      onScannedPin: (scannedPin) async {
                        try {
                          await context
                              .read<FriendsProvider>()
                              .sendFriendRequest(scannedPin);
                        } catch (_) {}
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              KendaPillButton(
                label: 'Invite your people',
                variant: KendaButtonVariant.dark,
                trailing: const Icon(Icons.share_rounded,
                    color: Colors.white, size: 18),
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
