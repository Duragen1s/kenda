import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../config/routes.dart';
import '../state/auth_provider.dart';
import '../theme/kenda_colors.dart';
import '../theme/kenda_theme.dart';
import '../theme/kenda_typography.dart';
import '../widgets/kenda_button.dart';
import '../widgets/kenda_logo.dart';
import '../widgets/kenda_press_scale.dart';

/// Screen 01 — Onboarding Welcome matching Google Stitch pixel-for-pixel:
/// Pure `#D80000 -> #B80000` gradient, ONLY the centered white `KendaLogo`,
/// white `let's go!` pill (translucent when unchecked), checkbox + `terms & privacy ↗`.
class OnboardingWelcomeScreen extends StatefulWidget {
  const OnboardingWelcomeScreen({super.key});

  @override
  State<OnboardingWelcomeScreen> createState() =>
      _OnboardingWelcomeScreenState();
}

class _OnboardingWelcomeScreenState extends State<OnboardingWelcomeScreen> {
  bool _agreed = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final auth = context.read<AuthProvider>();
      if (auth.isAuthenticated) {
        Navigator.pushReplacementNamed(context, AppRoutes.home);
      }
    });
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
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: KendaSpacing.pageMargin,
                  vertical: KendaSpacing.xl,
                ),
                child: Column(
                  children: [
                    const Spacer(flex: 3),
                    // Stitch Screen 01: ONLY the centered white K logo (no text below!)
                    const KendaLogo(size: 164),
                    const Spacer(flex: 4),
                    AnimatedOpacity(
                      duration: const Duration(milliseconds: 200),
                      opacity: _agreed ? 1.0 : 0.45,
                      child: KendaPillButton(
                        key: const Key('onboarding_lets_go_btn'),
                        label: "let's go!",
                        variant: KendaButtonVariant.primaryWhite,
                        onPressed: _agreed
                            ? () =>
                                Navigator.pushNamed(context, AppRoutes.signIn)
                            : null,
                      ),
                    ),
                    const SizedBox(height: 18),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        GestureDetector(
                          key: const Key('onboarding_terms_checkbox'),
                          behavior: HitTestBehavior.opaque,
                          onTap: () => setState(() => _agreed = !_agreed),
                          child: Padding(
                            padding: const EdgeInsets.only(
                                right: 10, top: 4, bottom: 4),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 150),
                              width: 22,
                              height: 22,
                              decoration: BoxDecoration(
                                color: _agreed
                                    ? KendaColors.inverseSurface
                                    : Colors.transparent,
                                borderRadius: BorderRadius.circular(7),
                                border: Border.all(
                                  color: KendaColors.onPrimary,
                                  width: 2,
                                ),
                              ),
                              child: _agreed
                                  ? const Icon(
                                      Icons.check_rounded,
                                      size: 16,
                                      color: KendaColors.primary,
                                    )
                                  : null,
                            ),
                          ),
                        ),
                        Flexible(
                          child: Wrap(
                            alignment: WrapAlignment.center,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              GestureDetector(
                                onTap: () =>
                                    setState(() => _agreed = !_agreed),
                                child: Text(
                                  'i agree to the ',
                                  style: KendaTypography.bodySm(
                                    KendaColors.onPrimary,
                                  ),
                                ),
                              ),
                              KendaPressScale(
                                onTap: () => Navigator.pushNamed(
                                  context,
                                  AppRoutes.legalStuff,
                                ),
                                child: Text(
                                  'terms & privacy ↗',
                                  style: KendaTypography.bodySm(
                                    KendaColors.onPrimary,
                                  ).copyWith(
                                    fontWeight: FontWeight.w700,
                                    decoration: TextDecoration.underline,
                                    decorationColor: KendaColors.onPrimary
                                        .withValues(alpha: 0.7),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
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
