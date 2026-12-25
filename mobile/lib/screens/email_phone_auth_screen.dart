import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../config/routes.dart';
import '../services/api_client.dart';
import '../state/auth_provider.dart';
import '../state/settings_provider.dart';
import '../theme/kenda_colors.dart';
import '../theme/kenda_theme.dart';
import '../theme/kenda_typography.dart';
import '../widgets/kenda_button.dart';
import '../widgets/kenda_press_scale.dart';
import '../widgets/kenda_toast.dart';

/// Screen 08 — Email / Phone Auth with segmented tabs, validation, and country notice modal.
class EmailPhoneAuthScreen extends StatefulWidget {
  const EmailPhoneAuthScreen({super.key});

  @override
  State<EmailPhoneAuthScreen> createState() => _EmailPhoneAuthScreenState();
}

class _EmailPhoneAuthScreenState extends State<EmailPhoneAuthScreen> {
  String _channel = 'email';
  final _controller = TextEditingController();
  String? _errorText;
  bool _submitting = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  String? _validate(String value) {
    final trimmed = value.trim();
    if (_channel == 'email') {
      if (trimmed.isEmpty ||
          !RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(trimmed)) {
        return 'enter a valid email address';
      }
    } else {
      final digits = trimmed.replaceAll(RegExp(r'[^\d]'), '');
      if (digits.length < 10 || digits.length > 15) {
        return 'enter a valid phone number (10–15 digits)';
      }
    }
    return null;
  }

