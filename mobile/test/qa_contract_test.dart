import 'dart:async';
import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kenda_mobile/config/env.dart';
import 'package:kenda_mobile/models/call_state.dart';
import 'package:kenda_mobile/models/friend.dart';
import 'package:kenda_mobile/models/user.dart';
import 'package:kenda_mobile/services/api_client.dart';
import 'package:kenda_mobile/services/signaling_service.dart';
import 'package:kenda_mobile/services/storage_service.dart';
import 'package:kenda_mobile/services/voice_engine.dart';
import 'package:kenda_mobile/state/auth_provider.dart';
import 'package:kenda_mobile/state/call_provider.dart';
import 'package:kenda_mobile/state/friends_provider.dart';
import 'package:kenda_mobile/state/settings_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeSignalingService extends SignalingService {
  final StreamController<SignalingEvent> _ctrl =
      StreamController<SignalingEvent>.broadcast();

  bool connected = false;
  int connectCalls = 0;
  String? lastConnectUrl;
  final List<Map<String, dynamic>> sentAccepts = [];
  final List<Map<String, dynamic>> sentDeclines = [];
  final List<Map<String, dynamic>> sentInvites = [];
  final List<Map<String, dynamic>> sentOffers = [];
  void Function(dynamic)? lastInviteAck;

  @override
  Stream<SignalingEvent> get events => _ctrl.stream;

  @override
  bool get isConnected => connected;

  @override
  void connect({required String baseUrl, required String token}) {
    connectCalls++;
    lastConnectUrl = baseUrl;
    connected = true;
  }

  @override
  void disconnect() {
    connected = false;
  }

  @override
  void callInvite({
    required String toUserId,
    String? callId,
    void Function(dynamic)? ack,
  }) {
    sentInvites.add({'toUserId': toUserId, 'callId': callId});
    lastInviteAck = ack;
  }

  @override
  void callAccept({required String callId, required String toUserId}) {
    sentAccepts.add({'callId': callId, 'toUserId': toUserId});
  }

  @override
  void callDecline({required String callId, required String toUserId}) {
    sentDeclines.add({'callId': callId, 'toUserId': toUserId});
  }

  @override
  void sendOffer({
    required String callId,
    required String toUserId,
    required Map<String, dynamic> sdp,
  }) {
    sentOffers.add({'callId': callId, 'toUserId': toUserId, 'sdp': sdp});
  }

  void emitEvent(String name, Map<String, dynamic> payload) {
    _ctrl.add(SignalingEvent(name, payload));
  }

  @override
  void dispose() {
    _ctrl.close();
  }
}

class _SpyVoiceEngine extends DemoVoiceEngine {
  int startCallCount = 0;
  int handleOfferCount = 0;
  List<Map<String, dynamic>>? lastIceServers;
  bool? lastCreateOffer;

  @override
  Future<void> startCall({
    required List<Map<String, dynamic>> iceServers,
    bool createOffer = true,
  }) async {
    startCallCount++;
    lastIceServers = iceServers;
    lastCreateOffer = createOffer;
    await super.startCall(iceServers: iceServers, createOffer: createOffer);
    if (createOffer) {
      onLocalDescription?.call({'type': 'offer', 'sdp': 'v=0\r\nmock-offer'});
    }
  }

