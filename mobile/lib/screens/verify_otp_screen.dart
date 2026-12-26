import 'dart:async';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../config/routes.dart';
import '../models/user.dart';
import '../services/api_client.dart';
import '../state/auth_provider.dart';
import '../state/friends_provider.dart';
import '../state/settings_provider.dart';
import '../theme/kenda_colors.dart';
import '../theme/kenda_theme.dart';
import '../theme/kenda_typography.dart';
import '../widgets/kenda_button.dart';
import '../widgets/kenda_logo.dart';
import '../widgets/kenda_press_scale.dart';
import '../widgets/kenda_step_indicator.dart';
import '../widgets/kenda_toast.dart';

/// Screen 19 — Verify 6-digit OTP code with auto-advance boxes, 60s resend timer, and devOtp hint.
class VerifyOtpScreen extends StatefulWidget {
  const VerifyOtpScreen({super.key});

  @override
  State<VerifyOtpScreen> createState() => _VerifyOtpScreenState();
}

class _VerifyOtpScreenState extends State<VerifyOtpScreen> {
  final List<TextEditingController> _digits =
      List.generate(6, (_) => TextEditingController());
  final List<FocusNode> _nodes = List.generate(6, (_) => FocusNode());
  Timer? _resendTimer;
  int _cooldown = 60;
  bool _verifying = false;
  String? _errorText;

  @override
  void initState() {
    super.initState();
    _startCooldown();
  }

