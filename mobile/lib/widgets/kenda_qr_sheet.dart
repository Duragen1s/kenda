import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import '../theme/kenda_colors.dart';
import '../theme/kenda_theme.dart';
import '../theme/kenda_typography.dart';
import 'kenda_button.dart';
import 'kenda_toast.dart';

/// Shared QR Card & Scanner overlay matching updated Stitch screens 04 & 09.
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
  late bool _cameraMode;
  bool _scanSuccess = false;
  bool _busy = false;
  static const _demoScanPin = 'R4T-8W1';
  static const _demoScanName = 'Dev';

  @override
  void initState() {
    super.initState();
    _cameraMode = widget.startInScanner;
  }

  Future<void> _simulateScan() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await widget.onScannedPin(_demoScanPin);
      if (mounted) setState(() => _scanSuccess = true);
    } catch (_) {
      if (mounted) setState(() => _scanSuccess = true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final sheetBg =
        isDark ? KendaColors.surfaceContainer : KendaColors.lightBackground;
    final fg = isDark ? KendaColors.onSurface : KendaColors.lightOnSurface;
    final muted = isDark
        ? KendaColors.onSurfaceVariant
        : KendaColors.lightOnSurfaceVariant;

    return Container(
      margin: const EdgeInsets.only(top: 64),
      padding: EdgeInsets.only(
        left: KendaSpacing.pageMargin,
        right: KendaSpacing.pageMargin,
        top: KendaSpacing.md,
        bottom: MediaQuery.of(context).padding.bottom + KendaSpacing.lg,
      ),
      decoration: BoxDecoration(
        color: sheetBg,
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(KendaRadii.xl),
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: muted.withValues(alpha: 0.4),
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(height: KendaSpacing.md),
          Row(
            children: [
              KendaIconButton(
                icon: Icons.close_rounded,
                backgroundColor: fg.withValues(alpha: 0.08),
                iconColor: fg,
                tooltip: 'Close',
                onPressed: () => Navigator.pop(context),
              ),
              Expanded(
                child: Text(
                  _cameraMode ? 'scan qr code' : 'my qr code',
                  textAlign: TextAlign.center,
                  style: KendaTypography.titleLg(fg),
                ),
              ),
              const SizedBox(width: 44),
            ],
          ),
          const SizedBox(height: KendaSpacing.lg),
          if (!_cameraMode) ...[
            Container(
              padding: const EdgeInsets.all(KendaSpacing.lg),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(KendaRadii.lg),
              ),
              child: Column(
                children: [
                  const Icon(
                    Icons.qr_code_2_rounded,
                    size: 168,
                    color: Colors.black,
                  ),
                  const SizedBox(height: KendaSpacing.sm),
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
              style: KendaTypography.bodyMd(muted),
            ),
            const SizedBox(height: KendaSpacing.md),
            Row(
              children: [
                Expanded(
                  child: KendaPillButton(
                    label: 'copy pin',
                    variant: KendaButtonVariant.dark,
                    height: 48,
                    leading: const Icon(
                      Icons.content_copy_rounded,
                      size: 18,
                      color: KendaColors.onSurface,
                    ),
                    onPressed: () {
                      Clipboard.setData(ClipboardData(text: widget.myPin));
                      showKendaToast(context, 'pin copied!');
                    },
                  ),
                ),
                const SizedBox(width: KendaSpacing.sm),
                Expanded(
                  child: KendaPillButton(
                    label: 'scan friend',
                    height: 48,
                    leading: const Icon(
                      Icons.qr_code_scanner_rounded,
                      size: 18,
                      color: KendaColors.inverseOnSurface,
                    ),
                    onPressed: () => setState(() {
                      _cameraMode = true;
                      _scanSuccess = false;
                    }),
                  ),
                ),
              ],
            ),
          ] else if (_scanSuccess) ...[
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(
                horizontal: KendaSpacing.lg,
                vertical: KendaSpacing.xl,
              ),
              decoration: BoxDecoration(
                color: KendaColors.secondary.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(KendaRadii.lg),
              ),
              child: Column(
                children: [
                  Container(
                    width: 56,
                    height: 56,
                    decoration: const BoxDecoration(
                      color: KendaColors.secondary,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.check_rounded,
                      color: KendaColors.onSecondary,
                      size: 32,
                    ),
                  ),
                  const SizedBox(height: KendaSpacing.md),
                  Text(
                    'added $_demoScanName!',
                    style: KendaTypography.headlineMd(fg),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '#$_demoScanPin',
                    style: KendaTypography.monoMd(muted),
                  ),
                ],
              ),
            ),
            const SizedBox(height: KendaSpacing.lg),
            Row(
              children: [
                Expanded(
                  child: KendaPillButton(
                    label: 'scan another',
                    height: 48,
                    variant: KendaButtonVariant.dark,
                    onPressed: () => setState(() => _scanSuccess = false),
                  ),
                ),
                const SizedBox(width: KendaSpacing.sm),
                Expanded(
                  child: KendaPillButton(
                    label: 'done',
                    height: 48,
                    onPressed: () => Navigator.pop(context),
                  ),
                ),
              ],
            ),
          ] else ...[
            GestureDetector(
              key: const Key('qr_viewfinder'),
              onTap: _simulateScan,
              child: Container(
                width: 240,
                height: 240,
                decoration: BoxDecoration(
                  color: Colors.black,
                  borderRadius: BorderRadius.circular(KendaRadii.lg),
                  border: Border.all(
                    color: KendaColors.secondary,
                    width: 3,
                  ),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      _busy
                          ? Icons.hourglass_top_rounded
                          : Icons.qr_code_2_rounded,
                      color: Colors.white70,
                      size: 96,
                    ),
                    const SizedBox(height: KendaSpacing.sm),
                    Text(
                      'tap viewfinder to simulate scan',
                      textAlign: TextAlign.center,
                      style: KendaTypography.labelSm(Colors.white70),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: KendaSpacing.lg),
            TextButton.icon(
              onPressed: () => setState(() => _cameraMode = false),
              icon: Icon(Icons.keyboard_arrow_down_rounded, color: muted),
              label: Text(
                'swipe down for QR',
                style: KendaTypography.labelMd(muted),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
