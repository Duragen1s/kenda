import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'config/routes.dart';
import 'screens/activity_screen.dart';
import 'screens/add_first_friend_screen.dart';
import 'screens/add_friend_pin_screen.dart';
import 'screens/choose_username_screen.dart';
import 'screens/connecting_live_call_screen.dart';
import 'screens/danger_zone_screen.dart';
import 'screens/edit_profile_screen.dart';
import 'screens/email_phone_auth_screen.dart';
import 'screens/enter_age_screen.dart';
import 'screens/friend_options_mute_sheet.dart';
import 'screens/friends_pin_drawer_screen.dart';
import 'screens/incoming_friend_request_screen.dart';
import 'screens/legal_stuff_screen.dart';
import 'screens/locked_screen_activity_screen.dart';
import 'screens/onboarding_welcome_screen.dart';
import 'screens/power_moves_screen.dart';
import 'screens/safety_privacy_screen.dart';
import 'screens/send_feedback_screen.dart';
import 'screens/settings_screen.dart';
import 'screens/sign_in_selection_screen.dart';
import 'screens/verify_otp_screen.dart';
import 'screens/walkie_home_screen.dart';
import 'services/api_client.dart';
import 'services/signaling_service.dart';
import 'services/storage_service.dart';
import 'services/voice_engine.dart';
import 'state/activity_provider.dart';
import 'state/auth_provider.dart';
import 'state/call_provider.dart';
import 'state/friends_provider.dart';
import 'state/settings_provider.dart';
import 'theme/kenda_theme.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  GoogleFonts.config.allowRuntimeFetching = true;
  final storage = StorageService();
  final settings = SettingsProvider(storage: storage);
  await settings.load();
  final api = KendaApiClient(baseUrl: settings.apiBaseUrl);
  final signaling = SignalingService();
  final auth = AuthProvider(api: api, signaling: signaling, storage: storage);
  await auth.restoreSession();

  runApp(
    KendaApp(
      settings: settings,
      api: api,
      signaling: signaling,
      auth: auth,
      storage: storage,
    ),
  );
}

class KendaApp extends StatelessWidget {
  const KendaApp({
    super.key,
    this.settings,
    this.api,
    this.signaling,
    this.auth,
    this.storage,
    this.voiceEngine,
    this.initialRoute = AppRoutes.welcome,
  });

  final SettingsProvider? settings;
  final KendaApiClient? api;
  final SignalingService? signaling;
  final AuthProvider? auth;
  final StorageService? storage;
  final VoiceEngine? voiceEngine;
  final String initialRoute;

  static Map<String, WidgetBuilder> get routes => {
        AppRoutes.welcome: (_) => const OnboardingWelcomeScreen(), // 01
        AppRoutes.addFirstFriend: (_) => const AddFirstFriendScreen(), // 02
        AppRoutes.home: (_) => const WalkieHomeScreen(), // 03
        AppRoutes.friendsDrawer: (_) => const FriendsPinDrawerScreen(), // 04
        AppRoutes.lockedPreview: (_) =>
            const LockedScreenActivityScreen(), // 05
        AppRoutes.settings: (_) => const SettingsScreen(), // 06
        AppRoutes.signIn: (_) => const SignInSelectionScreen(), // 07
        AppRoutes.emailPhoneAuth: (_) => const EmailPhoneAuthScreen(), // 08
        AppRoutes.addFriendPin: (_) => const AddFriendPinScreen(), // 09
        AppRoutes.incomingRequest: (_) =>
            const IncomingFriendRequestScreen(), // 10
        AppRoutes.liveCall: (_) => const ConnectingLiveCallScreen(), // 11
        AppRoutes.friendOptions: (_) => const FriendOptionsMuteSheet(), // 12
        AppRoutes.enterAge: (_) => const EnterAgeScreen(), // 13
        AppRoutes.editProfile: (_) => const EditProfileScreen(), // 14
        AppRoutes.powerMoves: (_) => const PowerMovesScreen(), // 15
        AppRoutes.legalStuff: (_) => const LegalStuffScreen(), // 16
        AppRoutes.sendFeedback: (_) => const SendFeedbackScreen(), // 17
        AppRoutes.dangerZone: (_) => const DangerZoneScreen(), // 18
        AppRoutes.verifyOtp: (_) => const VerifyOtpScreen(), // 19
        AppRoutes.chooseUsername: (_) => const ChooseUsernameScreen(), // 20
        AppRoutes.activity: (_) => const ActivityScreen(), // 21
        AppRoutes.safetyPrivacy: (_) => const SafetyPrivacyScreen(), // 22
      };

  @override
  Widget build(BuildContext context) {
    final resolvedStorage = storage ?? StorageService();
    final resolvedSettings =
        settings ?? SettingsProvider(storage: resolvedStorage);
    final resolvedApi =
        api ?? KendaApiClient(baseUrl: resolvedSettings.apiBaseUrl);
    final resolvedSignaling = signaling ?? SignalingService();
    final resolvedAuth = auth ??
        AuthProvider(
          api: resolvedApi,
          signaling: resolvedSignaling,
          storage: resolvedStorage,
        );

    return MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: resolvedSettings),
        ChangeNotifierProvider.value(value: resolvedAuth),
        ChangeNotifierProvider(
          create: (_) => FriendsProvider(
            api: resolvedApi,
            signaling: resolvedSignaling,
          ),
        ),
        ChangeNotifierProvider(
          create: (_) => CallProvider(
            signaling: resolvedSignaling,
            api: resolvedApi,
            voiceEngine: voiceEngine,
          ),
        ),
        ChangeNotifierProvider(
          create: (_) => ActivityProvider(
            api: resolvedApi,
            signaling: resolvedSignaling,
          ),
        ),
      ],
      child: Consumer<SettingsProvider>(
        builder: (_, settingsState, _) => MaterialApp(
          title: 'kenda',
          debugShowCheckedModeBanner: false,
          theme: KendaTheme.lightWith(settingsState.accentPreset),
          darkTheme: KendaTheme.darkWith(settingsState.accentPreset),
          themeMode: settingsState.themeMode,
          initialRoute: initialRoute,
          routes: routes,
        ),
      ),
    );
  }
}
