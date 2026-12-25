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
import '../widgets/kenda_toast.dart';

/// Screen 07 — Sign-In Selection (Apple / Google / TikTok demo-labeled + phone/email).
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
      await friends.refresh(preferDemo: settings.demoMode || auth.isDemoActive);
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
        showKendaToast(
          context,
          e.message,
          backgroundColor: KendaColors.surfaceContainer,
          textColor: KendaColors.onSurface,
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _showHelpSheet() {
    showModalBottomSheet<void>(
      context: context,
      builder: (_) => Padding(
        padding: const EdgeInsets.fromLTRB(24, 24, 24, 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('need help signing in?', style: KendaTypography.headlineMd()),
            const SizedBox(height: 8),
            Text(
              'Apple, Google, and TikTok buttons use local dev/demo sign-in with no paid developer keys required. you can also test email or phone OTP flow.',
              style: KendaTypography.bodyMd(KendaColors.onSurfaceVariant),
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
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  KendaIconButton(
                    icon: Icons.help_outline_rounded,
                    backgroundColor: Colors.black.withValues(alpha: 0.22),
                    iconColor: KendaColors.onPrimary,
                    tooltip: 'Help',
                    onPressed: _showHelpSheet,
                  ),
                ],
              ),
              Expanded(
                child: SingleChildScrollView(
                  child: Column(
                    children: [
                      const SizedBox(height: 24),
                      const KendaLogo(size: 108),
                      const SizedBox(height: 12),
                      Text(
                        'KENDA',
                        style: KendaTypography.displayLg(KendaColors.onPrimary)
                            .copyWith(letterSpacing: 1.0),
                      ),
                      const SizedBox(height: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 5),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.25),
                          borderRadius: BorderRadius.circular(KendaRadii.full),
                        ),
                        child: Text(
                          'social buttons run in local demo mode',
                          style: KendaTypography.labelSm(KendaColors.onPrimary),
                        ),
                      ),
                      const SizedBox(height: 36),
                      KendaPillButton(
                        label: 'Sign in with Apple',
                        loading: _busy,
                        leading: const Icon(Icons.apple_rounded,
                            color: Colors.black, size: 22),
                        onPressed: () => _handleDemoProvider('apple'),
                      ),
                      const SizedBox(height: 12),
                      KendaPillButton(
                        label: 'Sign in with Google',
                        loading: _busy,
                        leading: const Icon(Icons.g_mobiledata_rounded,
                            color: Colors.black, size: 28),
                        onPressed: () => _handleDemoProvider('google'),
                      ),
                      const SizedBox(height: 12),
                      KendaPillButton(
                        label: 'Sign in with TikTok',
                        loading: _busy,
                        leading: const Icon(Icons.music_note_rounded,
                            color: Colors.black, size: 20),
                        onPressed: () => _handleDemoProvider('tiktok'),
                      ),
                      const SizedBox(height: 18),
                      KendaPillButton(
                        label: 'use phone or email',
                        variant: KendaButtonVariant.ghost,
                        onPressed: () {
                          Navigator.pushNamed(
                              context, AppRoutes.emailPhoneAuth);
                        },
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              KendaPressScale(
                onTap: () => Navigator.maybePop(context),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Text(
                    'close',
                    style: KendaTypography.labelLg(
                      KendaColors.onPrimary.withValues(alpha: 0.9),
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