  void _startCooldown() {
    _resendTimer?.cancel();
    setState(() => _cooldown = 60);
    _resendTimer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      if (_cooldown <= 1) {
        t.cancel();
        setState(() => _cooldown = 0);
      } else {
        setState(() => _cooldown -= 1);
      }
    });
  }

  String get _code => _digits.map((c) => c.text).join();

  void _fillCode(String code) {
    for (int i = 0; i < 6 && i < code.length; i++) {
      _digits[i].text = code[i];
    }
    setState(() => _errorText = null);
  }

  Future<void> _verify() async {
    final code = _code.trim();
    if (code.length != 6) {
      setState(() => _errorText = 'enter all 6 digits');
      return;
    }
    setState(() {
      _verifying = true;
      _errorText = null;
    });
    try {
      final auth = context.read<AuthProvider>();
      final settings = context.read<SettingsProvider>();
      final friends = context.read<FriendsProvider>();
      final user = await auth.verifyOtp(
        code: code,
        preferDemo: settings.demoMode,
      );
      await friends.refresh(
        preferDemo: settings.demoMode || auth.isDemoActive,
      );
      if (!mounted) return;
      if (user.age == null || user.ageTier == AgeTier.unverified) {
        Navigator.pushNamed(context, AppRoutes.enterAge);
      } else if (friends.friends.isEmpty) {
        Navigator.pushNamedAndRemoveUntil(
          context,
          AppRoutes.addFirstFriend,
          (_) => false,
        );
      } else {
        Navigator.pushNamedAndRemoveUntil(
          context,
          AppRoutes.home,
          (_) => false,
        );
      }
    } on ApiException catch (e) {
      if (mounted) setState(() => _errorText = e.message);
    } finally {
      if (mounted) setState(() => _verifying = false);
    }
  }

  Future<void> _resend() async {
    if (_cooldown > 0) return;
    final auth = context.read<AuthProvider>();
    final settings = context.read<SettingsProvider>();
    await auth.requestOtp(
      channel: auth.pendingChannel,
      target: auth.pendingTarget.isEmpty
          ? 'name@email.com'
          : auth.pendingTarget,
      preferDemo: settings.demoMode,
    );
    if (!mounted) return;
    _startCooldown();
    showKendaToast(context, 'new code sent!');
  }

  @override
  void dispose() {
    _resendTimer?.cancel();
    for (final c in _digits) {
      c.dispose();
    }
    for (final n in _nodes) {
      n.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final args = ModalRoute.of(context)?.settings.arguments;
    final argMap = args is Map ? args : const {};
    final target = (argMap['target']?.toString().isNotEmpty == true)
        ? argMap['target'].toString()
        : (auth.pendingTarget.isNotEmpty
            ? auth.pendingTarget
            : 'name@email.com');
    final devOtp = argMap['devOtp']?.toString() ?? auth.pendingDevOtp;

    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              KendaColors.primary,
              KendaColors.primary,
              KendaColors.primaryContainer,
            ],
          ),
        ),
        child: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: KendaSpacing.pageMargin,
                  vertical: KendaSpacing.md,
                ),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        KendaIconButton(
                          icon: Icons.chevron_left_rounded,
                          backgroundColor: Colors.transparent,
                          iconColor: KendaColors.onPrimary,
                          iconSize: 28,
                          tooltip: 'Back',
                          onPressed: () => Navigator.maybePop(context),
                        ),
                        const KendaLogo(size: 44),
                        KendaPressScale(
                          onTap: () => showKendaToast(
                            context,
                            'check your inbox or dev hint',
                          ),
                          child: Container(
                            width: 36,
                            height: 36,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: KendaColors.onPrimary,
                                width: 2,
                              ),
                            ),
                            child: Center(
                              child: Text(
                                '?',
                                style: KendaTypography.titleMd(
                                  KendaColors.onPrimary,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    const KendaStepIndicator(currentStep: 2),
                    Expanded(
                      child: Center(
                        child: SingleChildScrollView(
                          child: Column(
                            children: [
                              Text(
                                'verify code sent',
                                style: KendaTypography.headlineLgMobile(
                                  KendaColors.onPrimary,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                'enter the 6-digit code sent to $target',
                                textAlign: TextAlign.center,
                                style: KendaTypography.bodyMd(
                                  KendaColors.onPrimary.withValues(alpha: 0.9),
                                ),
                              ),
                              const SizedBox(height: 28),
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: List.generate(6, (i) {
                                  return SizedBox(
                                    width: 48,
                                    height: 58,
                                    child: TextField(
                                      controller: _digits[i],
                                      focusNode: _nodes[i],
                                      textAlign: TextAlign.center,
                                      keyboardType: TextInputType.number,
                                      cursorColor: KendaColors.onPrimary,
                                      style: KendaTypography.monoLg(
                                        KendaColors.onPrimary,
                                      ),
                                      inputFormatters: [
                                        FilteringTextInputFormatter.digitsOnly,
                                        LengthLimitingTextInputFormatter(1),
                                      ],
                                      decoration: InputDecoration(
                                        contentPadding: EdgeInsets.zero,
                                        filled: true,
                                        fillColor: Colors.black
                                            .withValues(alpha: 0.25),
                                        border: OutlineInputBorder(
                                          borderRadius: BorderRadius.circular(
                                              KendaRadii.base),
                                          borderSide: BorderSide.none,
                                        ),
                                        focusedBorder: OutlineInputBorder(
                                          borderRadius: BorderRadius.circular(
                                              KendaRadii.base),
                                          borderSide: const BorderSide(
                                            color: KendaColors.onPrimary,
                                            width: 2,
                                          ),
                                        ),
                                      ),
                                      onChanged: (v) {
                                        if (v.isNotEmpty && i < 5) {
                                          _nodes[i + 1].requestFocus();
                                        } else if (v.isEmpty && i > 0) {
                                          _nodes[i - 1].requestFocus();
                                        }
                                        if (_errorText != null) {
                                          setState(() => _errorText = null);
                                        }
                                      },
                                    ),
                                  );
                                }),
                              ),
                              if (devOtp != null && devOtp.isNotEmpty) ...[
                                const SizedBox(height: 18),
                                KendaPressScale(
                                  onTap: () => _fillCode(devOtp),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 14, vertical: 8),
                                    decoration: BoxDecoration(
                                      color:
                                          Colors.black.withValues(alpha: 0.28),
                                      borderRadius: BorderRadius.circular(
                                          KendaRadii.full),
                                    ),
                                    child: Text(
                                      'dev code: $devOtp (tap to fill)',
                                      style: KendaTypography.monoMd(
                                        KendaColors.accentYellow,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                              if (_errorText != null) ...[
                                const SizedBox(height: 14),
                                Text(
                                  _errorText!,
                                  style: KendaTypography.labelLg(
                                    KendaColors.onPrimary,
                                  ),
                                ),
                              ],
                              const SizedBox(height: 24),
                              KendaPressScale(
                                onTap: _cooldown == 0 ? _resend : null,
                                child: Text(
                                  _cooldown > 0
                                      ? 'resend code (${_cooldown}s)'
                                      : 'resend code',
                                  style: KendaTypography.labelLg(
                                    _cooldown == 0
                                        ? KendaColors.onPrimary
                                        : KendaColors.onPrimary
                                            .withValues(alpha: 0.65),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    KendaPillButton(
                      label: 'verify',
                      loading: _verifying,
                      onPressed: _verify,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
