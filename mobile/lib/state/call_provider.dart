import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import '../config/env.dart';
import '../models/call_state.dart';
import '../models/friend.dart';
import '../services/api_client.dart';
import '../services/signaling_service.dart';
import '../services/voice_engine.dart';

/// Manages Push-to-Talk state, live call lifecycle, waveform/timer updates, and signaling + WebRTC wiring.
class CallProvider extends ChangeNotifier {
  CallProvider({
    required this.signaling,
    this.api,
    VoiceEngine? voiceEngine,
  }) : voiceEngine = voiceEngine ?? WebRtcVoiceEngine() {
    _wireCallbacks();
  }

  final SignalingService signaling;
  final KendaApiClient? api;
  final VoiceEngine voiceEngine;

  StreamSubscription<SignalingEvent>? _sigSub;
  StreamSubscription<SignalingConnectionState>? _connSub;
  Timer? _callTimer;
  Timer? _connectTimer;
  String? _activePttSessionId;
  int _localSeq = 0;
  List<Map<String, dynamic>>? _cachedIceServers;
  List<Map<String, dynamic>>? _activeCallIceServers;
  bool _webrtcStartedForActiveCall = false;

  PttStatus _pttStatus = PttStatus.idle;
  ActiveCallState _call = const ActiveCallState();
  bool _previewMuted = false;
  bool _previewSpeaking = true;
  String? _lastEmojiPing;
  int _emojiPingNonce = 0;

  PttStatus get pttStatus => _pttStatus;
  ActiveCallState get call => _call;
  bool get isHoldingPtt => _pttStatus == PttStatus.speaking;
  bool get previewMuted => _previewMuted;
  bool get previewSpeaking => _previewSpeaking;
  SignalingConnectionState get connectionState => signaling.connectionState;
  String? get lastEmojiPing => _lastEmojiPing;
  int get emojiPingNonce => _emojiPingNonce;

  void _wireCallbacks() {
    voiceEngine.onIceCandidate = (candidate) {
      final callId = _call.callId;
      final peerId = _call.peerId;
      if (callId != null && peerId != null) {
        signaling.sendIceCandidate(
          callId: callId,
          toUserId: peerId,
          candidate: candidate,
        );
      }
    };

    voiceEngine.onLocalDescription = (sdp) {
      final callId = _call.callId;
      final peerId = _call.peerId;
      if (callId == null || peerId == null) return;
      if (sdp['type'] == 'offer') {
        signaling.sendOffer(callId: callId, toUserId: peerId, sdp: sdp);
      } else {
        signaling.sendAnswer(callId: callId, toUserId: peerId, sdp: sdp);
      }
    };

    _sigSub = signaling.events.listen(_onSignalingEvent);
    _connSub = signaling.connectionStateStream.listen((_) => notifyListeners());
  }

  List<Map<String, dynamic>>? _parseIceServers(dynamic raw) {
    if (raw is! List) return null;
    final parsed = raw
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .where((e) => e['urls'] != null)
        .toList();
    return parsed.isEmpty ? null : parsed;
  }

  Future<List<Map<String, dynamic>>> _resolveIceServers([
    dynamic preferredRaw,
  ]) async {
    final preferred = _parseIceServers(preferredRaw);
    if (preferred != null) return preferred;
    if (_activeCallIceServers != null && _activeCallIceServers!.isNotEmpty) {
      return _activeCallIceServers!;
    }
    if (_cachedIceServers != null && _cachedIceServers!.isNotEmpty) {
      return _cachedIceServers!;
    }
    final client = api;
    if (client != null && client.token != null && !client.token!.startsWith('demo-')) {
      try {
        final cfg = await client.getConfig();
        final servers = _parseIceServers(cfg['iceServers']);
        if (servers != null) {
          _cachedIceServers = servers;
          return servers;
        }
      } catch (_) {}
    }
    return KendaEnv.defaultIceServers;
  }

  bool _matchesActiveCall(Map<String, dynamic> payload) {
    final callId = _call.callId;
    final peerId = _call.peerId;
    if (callId == null || peerId == null) return false;
    final eventCallId = payload['callId']?.toString();
    final eventFromUserId = payload['fromUserId']?.toString();
    return eventCallId == callId && eventFromUserId == peerId;
  }