  @override
  Future<void> handleRemoteOffer(Map<String, dynamic> sdp) async {
    handleOfferCount++;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('defaultApiBaseUrl uses port 4000', () {
    expect(KendaEnv.defaultApiBaseUrl, endsWith(':4000'));
  });

  test('updateProfile omits avatarUrl on name-only edit and maps avatarColor/avatarPreset',
      () async {
    final capturedBodies = <Map<String, dynamic>>[];
    final mockClient = MockClient((req) async {
      capturedBodies.add(jsonDecode(req.body) as Map<String, dynamic>);
      return http.Response(jsonEncode({'user': {'id': 'u1', 'pin': 'AAA-111', 'displayName': 'Maya'}}), 200);
    });

    final api = KendaApiClient(baseUrl: 'http://127.0.0.1:4000', httpClient: mockClient);
    await api.updateProfile(displayName: 'Maya');
    expect(capturedBodies.last.containsKey('avatarUrl'), isFalse);
    expect(capturedBodies.last['displayName'], 'Maya');

    await api.updateProfile(
      displayName: 'Maya',
      avatarColor: '#0A84FF',
      avatarPreset: '🚀',
    );
    expect(capturedBodies.last.containsKey('avatarUrl'), isFalse);
    expect(capturedBodies.last['avatarColor'], '#0A84FF');
    expect(capturedBodies.last['avatarPreset'], '🚀');

    await api.updateProfile(clearAvatarUrl: true);
    expect(capturedBodies.last.containsKey('avatarUrl'), isTrue);
    expect(capturedBodies.last['avatarUrl'], isNull);
  });

  test('KendaUser and KendaFriend read and serialize avatarColor and avatarPreset',
      () {
    final userFromServer = KendaUser.fromJson({
      'id': 'u1',
      'pin': 'K9X-4M2',
      'displayName': 'Kunjila',
      'avatarColor': '#7C3AED',
      'avatarPreset': '⚡',
    });
    expect(userFromServer.avatarColorHex, '#7C3AED');
    expect(userFromServer.avatarEmoji, '⚡');
    final userJson = userFromServer.toJson();
    expect(userJson['avatarColor'], '#7C3AED');
    expect(userJson['avatarPreset'], '⚡');

    final userLegacy = KendaUser.fromJson({
      'id': 'u2',
      'pin': 'B2B-2B2',
      'displayName': 'Legacy',
      'avatarColorHex': '#D80000',
      'avatarEmoji': '🎧',
    });
    expect(userLegacy.avatarColorHex, '#D80000');
    expect(userLegacy.avatarEmoji, '🎧');

    final friend = KendaFriend.fromJson({
      'id': 'f1',
      'pin': 'D4V-9Q1',
      'displayName': 'Devi',
      'avatarColor': '#D80000',
      'avatarPreset': '🎧',
    });
    expect(friend.avatarColorHex, '#D80000');
    expect(friend.avatarEmoji, '🎧');
    expect(friend.toJson()['avatarColor'], '#D80000');
    expect(friend.toJson()['avatarPreset'], '🎧');
  });

  test('demo OAuth with real server token connects Socket.IO as live session',
      () async {
    final prefs = await SharedPreferences.getInstance();
    final mockClient = MockClient((req) async {
      if (req.url.path == '/api/auth/oauth') {
        return http.Response(
          jsonEncode({
            'token': 'srv-token-abc',
            'demoMode': true,
            'user': {
              'id': 'srv-u1',
              'pin': 'K9X-4M2',
              'displayName': 'Kunjila',
              'authProvider': 'demo_google',
              'isDemo': true,
            },
          }),
          200,
        );
      }
      return http.Response('{}', 404);
    });

    final sig = _FakeSignalingService();
    final auth = AuthProvider(
      api: KendaApiClient(baseUrl: 'http://127.0.0.1:4000', httpClient: mockClient),
      signaling: sig,
      storage: StorageService(prefs),
    );

    await auth.signInDemoOAuth(provider: 'google', preferDemo: false);
    expect(auth.isDemoActive, isFalse);
    expect(auth.isDemoOauthSession, isTrue);
    expect(sig.connectCalls, 1);
    expect(sig.connected, isTrue);

    auth.reconnectSignaling('http://10.0.2.2:4000');
    expect(sig.connectCalls, 2);
    expect(sig.lastConnectUrl, 'http://10.0.2.2:4000');

    sig.dispose();
  });

  test('CallProvider handles incoming call:invite and ignores unsolicited webrtc:offer',
      () async {
    final sig = _FakeSignalingService();
    final engine = _SpyVoiceEngine();
    final call = CallProvider(signaling: sig, voiceEngine: engine);

    // 1. Unsolicited offer while idle is ignored completely
    sig.emitEvent('webrtc:offer', {
      'callId': 'evil-call',
      'fromUserId': 'mallory',
      'sdp': {'type': 'offer', 'sdp': 'v=0...'},
    });
    await Future<void>.delayed(Duration.zero);
    expect(engine.handleOfferCount, 0);
    expect(engine.startCallCount, 0);
    expect(engine.inCall, isFalse);

    // 2. Incoming call:invite rings WITHOUT activating microphone
    final turnServers = [
      {'urls': 'turn:turn.example.com:3478', 'username': 'u', 'credential': 'p'},
    ];
    sig.emitEvent('call:invite', {
      'callId': 'call-123',
      'fromUserId': 'peer-devi',
      'fromDisplayName': 'Devi',
      'iceServers': turnServers,
    });
    await Future<void>.delayed(Duration.zero);
    expect(call.call.phase, CallPhase.ringing);
    expect(call.call.isIncoming, isTrue);
    expect(call.call.callId, 'call-123');
    expect(call.call.peerId, 'peer-devi');
    expect(engine.startCallCount, 0);
    expect(engine.inCall, isFalse);

    // 3. Offer arriving before user accepts is still rejected
    sig.emitEvent('webrtc:offer', {
      'callId': 'call-123',
      'fromUserId': 'peer-devi',
      'sdp': {'type': 'offer', 'sdp': 'v=0...'},
    });
    await Future<void>.delayed(Duration.zero);
    expect(engine.handleOfferCount, 0);

    // 4. Accepting uses server iceServers and createOffer: false
    await call.acceptIncomingCall();
    expect(call.call.phase, CallPhase.live);
    expect(call.call.isIncoming, isFalse);
    expect(sig.sentAccepts.length, 1);
    expect(engine.startCallCount, 1);
    expect(engine.lastCreateOffer, isFalse);
    expect(engine.lastIceServers, turnServers);

    // 5. Offer with mismatched callId is ignored; matching offer is processed
    sig.emitEvent('webrtc:offer', {
      'callId': 'wrong-call',
      'fromUserId': 'peer-devi',
      'sdp': {'type': 'offer', 'sdp': 'v=0...'},
    });
    await Future<void>.delayed(Duration.zero);
    expect(engine.handleOfferCount, 0);

    sig.emitEvent('webrtc:offer', {
      'callId': 'call-123',
      'fromUserId': 'peer-devi',
      'sdp': {'type': 'offer', 'sdp': 'v=0...'},
    });
    await Future<void>.delayed(Duration.zero);
    expect(engine.handleOfferCount, 1);

    // 6. Declining a new incoming call sends call:decline and does not start mic
    await call.endCall();
    sig.emitEvent('call:invite', {
      'callId': 'call-456',
      'fromUserId': 'peer-devi',
      'fromDisplayName': 'Devi',
    });
    await Future<void>.delayed(Duration.zero);
    await call.declineIncomingCall();
    expect(sig.sentDeclines.last['callId'], 'call-456');
    expect(engine.startCallCount, 1);

    call.dispose();
    sig.dispose();
  });

  test('CallProvider defers outgoing webrtc:offer until matching call:accept',
      () async {
    final sig = _FakeSignalingService()..connected = true;
    final engine = _SpyVoiceEngine();
    final call = CallProvider(signaling: sig, voiceEngine: engine);
    final peer = const KendaFriend(
      id: 'peer-devi',
      pin: 'D4V-9Q1',
      displayName: 'Devi',
    );
    final inviteIceServers = [
      {'urls': 'stun:invite.example.com:3478'},
    ];
    final acceptIceServers = [
      {
        'urls': 'turn:accept.example.com:3478',
        'username': 'u',
        'credential': 'p',
      },
    ];

    // Even with startInConnecting: false, live signaling waits for call:accept.
    await call.startLiveCall(peer, startInConnecting: false);
    expect(sig.sentInvites.length, 1);
    expect(sig.sentInvites.single['toUserId'], 'peer-devi');
    expect(call.call.phase, CallPhase.connecting);
    expect(engine.startCallCount, 0);
    expect(sig.sentOffers, isEmpty);

    // Server ack assigns callId and invite iceServers without starting WebRTC.
    sig.lastInviteAck?.call({
      'ok': true,
      'callId': 'srv-call-1',
      'delivered': true,
      'iceServers': inviteIceServers,
    });
    await Future<void>.delayed(Duration.zero);
    expect(call.call.callId, 'srv-call-1');
    expect(call.call.phase, CallPhase.connecting);
    expect(engine.startCallCount, 0);
    expect(sig.sentOffers, isEmpty);

    // Mismatched call:accept (wrong callId or fromUserId) must be ignored.
    sig.emitEvent('call:accept', {
      'callId': 'wrong-call',
      'fromUserId': 'peer-devi',
      'iceServers': acceptIceServers,
    });
    sig.emitEvent('call:accept', {
      'callId': 'srv-call-1',
      'fromUserId': 'wrong-peer',
      'iceServers': acceptIceServers,
    });
    await Future<void>.delayed(Duration.zero);
    expect(call.call.phase, CallPhase.connecting);
    expect(engine.startCallCount, 0);
    expect(sig.sentOffers, isEmpty);

    // Matching call:accept transitions to live and emits offer with accept ICE.
    sig.emitEvent('call:accept', {
      'callId': 'srv-call-1',
      'fromUserId': 'peer-devi',
      'iceServers': acceptIceServers,
    });
    await Future<void>.delayed(Duration.zero);
    expect(call.call.phase, CallPhase.live);
    expect(engine.startCallCount, 1);
    expect(engine.lastCreateOffer, isTrue);
    expect(engine.lastIceServers, acceptIceServers);
    expect(sig.sentOffers.length, 1);
    expect(sig.sentOffers.single['callId'], 'srv-call-1');
    expect(sig.sentOffers.single['toUserId'], 'peer-devi');

    // Duplicate call:accept does not emit a second offer.
    sig.emitEvent('call:accept', {
      'callId': 'srv-call-1',
      'fromUserId': 'peer-devi',
      'iceServers': acceptIceServers,
    });
    await Future<void>.delayed(Duration.zero);
    expect(engine.startCallCount, 1);
    expect(sig.sentOffers.length, 1);

    // If a new call's call:accept omits iceServers, invite ack ICE is reused.
    await call.endCall();
    await call.startLiveCall(peer);
    sig.lastInviteAck?.call({
      'ok': true,
      'callId': 'srv-call-2',
      'delivered': true,
      'iceServers': inviteIceServers,
    });
    await Future<void>.delayed(Duration.zero);
    sig.emitEvent('call:accept', {
      'callId': 'srv-call-2',
      'fromUserId': 'peer-devi',
    });
    await Future<void>.delayed(Duration.zero);
    expect(call.call.phase, CallPhase.live);
    expect(engine.startCallCount, 2);
    expect(engine.lastCreateOffer, isTrue);
    expect(engine.lastIceServers, inviteIceServers);

    call.dispose();
    sig.dispose();
  });

  test('FriendsProvider applies mute:updated signaling events', () async {
    final sig = _FakeSignalingService();
    final friends = FriendsProvider(
      api: KendaApiClient(baseUrl: 'http://127.0.0.1:4000'),
      signaling: sig,
    );
    final deviId = friends.friends.first.id;

    sig.emitEvent('mute:updated', {
      'scope': 'friend',
      'friendId': deviId,
      'active': true,
      'expiresAt': DateTime.now().add(const Duration(minutes: 30)).toIso8601String(),
    });
    await Future<void>.delayed(Duration.zero);
    expect(friends.findById(deviId)!.isEffectivelyMuted, isTrue);

    sig.emitEvent('mute:updated', {
      'scope': 'global',
      'friendId': null,
      'active': true,
      'expiresAt': null,
    });
    await Future<void>.delayed(Duration.zero);
    expect(friends.globalMute.isCurrentlyActive, isTrue);

    sig.emitEvent('mute:updated', {
      'scope': 'global',
      'friendId': null,
      'active': false,
      'expiresAt': null,
    });
    await Future<void>.delayed(Duration.zero);
    expect(friends.globalMute.isCurrentlyActive, isFalse);

    friends.dispose();
    sig.dispose();
  });

  test('SettingsProvider.validateApiBaseUrl rejects invalid schemes and missing host',
      () {
    expect(SettingsProvider.validateApiBaseUrl(''), isNull);
    expect(SettingsProvider.validateApiBaseUrl('http://10.0.2.2:4000'), isNull);
    expect(SettingsProvider.validateApiBaseUrl('https://kenda.example.com'), isNull);
    expect(SettingsProvider.validateApiBaseUrl('ftp://example.com'), isNotNull);
    expect(SettingsProvider.validateApiBaseUrl('not-a-url'), isNotNull);
  });
}
