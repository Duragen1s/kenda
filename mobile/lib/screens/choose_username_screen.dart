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
import '../widgets/kenda_toast.dart';

/// New Stitch Screen 19 — Choose Username (`pick a username`).
class ChooseUsernameScreen extends StatefulWidget {
  const ChooseUsernameScreen({super.key});

  @override
  State<ChooseUsernameScreen> createState() => _ChooseUsernameScreenState();
}

class _ChooseUsernameScreenState extends State<ChooseUsernameScreen> {
  final _controller = TextEditingController();
  bool _showError = false;
  bool _submitting = false;

  String get _cleaned =>
      _controller.text.toLowerCase().replaceAll(RegExp(r'[^a-z0-9_]'), '');

  bool get _isValid => _cleaned.length >= 3;

  @override
  void initState() {
    super.initState();
    final settings = context.read<SettingsProvider>();
    if (settings.username.isNotEmpty) {
      _controller.text = settings.username;
    }
  }

  @override
  void dispose() {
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
    setState(() {
      if (_isValid) _showError = false;
    });
  }

  Future<void> _continue() async {
    if (!_isValid) {
      setState(() => _showError = true);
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
      if (auth.user != null) {
        await auth.updateProfile(displayName: username);
      }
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
                      backgroundColor: Colors.black.withValues(alpha: 0.22),
                      iconColor: KendaColors.onPrimary,
                      tooltip: 'Back',
                      onPressed: () => Navigator.maybePop(context),
                    ),
                    const KendaLogo(size: 48),
                    KendaIconButton(
                      icon: Icons.help_outline_rounded,
                      backgroundColor: Colors.black.withValues(alpha: 0.22),
                      iconColor: KendaColors.onPrimary,
                      tooltip: 'Username rules',
                      onPressed: () => showKendaToast(
                        context,
                        'use at least 3 letters, numbers, or underscores',
                      ),
                    ),
                  ],
                ),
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
                            style: KendaTypography.headlineLgMobile(
                              KendaColors.onPrimary,
                            ),
                            decoration: InputDecoration(
                              counterText: '',
                              hintText: 'ponkra',
                              hintStyle: KendaTypography.headlineLgMobile(
                                KendaColors.onPrimary.withValues(alpha: 0.45),
                              ),
                              filled: false,
                              border: InputBorder.none,
                              enabledBorder: InputBorder.none,
                              focusedBorder: InputBorder.none,
                            ),
                            onChanged: _onChanged,
                            onSubmitted: (_) => _continue(),
                          ),
                          const SizedBox(height: KendaSpacing.sm),
                          if (_isValid)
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
                          else if (_showError)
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
                      color: _isValid
                          ? KendaColors.inverseSurface
                          : Colors.black.withValues(alpha: 0.25),
                      borderRadius: BorderRadius.circular(KendaRadii.full),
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
                              _isValid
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
    );
  }
}
