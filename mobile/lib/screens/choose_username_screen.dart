import 'dart:async';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../config/routes.dart';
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

/// Stitch Screen 19 — Choose Username (`pick a username`) with live debounced
/// server availability check + suggestions. Keeps `displayName` separate from `@username`.
class ChooseUsernameScreen extends StatefulWidget {
  const ChooseUsernameScreen({super.key});

  @override
  State<ChooseUsernameScreen> createState() => _ChooseUsernameScreenState();
}

class _ChooseUsernameScreenState extends State<ChooseUsernameScreen> {
  final _controller = TextEditingController();
  Timer? _debounce;
  bool _showError = false;
  bool _checking = false;
  bool _submitting = false;
  UsernameCheckResult? _check;

  String get _cleaned =>
      _controller.text.toLowerCase().replaceAll(RegExp(r'[^a-z0-9_]'), '');

  bool get _isSyntaxValid => _cleaned.length >= 3;
  bool get _isReady =>
      _isSyntaxValid && (_check == null || _check!.available);

  @override
  void initState() {
    super.initState();
    final settings = context.read<SettingsProvider>();
    final auth = context.read<AuthProvider>();
    final existing = auth.user?.username ?? settings.username;
    if (existing.isNotEmpty) {
      _controller.text = existing;
      _runCheck(existing);
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _onChanged(String raw) {
    final sanitized = raw.toLowerCase().replaceAll(RegExp(r'[^a-z0-9_]'), '');
    if (sanitized != raw) {
      _controller.value = TextEditingValue(
        text: sanitized,
        selection: TextSelection.collapsed(offset: sanitized.length),
      );
    }
    _debounce?.cancel();
    if (sanitized.length < 3) {
      setState(() {
        _check = null;
        _checking = false;
      });
      return;
    }
    setState(() {
      _showError = false;
      _checking = true;
    });
    _debounce = Timer(const Duration(milliseconds: 280), () {
      _runCheck(sanitized);
    });
  }

  Future<void> _runCheck(String username) async {
    try {
      final auth = context.read<AuthProvider>();
      final res = await auth.checkUsername(username);
      if (!mounted || _cleaned != username) return;
      setState(() {
        _check = res;
        _checking = false;
      });
    } catch (_) {
      if (mounted) {
        setState(() => _checking = false);
      }
    }
  }

  Future<void> _continue() async {
    if (!_isSyntaxValid) {
      setState(() => _showError = true);
      return;
    }
    if (_check != null && !_check!.available) {
      showKendaToast(context, 'that username is taken — try a suggestion');
      return;
    }
    setState(() {
      _submitting = true;
      _showError = false;
    });
    final username = _cleaned;
    final settings = context.read<SettingsProvider>();
    final auth = context.read<AuthProvider>();
    final friends = context.read<FriendsProvider>();
    try {
      await settings.setUsername(username);
      // NEVER overwrite displayName when setting @username!
      await auth.updateProfile(username: username);
      if (!mounted) return;
      if (friends.friends.isEmpty) {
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
    } catch (e) {
      if (mounted) {
        showKendaToast(
          context,
          'could not save username',
          backgroundColor: KendaColors.error,
          textColor: Colors.white,
        );
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final available = _isSyntaxValid &&
        !_checking &&
        (_check == null || _check!.available);
    final taken = _isSyntaxValid &&
        !_checking &&
        _check != null &&
        !_check!.available;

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
                        const KendaLogo(size: 46),
                        KendaPressScale(
                          onTap: () => showKendaToast(
                            context,
                            'use at least 3 letters, numbers, or underscores',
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
                    const KendaStepIndicator(currentStep: 4),
                    Expanded(
                      child: Center(
                        child: SingleChildScrollView(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                'pick a username',
                                textAlign: TextAlign.center,
                                style: KendaTypography.headlineLgMobile(
                                  KendaColors.onPrimary,
                                ),
                              ),
                              const SizedBox(height: KendaSpacing.xs),
                              Text(
                                'this is how friends find you on KENDA',
                                textAlign: TextAlign.center,
                                style: KendaTypography.bodySm(
                                  KendaColors.onPrimary.withValues(alpha: 0.9),
                                ),
                              ),
                              const SizedBox(height: KendaSpacing.lg),
                              TextField(
                                key: const Key('username_input'),
                                controller: _controller,
                                maxLength: 24,
                                textAlign: TextAlign.center,
                                autocorrect: false,
                                enableSuggestions: false,
                                textCapitalization: TextCapitalization.none,
                                cursorColor: KendaColors.onPrimary,
                                inputFormatters: [
                                  LengthLimitingTextInputFormatter(24),
                                ],
                                style: KendaTypography.displayLgMobile(
                                  KendaColors.onPrimary,
                                ).copyWith(fontSize: 34),
                                decoration: InputDecoration(
                                  counterText: '',
                                  hintText: 'ponkra',
                                  hintStyle: KendaTypography.displayLgMobile(
                                    KendaColors.onPrimary
                                        .withValues(alpha: 0.42),
                                  ).copyWith(fontSize: 34),
                                  filled: false,
                                  border: InputBorder.none,
                                  enabledBorder: InputBorder.none,
                                  focusedBorder: InputBorder.none,
                                ),
                                onChanged: _onChanged,
                                onSubmitted: (_) => _continue(),
                              ),
                              const SizedBox(height: KendaSpacing.sm),
                              if (_checking)
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: KendaSpacing.md,
                                    vertical: 5,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.white.withValues(alpha: 0.16),
                                    borderRadius:
                                        BorderRadius.circular(KendaRadii.full),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const SizedBox(
                                        width: 12,
                                        height: 12,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: Colors.white,
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Text(
                                        'checking...',
                                        style: KendaTypography.labelSm(
                                          KendaColors.onPrimary,
                                        ),
                                      ),
                                    ],
                                  ),
                                )
                              else if (available)
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: KendaSpacing.md,
                                    vertical: 5,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.white.withValues(alpha: 0.18),
                                    borderRadius:
                                        BorderRadius.circular(KendaRadii.full),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Container(
                                        width: 8,
                                        height: 8,
                                        decoration: const BoxDecoration(
                                          color: KendaColors.secondary,
                                          shape: BoxShape.circle,
                                        ),
                                      ),
                                      const SizedBox(width: 6),
                                      Text(
                                        'available',
                                        style: KendaTypography.labelSm(
                                          KendaColors.onPrimary,
                                        ),
                                      ),
                                    ],
                                  ),
                                )
                              else if (taken) ...[
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: KendaSpacing.md,
                                    vertical: 5,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.black.withValues(alpha: 0.35),
                                    borderRadius:
                                        BorderRadius.circular(KendaRadii.full),
                                  ),
                                  child: Text(
                                    _check?.reason ?? 'already taken',
                                    style: KendaTypography.labelSm(
                                      KendaColors.onPrimary,
                                    ),
                                  ),
                                ),
                                if (_check!.suggestions.isNotEmpty) ...[
                                  const SizedBox(height: 12),
                                  Wrap(
                                    spacing: 8,
                                    runSpacing: 8,
                                    alignment: WrapAlignment.center,
                                    children: [
                                      for (final s in _check!.suggestions)
                                        GestureDetector(
                                          onTap: () {
                                            _controller.text = s;
                                            _onChanged(s);
                                          },
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 12,
                                              vertical: 6,
                                            ),
                                            decoration: BoxDecoration(
                                              color: Colors.white
                                                  .withValues(alpha: 0.2),
                                              borderRadius:
                                                  BorderRadius.circular(
                                                KendaRadii.full,
                                              ),
                                            ),
                                            child: Text(
                                              '@$s',
                                              style: KendaTypography.labelSm(
                                                Colors.white,
                                              ),
                                            ),
                                          ),
                                        ),
                                    ],
                                  ),
                                ],
                              ] else if (_showError)
                                Text(
                                  'use at least 3 letters, numbers, or underscores',
                                  textAlign: TextAlign.center,
                                  style: KendaTypography.bodySm(
                                    KendaColors.onPrimary,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: KendaSpacing.md),
                    KendaPressScale(
                      onTap: _submitting ? null : _continue,
                      child: Container(
                        key: const Key('username_continue_btn'),
                        width: double.infinity,
                        height: 56,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: _isReady
                              ? KendaColors.inverseSurface
                              : Colors.black.withValues(alpha: 0.25),
                          borderRadius:
                              BorderRadius.circular(KendaRadii.full),
                        ),
                        child: _submitting
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2.5,
                                  color: KendaColors.inverseOnSurface,
                                ),
                              )
                            : Text(
                                'continue',
                                style: KendaTypography.labelLg(
                                  _isReady
                                      ? KendaColors.inverseOnSurface
                                      : KendaColors.onPrimary,
                                ),
                              ),
                      ),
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
