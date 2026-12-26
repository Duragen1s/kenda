import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../config/routes.dart';
import '../models/user.dart';
import '../services/api_client.dart';
import '../state/auth_provider.dart';
import '../state/friends_provider.dart';
import '../state/settings_provider.dart';
import '../theme/kenda_colors.dart';
import '../theme/kenda_palette.dart';
import '../theme/kenda_theme.dart';
import '../theme/kenda_typography.dart';
import '../widgets/kenda_button.dart';
import '../widgets/kenda_logo.dart';
import '../widgets/kenda_press_scale.dart';
import '../widgets/kenda_toast.dart';

/// Screen 07 — Sign-In Selection matching Google Stitch:
/// Pure red gradient, circled `?` top-right, centered white `KendaLogo` ONLY,
/// white pills (`Sign in with Apple`, `Sign in with Google`), dark-red translucent
/// `use phone or email`, and bottom centered white `×` close icon.
class SignInSelectionScreen extends StatefulWidget {
  const SignInSelectionScreen({super.key});

  @override
  State<SignInSelectionScreen> createState() => _SignInSelectionScreenState();
}

class _SignInSelectionScreenState extends State<SignInSelectionScreen> {
  bool _busy = false;

  Future<void> _handleDemoProvider(String provider) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final auth = context.read<AuthProvider>();
      final settings = context.read<SettingsProvider>();
      final friends = context.read<FriendsProvider>();
      final user = await auth.signInDemoOAuth(
        provider: provider,
        preferDemo: settings.demoMode,
      );
      await friends.refresh(
        preferDemo: settings.demoMode || auth.isDemoActive,
      );
      if (!mounted) return;
      showKendaToast(context, 'signed in (demo mode)');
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
      if (mounted) {
        final p = context.kenda;
        showKendaToast(
          context,
          e.message,
          backgroundColor: p.bgSurface,
          textColor: p.textPrimary,
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _showHelpSheet() {
    final p = context.kenda;
    showModalBottomSheet<void>(
      context: context,
      builder: (_) => Padding(
        padding: const EdgeInsets.fromLTRB(24, 24, 24, 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'need help signing in?',
              style: KendaTypography.headlineMd(p.textPrimary),
            ),
            const SizedBox(height: 8),
            Text(
              'Apple and Google buttons use local dev/demo sign-in with no paid developer keys required. you can also use email or phone OTP flow.',
              style: KendaTypography.bodyMd(p.textSecondary),
            ),
            const SizedBox(height: 20),
            KendaPillButton(
              label: 'got it',
              variant: KendaButtonVariant.primaryWhite,
              onPressed: () => Navigator.pop(context),
            ),
          ],
        ),
      ),
    );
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
                  vertical: KendaSpacing.md,
                ),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        KendaPressScale(
                          onTap: _showHelpSheet,
                          semanticLabel: 'Help',
                          child: Container(
                            width: 38,
                            height: 38,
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
                    const Spacer(flex: 2),
                    // Stitch Screen 07: ONLY centered white KendaLogo (no text below)
                    const KendaLogo(size: 112),
                    const Spacer(flex: 3),
                    KendaPillButton(
                      label: 'Sign in with Apple',
                      loading: _busy,
                      leading: const Icon(
                        Icons.apple_rounded,
                        color: Colors.black,
                        size: 22,
                      ),
                      onPressed: () => _handleDemoProvider('apple'),
                    ),
                    const SizedBox(height: 12),
                    KendaPillButton(
                      label: 'Sign in with Google',
                      loading: _busy,
                      leading: const Icon(
                        Icons.g_mobiledata_rounded,
                        color: Colors.black,
                        size: 28,
                      ),
                      onPressed: () => _handleDemoProvider('google'),
                    ),
                    const SizedBox(height: 12),
                    KendaPressScale(
                      onTap: () => Navigator.pushNamed(
                        context,
                        AppRoutes.emailPhoneAuth,
                      ),
                      child: Container(
                        width: double.infinity,
                        height: 56,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.22),
                          borderRadius: BorderRadius.circular(KendaRadii.full),
                        ),
                        child: Text(
                          'use phone or email',
                          style: KendaTypography.titleLg(KendaColors.onPrimary),
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),
                    KendaPressScale(
                      onTap: () => Navigator.maybePop(context),
                      semanticLabel: 'Close',
                      child: const Padding(
                        padding: EdgeInsets.all(10),
                        child: Icon(
                          Icons.close_rounded,
                          color: KendaColors.onPrimary,
                          size: 28,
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