  Future<void> startPtt(KendaFriend friend, {required bool isMuted}) async {
    if (isMuted) {
      _pttStatus = PttStatus.mutedBlocked;
      notifyListeners();
      return;
    }
    try {
      HapticFeedback.mediumImpact();
    } catch (_) {}
    _pttStatus = PttStatus.speaking;
    if (!signaling.isConnected) {
      _activePttSessionId = 'ptt-local-${++_localSeq}';
    } else {
      _activePttSessionId = null;
    }
    notifyListeners();
    await voiceEngine.startTransmission();
    if (signaling.isConnected) {
      // Let the server assign a CSPRNG sessionId via ack.
      signaling.pttStart(
        toUserId: friend.id,
        ack: (ack) {
          if (ack is Map && ack['ok'] == true && ack['sessionId'] is String) {
            _activePttSessionId = ack['sessionId'] as String;
          }
        },
      );
    }
  }

  Future<void> stopPtt(KendaFriend? friend) async {
    if (_pttStatus == PttStatus.idle) return;
    try {
      HapticFeedback.lightImpact();
    } catch (_) {}
    final sid = _activePttSessionId;
    _activePttSessionId = null;
    _pttStatus = PttStatus.idle;
    notifyListeners();
    await voiceEngine.stopTransmission();
    if (friend != null && sid != null) {
      signaling.pttStop(toUserId: friend.id, sessionId: sid);
    }
  }

  void sendEmojiPing(KendaFriend friend, String emoji) {
    try {
      HapticFeedback.lightImpact();
    } catch (_) {}
    _lastEmojiPing = emoji;
    _emojiPingNonce++;
    if (signaling.isConnected) {
      signaling.sendEmojiPing(toUserId: friend.id, emoji: emoji);
    }
    notifyListeners();
  }

  Future<void> startLiveCall(
    KendaFriend friend, {
    bool startInConnecting = true,
  }) async {
    _cancelTimers();
    _webrtcStartedForActiveCall = false;
    _activeCallIceServers = null;

    final isLiveSignaling = signaling.isConnected;
    final initialCallId =
        isLiveSignaling ? null : 'call-local-${++_localSeq}';

    _call = ActiveCallState(
      callId: initialCallId,
      peerId: friend.id,
      peerName: friend.displayName,
      peerPin: friend.pin,
      peerAvatarUrl: friend.avatarUrl,
      phase: isLiveSignaling
          ? CallPhase.connecting
          : (startInConnecting ? CallPhase.connecting : CallPhase.live),
      isIncoming: false,
      micMuted: false,
      speakerOn: true,
      elapsed: Duration.zero,
    );
    notifyListeners();

    if (isLiveSignaling) {
      // Wait for callee's call:accept before starting WebRTC offer negotiation,
      // because the callee drops webrtc:offer while ringing.
      signaling.callInvite(
        toUserId: friend.id,
        ack: (ack) {
          if (_call.peerId != friend.id || _call.isIncoming) return;
          if (ack is! Map || ack['ok'] != true) {
            _call = _call.copyWith(
              phase: CallPhase.ended,
              statusNote: 'unable to place call',
            );
            notifyListeners();
            return;
          }
          final serverCallId = ack['callId']?.toString();
          if (serverCallId != null && serverCallId.isNotEmpty) {
            _call = _call.copyWith(callId: serverCallId);
          }
          final inviteIce = _parseIceServers(ack['iceServers']);
          if (inviteIce != null) {
            _activeCallIceServers = inviteIce;
          }
          if (ack['muted'] == true || ack['delivered'] == false) {
            _call = _call.copyWith(
              statusNote: 'friend is on do not disturb',
            );
          }
          notifyListeners();
        },
      );
      return;
    }

    // Offline / demo fallback path
    final iceServers = await _resolveIceServers();
    _webrtcStartedForActiveCall = true;
    await voiceEngine.startCall(iceServers: iceServers);

    if (startInConnecting) {
      _connectTimer = Timer(const Duration(milliseconds: 1800), () {
        if (_call.phase == CallPhase.connecting && !_call.isIncoming) {
          _call = _call.copyWith(phase: CallPhase.live);
          _startElapsedTimer();
          notifyListeners();
        }
      });
    } else {
      _startElapsedTimer();
    }
  }

