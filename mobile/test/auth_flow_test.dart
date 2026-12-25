import 'package:flutter_test/flutter_test.dart';
import 'package:kenda_mobile/models/call_state.dart';
import 'package:kenda_mobile/models/demo_seed.dart';
import 'package:kenda_mobile/models/user.dart';
import 'package:kenda_mobile/services/api_client.dart';
import 'package:kenda_mobile/services/signaling_service.dart';
import 'package:kenda_mobile/services/storage_service.dart';
import 'package:kenda_mobile/services/voice_engine.dart';
import 'package:kenda_mobile/state/auth_provider.dart';
import 'package:kenda_mobile/state/call_provider.dart';
import 'package:kenda_mobile/state/friends_provider.dart';
import 'package:kenda_mobile/theme/kenda_colors.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('Design tokens & DemoSeed', () {
    test('canonical KENDA color tokens match DESIGN.md', () {
      expect(KendaColors.primary.toARGB32(), 0xFFD80000);
      expect(KendaColors.primaryBright.toARGB32(), 0xFFFF0000);
      expect(KendaColors.secondary.toARGB32(), 0xFF32D74B);
      expect(KendaColors.tertiary.toARGB32(), 0xFF7C3AED);
      expect(KendaColors.background.toARGB32(), 0xFF000000);
      expect(KendaColors.surfaceContainer.toARGB32(), 0xFF1C1C1E);
      expect(KendaColors.surfaceHigh.toARGB32(), 0xFF2C2C2E);
      expect(KendaColors.surfaceHighest.toARGB32(), 0xFF3A3A3C);
      expect(KendaColors.accentBlue.toARGB32(), 0xFF0A84FF);
      expect(KendaColors.accentYellow.toARGB32(), 0xFFFFD60A);
      expect(KendaColors.error.toARGB32(), 0xFFFF453A);
    });

    test('normalizePin strips symbols, uppercases, and inserts hyphen', () {
      expect(DemoSeed.normalizePin('#m5y3n8'), 'M5Y-3N8');
      expect(DemoSeed.normalizePin('k9x-4m2'), 'K9X-4M2');
      expect(DemoSeed.normalizePin('ab'), 'AB');
    });
  });

  group('AuthProvider demo flows', () {
    late AuthProvider auth;
    late SignalingService signaling;

    setUp(() async {
      final prefs = await SharedPreferences.getInstance();
      signaling = SignalingService();
      auth = AuthProvider(
        api: KendaApiClient(baseUrl: 'http://127.0.0.1:9999'),
        signaling: signaling,
        storage: StorageService(prefs),
      );
    });

    tearDown(() => signaling.dispose());

    test('OTP request & verify flow returns user with demo fallback', () async {
      final req = await auth.requestOtp(
        channel: 'email',
        target: 'kunjila@kenda.local',
        preferDemo: true,
      );
      expect(req.sent, isTrue);
      expect(req.devOtp, isNotNull);

      final user = await auth.verifyOtp(code: req.devOtp!, preferDemo: true);
      expect(auth.isAuthenticated, isTrue);
      expect(user.email, 'kunjila@kenda.local');
      expect(user.ageTier, AgeTier.unverified);
    });

    test('age gate blocks <13, enables teen mode 13-17, adult 18+', () async {
      await expectLater(
        auth.submitAge(12),
        throwsA(
          isA<ApiException>()
              .having((e) => e.code, 'code', 'AGE_RESTRICTED')
              .having((e) => e.message, 'message',
                  'sorry, you must be 13 or older to continue'),
        ),
      );

      final teen = await auth.submitAge(16);
      expect(teen.ageTier, AgeTier.teen);
      expect(teen.isTeenMode, isTrue);

      final adult = await auth.submitAge(22);
      expect(adult.ageTier, AgeTier.adult);
      expect(adult.isTeenMode, isFalse);
    });

    test('updateProfile, submitFeedback, and logout work in demo mode',
        () async {
      await auth.signInDemoOAuth(provider: 'google', preferDemo: true);
      final updated = await auth.updateProfile(
        displayName: 'Kunjila Pro',
        avatarColorHex: '#0A84FF',
        avatarEmoji: '🚀',
      );
      expect(updated.displayName, 'Kunjila Pro');
      expect(updated.avatarEmoji, '🚀');

      final sent = await auth.submitFeedback(
        topic: 'audio quality',
        message: 'crystal clear!',
        includeDiagnostics: true,
      );
      expect(sent, isTrue);

      await auth.logout();
      expect(auth.isAuthenticated, isFalse);
    });
  });

  group('FriendsProvider demo flows', () {
    late FriendsProvider friends;
    late SignalingService signaling;

    setUp(() {
      signaling = SignalingService();
      friends = FriendsProvider(
        api: KendaApiClient(baseUrl: 'http://127.0.0.1:9999'),
        signaling: signaling,
      );
    });

    tearDown(() => signaling.dispose());

    test('PIN lookup finds Maya and sends request', () async {
      final res = await friends.lookupByPin('#m5y3n8');
      expect(res.displayName, 'Maya');
      expect(res.relationship, 'none');

      final req = await friends.sendFriendRequest('M5Y-3N8');
      expect(req.displayName, 'Maya');
      expect(friends.outgoingRequests.length, 1);
    });

    test('accept and decline incoming requests update counts', () async {
      expect(friends.pendingRequestCount, 1);
      final req = friends.incomingRequests.first;
      final added = await friends.acceptRequest(req.id);
      expect(added.displayName, 'Ponkra');
      expect(friends.pendingRequestCount, 0);
      expect(friends.findById(added.id), isNotNull);

      friends.resetToDemo();
      await friends.declineRequest(friends.incomingRequests.first.id);
      expect(friends.pendingRequestCount, 0);
    });

    test('timed mute, unmute, global mute, and block work properly', () async {
      final devi = friends.friends.first;
      await friends.muteFriend(devi.id, durationMinutes: 60);
      expect(friends.findById(devi.id)!.isEffectivelyMuted, isTrue);

      await friends.unmuteFriend(devi.id);
      expect(friends.findById(devi.id)!.isEffectivelyMuted, isFalse);

      await friends.muteEveryone(durationMinutes: 240);
      expect(friends.globalMute.isCurrentlyActive, isTrue);
      await friends.unmuteEveryone();
      expect(friends.globalMute.isCurrentlyActive, isFalse);

      await friends.blockUser(devi.id);
      expect(friends.isBlocked(devi.id), isTrue);
      expect(friends.findById(devi.id), isNull);
    });
  });

  group('CallProvider with DemoVoiceEngine', () {
    late SignalingService signaling;
    late DemoVoiceEngine engine;
    late CallProvider call;

    setUp(() {
      signaling = SignalingService();
      engine = DemoVoiceEngine();
      call = CallProvider(signaling: signaling, voiceEngine: engine);
    });

    tearDown(() {
      call.dispose();
      signaling.dispose();
    });

    test('PTT blocks when muted and transmits when unmuted', () async {
      final devi = DemoSeed.initialFriends.first;
      await call.startPtt(devi, isMuted: true);
      expect(call.pttStatus, PttStatus.mutedBlocked);
      expect(engine.isTransmitting, isFalse);

      await call.startPtt(devi, isMuted: false);
      expect(call.pttStatus, PttStatus.speaking);
      expect(engine.isTransmitting, isTrue);

      await call.stopPtt(devi);
      expect(call.pttStatus, PttStatus.idle);
      expect(engine.isTransmitting, isFalse);
    });

    test('live call transitions, mute/speaker toggles, and ghost', () async {
      final devi = DemoSeed.initialFriends.first;
      await call.startLiveCall(devi, startInConnecting: false);
      expect(call.call.phase, CallPhase.live);
      expect(engine.inCall, isTrue);

      await call.toggleMicMute();
      expect(call.call.micMuted, isTrue);
      await call.toggleSpeaker();
      expect(call.call.speakerOn, isFalse);

      await call.ghostCall();
      expect(call.call.phase, CallPhase.ghosted);
      expect(engine.inCall, isFalse);
    });
  });
}
