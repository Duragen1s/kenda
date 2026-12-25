import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../config/routes.dart';
import '../services/api_client.dart';
import '../state/auth_provider.dart';
import '../state/friends_provider.dart';
import '../theme/kenda_colors.dart';
import '../theme/kenda_theme.dart';
import '../theme/kenda_typography.dart';
import '../widgets/kenda_button.dart';
import '../widgets/kenda_toast.dart';

/// Screen 13 — Enter Age gate (`<13` blocked, `13–17` teen mode notice, `18+` adult proceed).
class EnterAgeScreen extends StatefulWidget {
  const EnterAgeScreen({super.key});

  @override
  State<EnterAgeScreen> createState() => _EnterAgeScreenState();
}

class _EnterAgeScreenState extends State<EnterAgeScreen> {
  final _ageController = TextEditingController();
  String? _errorText;
  bool _submitting = false;

  int? get _parsedAge => int.tryParse(_ageController.text.trim());

  @override
  void dispose() {
    _ageController.dispose();
    super.dispose();
  }

  Future<void> _continue() async {
    final age = _parsedAge;
    if (age == null) {
      setState(() => _errorText = 'please enter your age');
      return;
    }
    setState(() {
      _submitting = true;
      _errorText = null;
    });
    try {
      final auth = context.read<AuthProvider>();
      final friends = context.read<FriendsProvider>();
      final updated = await auth.submitAge(age);
      if (!mounted) return;
      if (updated.isTeenMode) {
        showKendaToast(context, 'teen mode enabled (13–17)');
      }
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
    } on ApiException catch (e) {
      if (mounted) {
        setState(() => _errorText = e.message);
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final age = _parsedAge;
    final showTeenBanner = age != null && age >= 13 && age <= 17;

    return Scaffold(
      backgroundColor: KendaColors.primary,
      body: SafeArea(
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
                  KendaIconButton(
                    icon: Icons.help_outline_rounded,
                    backgroundColor: Colors.black.withValues(alpha: 0.22),
                    iconColor: KendaColors.onPrimary,
                    tooltip: 'Age rules',
                    onPressed: () {
                      showKendaToast(
                        context,
                        'ages 13–17 use teen mode; under 13 blocked',
                      );
                    },
                  ),
                ],
              ),
              Expanded(
                child: SingleChildScrollView(
                  child: Column(
                    children: [
                      const SizedBox(height: 52),
                      Text(
                        'enter your age',
                        style: KendaTypography.displayLgMobile(
                          KendaColors.onPrimary,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        'you must be at least 13 to use kenda',
                        textAlign: TextAlign.center,
                        style: KendaTypography.bodyLg(
                          KendaColors.onPrimary.withValues(alpha: 0.9),
                        ),
                      ),
                      const SizedBox(height: 36),
                      SizedBox(
                        width: 140,
                        child: TextField(
                          controller: _ageController,
                          keyboardType: TextInputType.number,
                          textAlign: TextAlign.center,
                          cursorColor: KendaColors.onPrimary,
                          inputFormatters: [
                            FilteringTextInputFormatter.digitsOnly,
                            LengthLimitingTextInputFormatter(3),
                          ],
                          style: KendaTypography.displayLg(
                            KendaColors.onPrimary,
                          ).copyWith(fontSize: 48),
                          decoration: InputDecoration(
                            hintText: '20',
                            hintStyle: KendaTypography.displayLg(
                              KendaColors.onPrimary.withValues(alpha: 0.4),
                            ).copyWith(fontSize: 48),
                            filled: true,
                            fillColor: Colors.black.withValues(alpha: 0.22),
                            contentPadding:
                                const EdgeInsets.symmetric(vertical: 16),
                            border: OutlineInputBorder(
                              borderRadius:
                                  BorderRadius.circular(KendaRadii.lg),
                              borderSide: BorderSide.none,
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius:
                                  BorderRadius.circular(KendaRadii.lg),
                              borderSide: const BorderSide(
                                color: KendaColors.onPrimary,
                                width: 2,
                              ),
                            ),
                          ),
                          onChanged: (_) => setState(() => _errorText = null),
                          onSubmitted: (_) => _continue(),
                        ),
                      ),
                      if (showTeenBanner) ...[
                        const SizedBox(height: 20),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 16, vertical: 10),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.28),
                            borderRadius: BorderRadius.circular(KendaRadii.md),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.shield_rounded,
                                  color: KendaColors.accentYellow, size: 18),
                              const SizedBox(width: 8),
                              Flexible(
                                child: Text(
                                  'teen mode (13–17): extra safety defaults apply',
                                  style: KendaTypography.labelMd(
                                      KendaColors.onPrimary),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                      if (_errorText != null) ...[
                        const SizedBox(height: 20),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 16, vertical: 10),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.45),
                            borderRadius:
                                BorderRadius.circular(KendaRadii.full),
                          ),
                          child: Text(
                            _errorText!,
                            textAlign: TextAlign.center,
                            style:
                                KendaTypography.labelLg(KendaColors.onPrimary),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              KendaPillButton(
                label: 'continue',
                loading: _submitting,
                onPressed: _continue,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