  /// Accepts an incoming ringing call and activates WebRTC audio only after user consent.
  Future<void> acceptIncomingCall() async {
    final callId = _call.callId;
    final peerId = _call.peerId;
    if (!_call.isIncoming ||
        _call.phase != CallPhase.ringing ||
        callId == null ||
        peerId == null) {
      return;
    }
    _cancelTimers();
    _call = _call.copyWith(
      phase: CallPhase.live,
      isIncoming: false,
      micMuted: false,
      speakerOn: true,
      elapsed: Duration.zero,
      clearNote: true,
    );
    _startElapsedTimer();
    notifyListeners();

    signaling.callAccept(callId: callId, toUserId: peerId);
    final iceServers = await _resolveIceServers();
    _webrtcStartedForActiveCall = true;
    await voiceEngine.startCall(iceServers: iceServers, createOffer: false);
  }

  /// Declines an incoming ringing call without ever activating the microphone.
  Future<void> declineIncomingCall() async {
    final callId = _call.callId;
    final peerId = _call.peerId;
    _cancelTimers();
    if (callId != null && peerId != null) {
      signaling.callDecline(callId: callId, toUserId: peerId);
    }
    _activeCallIceServers = null;
    _webrtcStartedForActiveCall = false;
    _call = _call.copyWith(
      phase: CallPhase.ended,
      isIncoming: false,
      isReplying: false,
    );
    notifyListeners();
    await voiceEngine.endCall();
  }

  void setCallPhase(CallPhase phase) {
    _connectTimer?.cancel();
    _call = _call.copyWith(phase: phase);
    if (phase == CallPhase.live) {
      _startElapsedTimer();
    } else {
      _callTimer?.cancel();
    }
    notifyListeners();
  }

  Future<void> toggleMicMute() async {
    final next = !_call.micMuted;
    _call = _call.copyWith(micMuted: next);
    notifyListeners();
    await voiceEngine.setMicMuted(next);
  }

  Future<void> toggleSpeaker() async {
    final next = !_call.speakerOn;
    _call = _call.copyWith(speakerOn: next);
    notifyListeners();
    await voiceEngine.setSpeakerOn(next);
  }

  Future<void> setReplying(bool replying) async {
    _call = _call.copyWith(isReplying: replying);
    notifyListeners();
    if (replying) {
      await voiceEngine.startTransmission();
    } else {
      await voiceEngine.stopTransmission();
    }
  }

  Future<void> ghostCall() async {
    final callId = _call.callId;
    final peerId = _call.peerId;
    _cancelTimers();
    if (callId != null && peerId != null) {
      signaling.callGhost(callId: callId, toUserId: peerId);
    }
    _activeCallIceServers = null;
    _webrtcStartedForActiveCall = false;
    _call = _call.copyWith(
      phase: CallPhase.ghosted,
      isIncoming: false,
      isReplying: false,
    );
    notifyListeners();
    await voiceEngine.endCall();
  }

  Future<void> endCall() async {
    final callId = _call.callId;
    final peerId = _call.peerId;
    _cancelTimers();
    if (callId != null && peerId != null) {
      signaling.callEnd(callId: callId, toUserId: peerId);
    }
    _activeCallIceServers = null;
    _webrtcStartedForActiveCall = false;
    _call = _call.copyWith(
      phase: CallPhase.ended,
      isIncoming: false,
      isReplying: false,
    );
    notifyListeners();
    await voiceEngine.endCall();
  }

  void togglePreviewMute() {
    _previewMuted = !_previewMuted;
    notifyListeners();
  }

  void setPreviewSpeaking(bool speaking) {
    _previewSpeaking = speaking;
    notifyListeners();
  }