  Future<void> _sendCode() async {
    final err = _validate(_controller.text);
    if (err != null) {
      setState(() => _errorText = err);
      return;
    }
    setState(() {
      _errorText = null;
      _submitting = true;
    });
    try {
      final auth = context.read<AuthProvider>();
      final settings = context.read<SettingsProvider>();
      final res = await auth.requestOtp(
        channel: _channel,
        target: _controller.text.trim(),
        preferDemo: settings.demoMode,
      );
      if (!mounted) return;
      Navigator.pushNamed(
        context,
        AppRoutes.verifyOtp,
        arguments: {
          'channel': res.channel,
          'target': res.target,
          'devOtp': res.devOtp,
        },
      );
    } on ApiException catch (e) {
      if (!mounted) return;
      if (e.code == 'PHONE_SIGNUP_DISABLED') {
        _showCountryModal();
      } else {
        setState(() => _errorText = e.message);
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  void _showCountryModal() {
    showDialog<void>(
      context: context,
      builder: (_) => Dialog(
        backgroundColor: KendaColors.surfaceContainer,
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.public_off_rounded,
                  size: 36, color: KendaColors.accentYellow),
              const SizedBox(height: 12),
              Text(
                'phone sign in is not supported in your country',
                textAlign: TextAlign.center,
                style: KendaTypography.headlineMd(),
              ),
              const SizedBox(height: 8),
              Text(
                'if you previously signed up with your phone number you can log back in',
                textAlign: TextAlign.center,
                style: KendaTypography.bodyMd(KendaColors.onSurfaceVariant),
              ),
              const SizedBox(height: 20),
              Row(
                children: [
                  Expanded(
                    child: KendaPillButton(
                      label: 'cancel',
                      variant: KendaButtonVariant.dark,
                      height: 48,
                      onPressed: () => Navigator.pop(context),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: KendaPillButton(
                      label: 'log in',
                      variant: KendaButtonVariant.primaryWhite,
                      height: 48,
                      onPressed: () {
                        Navigator.pop(context);
                        setState(() => _channel = 'email');
                        _controller.text = 'kunjila@kenda.local';
                      },
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: KendaColors.primary,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: KendaSpacing.pageMargin,
            vertical: KendaSpacing.md,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  KendaIconButton(
                    icon: Icons.chevron_left_rounded,
                    backgroundColor: Colors.black.withValues(alpha: 0.22),
                    iconColor: KendaColors.onPrimary,
                    tooltip: 'Back',
                    onPressed: () => Navigator.maybePop(context),
                  ),
                  KendaIconButton(
                    icon: Icons.help_outline_rounded,
                    backgroundColor: Colors.black.withValues(alpha: 0.22),
                    iconColor: KendaColors.onPrimary,
                    tooltip: 'Country notice',
                    onPressed: _showCountryModal,
                  ),
                ],
              ),
              Expanded(
                child: SingleChildScrollView(
                  child: Column(
                    children: [
                      const SizedBox(height: 36),
                      // Segmented email / phone toggle with active dot
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          _TabPill(
                            label: 'email',
                            active: _channel == 'email',
                            onTap: () => setState(() {
                              _channel = 'email';
                              _errorText = null;
                              _controller.clear();
                            }),
                          ),
                          const SizedBox(width: 24),
                          _TabPill(
                            label: 'phone',
                            active: _channel == 'phone',
                            onTap: () => setState(() {
                              _channel = 'phone';
                              _errorText = null;
                              _controller.clear();
                            }),
                          ),
                        ],
                      ),
                      const SizedBox(height: 28),
                      Text(
                        _channel == 'email'
                            ? 'enter your email'
                            : 'enter your phone',
                        style: KendaTypography.headlineLgMobile(
                          KendaColors.onPrimary,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        _channel == 'email'
                            ? "we'll send a 6-digit code to verify it's you"
                            : 'sms delivery simulated locally in dev/demo mode',
                        textAlign: TextAlign.center,
                        style: KendaTypography.bodyMd(
                          KendaColors.onPrimary.withValues(alpha: 0.88),
                        ),
                      ),
                      const SizedBox(height: 24),
                      TextField(
                        controller: _controller,
                        keyboardType: _channel == 'email'
                            ? TextInputType.emailAddress
                            : TextInputType.phone,
                        style: KendaTypography.titleLg(KendaColors.onPrimary),
                        textAlign: TextAlign.center,
                        cursorColor: KendaColors.onPrimary,
                        decoration: InputDecoration(
                          filled: true,
                          fillColor: Colors.black.withValues(alpha: 0.22),
                          hintText: _channel == 'email'
                              ? 'name@email.com'
                              : '+1 555 234 5678',
                          hintStyle: KendaTypography.titleLg(
                            KendaColors.onPrimary.withValues(alpha: 0.5),
                          ),
                          border: OutlineInputBorder(
                            borderRadius:
                                BorderRadius.circular(KendaRadii.full),
                            borderSide: BorderSide.none,
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius:
                                BorderRadius.circular(KendaRadii.full),
                            borderSide: BorderSide(
                              color:
                                  KendaColors.onPrimary.withValues(alpha: 0.3),
                            ),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius:
                                BorderRadius.circular(KendaRadii.full),
                            borderSide: const BorderSide(
                              color: KendaColors.onPrimary,
                              width: 2,
                            ),
                          ),
                        ),
                        onSubmitted: (_) => _sendCode(),
                      ),
                      if (_errorText != null) ...[
                        const SizedBox(height: 12),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 14, vertical: 8),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.35),
                            borderRadius:
                                BorderRadius.circular(KendaRadii.full),
                          ),
                          child: Text(
                            _errorText!,
                            style:
                                KendaTypography.labelMd(KendaColors.onPrimary),
                          ),
                        ),
                      ],
                      if (_channel == 'phone') ...[
                        const SizedBox(height: 16),
                        KendaPressScale(
                          onTap: _showCountryModal,
                          child: Text(
                            'check country availability ↗',
                            style: KendaTypography.bodySm(
                              KendaColors.onPrimary.withValues(alpha: 0.85),
                            ).copyWith(decoration: TextDecoration.underline),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              KendaPillButton(
                label: 'send code',
                loading: _submitting,
                onPressed: _sendCode,
              ),
              const SizedBox(height: 8),
              Center(
                child: KendaPressScale(
                  onTap: () {
                    setState(() {
                      _channel = 'email';
                      _controller.text = 'kunjila@kenda.local';
                      _errorText = null;
                    });
                    showKendaToast(context, 'filled demo email');
                  },
                  child: Padding(
                    padding: const EdgeInsets.all(8),
                    child: Text(
                      'fill demo email (kunjila@kenda.local)',
                      style: KendaTypography.bodySm(
                        KendaColors.onPrimary.withValues(alpha: 0.8),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TabPill extends StatelessWidget {
  const _TabPill({
    required this.label,
    required this.active,
    required this.onTap,
  });

  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return KendaPressScale(
      onTap: onTap,
      child: Column(
        children: [
          Text(
            label,
            style: KendaTypography.headlineMd(
              active
                  ? KendaColors.onPrimary
                  : KendaColors.onPrimary.withValues(alpha: 0.5),
            ),
          ),
          const SizedBox(height: 6),
          AnimatedContainer(
            duration: KendaMotion.stateChange,
            width: 6,
            height: 6,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: active ? KendaColors.onPrimary : Colors.transparent,
            ),
          ),
        ],
      ),
    );
  }
}
