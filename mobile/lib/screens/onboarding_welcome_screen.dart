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

/// Screen 01 — Onboarding & Sign-In Welcome (solid vibrant red `#D80000`).
class OnboardingWelcomeScreen extends StatefulWidget {
  const OnboardingWelcomeScreen({super.key});

  @override
  State<OnboardingWelcomeScreen> createState() =>
      _OnboardingWelcomeScreenState();
}

class _OnboardingWelcomeScreenState extends State<OnboardingWelcomeScreen> {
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
      backgroundColor: KendaColors.primary,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: KendaSpacing.pageMargin,
            vertical: KendaSpacing.xl,
          ),
          child: Column(
            children: [
              const SizedBox(height: 24),
              const Spacer(),
              // Signature chunky white lightning bolt + brand wordmark
              const KendaLogo(size: 148),
              const SizedBox(height: 16),
              Text(
                'kenda',
                style: KendaTypography.displayLg(KendaColors.onPrimary).copyWith(
                  fontSize: 44,
                  letterSpacing: -1.0,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'live walkie-talkie voice with your people',
                textAlign: TextAlign.center,
                style: KendaTypography.bodyMd(
                  KendaColors.onPrimary.withValues(alpha: 0.9),
                ),
              ),
              const Spacer(),
              KendaPillButton(
                label: "let's go!",
                variant: KendaButtonVariant.primaryWhite,
                onPressed: () {
                  Navigator.pushNamed(context, AppRoutes.signIn);
                },
              ),
              const SizedBox(height: 16),
              KendaPressScale(
                onTap: () {
                  Navigator.pushNamed(context, AppRoutes.legalStuff);
                },
                child: Column(
                  children: [
                    Text(
                      'by continuing you agree to our',
                      style: KendaTypography.bodySm(
                        KendaColors.onPrimary.withValues(alpha: 0.9),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'terms & privacy ↗',
                      style: KendaTypography.bodySm(KendaColors.onPrimary)
                          .copyWith(
                        fontWeight: FontWeight.w700,
                        decoration: TextDecoration.underline,
                        decorationColor:
                            KendaColors.onPrimary.withValues(alpha: 0.7),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