  void _startElapsedTimer() {
    _callTimer?.cancel();
    _callTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (_call.phase == CallPhase.live) {
        _call = _call.copyWith(
          elapsed: _call.elapsed + const Duration(seconds: 1),
        );
        notifyListeners();
      }
    });
  }

  void _onSignalingEvent(SignalingEvent event) {
    switch (event.name) {
      case 'ptt:start':
        _pttStatus = PttStatus.receiving;
        notifyListeners();
      case 'ptt:stop':
        if (_pttStatus == PttStatus.receiving) {
          _pttStatus = PttStatus.idle;
          notifyListeners();
        }
      case 'ping:emoji':
        final emoji = (event.payload['emoji'] ?? '👋').toString();
        _lastEmojiPing = emoji;
        _emojiPingNonce++;
        notifyListeners();
      case 'call:invite':
        final callId = event.payload['callId']?.toString();
        final fromUserId = event.payload['fromUserId']?.toString();
        if (callId == null ||
            callId.isEmpty ||
            fromUserId == null ||
            fromUserId.isEmpty) {
          return;
        }
        final busy = _call.phase == CallPhase.ringing ||
            _call.phase == CallPhase.connecting ||
            _call.phase == CallPhase.live;
        if (busy) {
          signaling.callDecline(callId: callId, toUserId: fromUserId);
          return;
        }
        _cancelTimers();
        _webrtcStartedForActiveCall = false;
        _activeCallIceServers = _parseIceServers(event.payload['iceServers']);
        // Never activate the microphone on invite; wait for explicit acceptIncomingCall().
        _call = ActiveCallState(
          callId: callId,
          peerId: fromUserId,
          peerName: (event.payload['fromDisplayName'] ?? 'friend').toString(),
          peerAvatarUrl: event.payload['fromAvatarUrl'] as String?,
          phase: CallPhase.ringing,
          isIncoming: true,
          micMuted: false,
          speakerOn: true,
          elapsed: Duration.zero,
        );
        notifyListeners();
      case 'call:accept':
        if (!_matchesActiveCall(event.payload)) return;
        if (_call.phase == CallPhase.connecting && !_call.isIncoming) {
          final serverIce = _parseIceServers(event.payload['iceServers']);
          if (serverIce != null) {
            _activeCallIceServers = serverIce;
          }
          setCallPhase(CallPhase.live);
          unawaited(_startOutgoingWebRtcAfterAccept(_call.callId, serverIce));
        }
      case 'call:end' || 'call:decline' || 'call:ghost':
        if (!_matchesActiveCall(event.payload)) return;
        _cancelTimers();
        _activeCallIceServers = null;
        _webrtcStartedForActiveCall = false;
        _call = _call.copyWith(
          phase: CallPhase.ended,
          isIncoming: false,
          isReplying: false,
        );
        voiceEngine.endCall();
        notifyListeners();
      case 'webrtc:offer':
        // Strictly reject unsolicited offers or offers for non-accepted calls to prevent mic activation.
        if (!_matchesActiveCall(event.payload)) return;
        if (_call.phase != CallPhase.live &&
            !(_call.phase == CallPhase.connecting && !_call.isIncoming)) {
          return;
        }
        final sdp = event.payload['sdp'];
        if (sdp is Map<String, dynamic>) {
          voiceEngine.handleRemoteOffer(sdp);
        }
      case 'webrtc:answer':
        if (!_matchesActiveCall(event.payload)) return;
        if (_call.phase != CallPhase.live && _call.phase != CallPhase.connecting) {
          return;
        }
        final sdp = event.payload['sdp'];
        if (sdp is Map<String, dynamic>) {
          voiceEngine.handleRemoteAnswer(sdp);
        }
      case 'webrtc:ice':
        if (!_matchesActiveCall(event.payload)) return;
        if (_call.phase != CallPhase.live && _call.phase != CallPhase.connecting) {
          return;
        }
        final candidate = event.payload['candidate'];
        if (candidate is Map<String, dynamic>) {
          voiceEngine.addIceCandidate(candidate);
        }
    }
  }

  Future<void> _startOutgoingWebRtcAfterAccept(
    String? callId,
    List<Map<String, dynamic>>? acceptIceServers,
  ) async {
    if (_webrtcStartedForActiveCall) return;
    final iceServers = await _resolveIceServers(acceptIceServers);
    if (_call.callId != callId ||
        _call.phase != CallPhase.live ||
        _call.isIncoming ||
        _webrtcStartedForActiveCall) {
      return;
    }
    _webrtcStartedForActiveCall = true;
    await voiceEngine.startCall(iceServers: iceServers, createOffer: true);
  }

  void _cancelTimers() {
    _callTimer?.cancel();
    _connectTimer?.cancel();
  }

  @override
  void dispose() {
    _cancelTimers();
    _sigSub?.cancel();
    _connSub?.cancel();
    voiceEngine.dispose();
    super.dispose();
  }
}
