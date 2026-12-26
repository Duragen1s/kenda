import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qr_flutter/qr_flutter.dart';
import '../theme/kenda_palette.dart';
import '../theme/kenda_theme.dart';
import '../theme/kenda_typography.dart';
import 'kenda_button.dart';
import 'kenda_toast.dart';

/// Real scannable QR Card (`qr_flutter`) + honest manual PIN/handle entry fallback.
Future<void> showKendaQrSheet(
  BuildContext context, {
  required String myPin,
  required String displayName,
  required Future<void> Function(String pin) onScannedPin,
  bool startInScanner = false,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => _KendaQrSheet(
      myPin: myPin,
      displayName: displayName,
      onScannedPin: onScannedPin,
      startInScanner: startInScanner,
    ),
  );
}

class _KendaQrSheet extends StatefulWidget {
  const _KendaQrSheet({
    required this.myPin,
    required this.displayName,
    required this.onScannedPin,
    required this.startInScanner,
  });

  final String myPin;
  final String displayName;
  final Future<void> Function(String pin) onScannedPin;
  final bool startInScanner;

  @override
  State<_KendaQrSheet> createState() => _KendaQrSheetState();
}

class _KendaQrSheetState extends State<_KendaQrSheet> {
  late bool _manualMode;
  final TextEditingController _pinCtrl = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _manualMode = widget.startInScanner;
  }

  @override
  void dispose() {
    _pinCtrl.dispose();
    super.dispose();
  }

  Future<void> _submitManualPin() async {
    final val = _pinCtrl.text.trim();
    if (val.isEmpty) {
      setState(() => _error = 'enter a friend\'s #pin');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.onScannedPin(val);
      if (mounted) {
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) {
        setState(() => _error = e.toString().replaceFirst('ApiException', '').trim());
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.kenda;
    final qrPayload = 'kenda://add/${widget.myPin}';
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Container(
      margin: const EdgeInsets.only(top: 64),
      padding: EdgeInsets.only(
        left: KendaSpacing.pageMargin,
        right: KendaSpacing.pageMargin,
        top: KendaSpacing.md,
        bottom:
            MediaQuery.of(context).padding.bottom + bottomInset + KendaSpacing.lg,
      ),
      decoration: BoxDecoration(
        color: p.bgSurface,
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(KendaRadii.xl),
        ),
        border: Border(top: BorderSide(color: p.borderSubtle)),
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: p.borderSubtle,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: KendaSpacing.md),
            Row(
              children: [
                KendaIconButton(
                  icon: Icons.close_rounded,
                  backgroundColor: p.bgSurfaceElevated,
                  iconColor: p.textPrimary,
                  tooltip: 'Close',
                  onPressed: () => Navigator.pop(context),
                ),
                Expanded(
                  child: Text(
                    _manualMode ? 'enter friend pin' : 'my qr code',
                    textAlign: TextAlign.center,
                    style: KendaTypography.titleLg(p.textPrimary),
                  ),
                ),
                const SizedBox(width: 44),
              ],
            ),
            const SizedBox(height: KendaSpacing.lg),
            if (!_manualMode) ...[
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(KendaRadii.lg),
                  border: Border.all(color: p.borderSubtle),
                ),
                child: Column(
                  children: [
                    QrImageView(
                      key: const Key('kenda_real_qr'),
                      data: qrPayload,
                      version: QrVersions.auto,
                      size: 196,
                      padding: const EdgeInsets.all(10),
                      backgroundColor: Colors.white,
                      eyeStyle: const QrEyeStyle(
                        eyeShape: QrEyeShape.circle,
                        color: Colors.black,
                      ),
                      dataModuleStyle: const QrDataModuleStyle(
                        dataModuleShape: QrDataModuleShape.circle,
                        color: Colors.black,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      widget.displayName.toLowerCase(),
                      style: KendaTypography.labelLg(Colors.black54),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'PIN: ${widget.myPin}',
                      style: KendaTypography.monoLg(Colors.black)
                          .copyWith(fontSize: 20),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: KendaSpacing.md),
              Text(
                'let a friend scan to add you',
                style: KendaTypography.bodyMd(p.textSecondary),
              ),
              const SizedBox(height: 4),
              Text(
                qrPayload,
                style: KendaTypography.bodySm(p.textSecondary),
              ),
              const SizedBox(height: KendaSpacing.md),
              Row(
                children: [
                  Expanded(
                    child: KendaPillButton(
                      label: 'copy pin',
                      variant: KendaButtonVariant.dark,
                      height: 48,
                      leading: Icon(
                        Icons.content_copy_rounded,
                        size: 18,
                        color: p.textPrimary,
                      ),
                      onPressed: () {
                        Clipboard.setData(ClipboardData(text: widget.myPin));
                        showKendaToast(
                          context,
                          'pin copied!',
                          icon: Icons.check_circle_rounded,
                        );
                      },
                    ),
                  ),
                  const SizedBox(width: KendaSpacing.sm),
                  Expanded(
                    child: KendaPillButton(
                      label: 'add by pin',
                      height: 48,
                      leading: Icon(
                        Icons.dialpad_rounded,
                        size: 18,
                        color: p.inverseFg,
                      ),
                      onPressed: () => setState(() {
                        _manualMode = true;
                        _error = null;
                      }),
                    ),
                  ),
                ],
              ),
            ] else ...[
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: p.bgSurfaceElevated,
                  borderRadius: BorderRadius.circular(KendaRadii.lg),
                  border: Border.all(color: p.borderSubtle),
                ),
                child: Column(
                  children: [
                    Icon(
                      Icons.qr_code_scanner_rounded,
                      size: 40,
                      color: p.textSecondary,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'camera scanner unavailable in this build',
                      textAlign: TextAlign.center,
                      style: KendaTypography.titleMd(p.textPrimary),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'type your friend\'s 6-character #pin below to send a request instantly',
                      textAlign: TextAlign.center,
                      style: KendaTypography.bodySm(p.textSecondary),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: KendaSpacing.md),
              TextField(
                key: const Key('qr_manual_pin_input'),
                controller: _pinCtrl,
                textCapitalization: TextCapitalization.characters,
                textAlign: TextAlign.center,
                style: KendaTypography.monoLg(p.textPrimary),
                decoration: const InputDecoration(
                  hintText: 'M5Y-3N8',
                ),
                onSubmitted: (_) => _submitManualPin(),
              ),
              if (_error != null) ...[
                const SizedBox(height: 8),
                Text(
                  _error!,
                  style: KendaTypography.bodySm(p.danger),
                ),
              ],
              const SizedBox(height: KendaSpacing.md),
              KendaPillButton(
                label: 'send request',
                loading: _busy,
                onPressed: _submitManualPin,
              ),
              const SizedBox(height: KendaSpacing.sm),
              TextButton.icon(
                onPressed: () => setState(() => _manualMode = false),
                icon: Icon(Icons.qr_code_2_rounded, color: p.textSecondary),
                label: Text(
                  'show my qr code',
                  style: KendaTypography.labelMd(p.textSecondary),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
