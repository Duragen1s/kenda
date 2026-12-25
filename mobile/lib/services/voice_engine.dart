import 'package:flutter/foundation.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import '../config/env.dart';

/// Platform-safe voice engine abstraction for ephemeral P2P WebRTC audio.
/// Audio is never recorded or stored on disk or server.
abstract class VoiceEngine {
  bool get isInitialized;
  bool get isMicMuted;
  bool get isSpeakerOn;
  bool get isDemoFallback;

  void Function(Map<String, dynamic> candidate)? onIceCandidate;
  void Function(Map<String, dynamic> sdp)? onLocalDescription;

  Future<void> initialize();
  Future<void> startTransmission();
  Future<void> stopTransmission();
  Future<void> startCall({
    required List<Map<String, dynamic>> iceServers,
    bool createOffer = true,
  });
  Future<void> handleRemoteOffer(Map<String, dynamic> sdp);
  Future<void> handleRemoteAnswer(Map<String, dynamic> sdp);
  Future<void> addIceCandidate(Map<String, dynamic> candidate);
  Future<void> setMicMuted(bool muted);
  Future<void> setSpeakerOn(bool speakerOn);
  Future<void> endCall();
  Future<void> dispose();
}

/// Real WebRTC engine powered by `flutter_webrtc` with automatic safe fallback
/// when audio hardware or native plugins are unavailable.
class WebRtcVoiceEngine extends VoiceEngine {
  RTCPeerConnection? _pc;
  MediaStream? _localStream;
  bool _initialized = false;
  bool _micMuted = false;
  bool _speakerOn = true;
  bool _fallback = false;

  @override
  bool get isInitialized => _initialized;

  @override
  bool get isMicMuted => _micMuted;

  @override
  bool get isSpeakerOn => _speakerOn;

  @override
  bool get isDemoFallback => _fallback;

  @override
  Future<void> initialize() async {
    if (_initialized) return;
    _initialized = true;
    try {
      await Helper.setSpeakerphoneOn(_speakerOn);
    } catch (_) {
      _fallback = true;
    }
  }

  Future<void> _ensureLocalAudio() async {
    if (_localStream != null || _fallback) return;
    try {
      _localStream = await navigator.mediaDevices.getUserMedia({
        'audio': {
          'echoCancellation': true,
          'noiseSuppression': true,
          'autoGainControl': true,
        },
        'video': false,
      });
      for (final track in _localStream!.getAudioTracks()) {
        track.enabled = !_micMuted;
      }
    } catch (e) {
      if (kDebugMode) {
        debugPrint('KENDA WebRTC mic unavailable, using demo fallback: $e');
      }
      _fallback = true;
    }
  }

  @override
  Future<void> startTransmission() async {
    await initialize();
    await _ensureLocalAudio();
    _micMuted = false;
    final stream = _localStream;
    if (stream != null) {
      for (final track in stream.getAudioTracks()) {
        track.enabled = true;
      }
    }
  }

  @override
  Future<void> stopTransmission() async {
    final stream = _localStream;
    if (stream != null) {
      for (final track in stream.getAudioTracks()) {
        track.enabled = false;
      }
    }
  }

  @override
  Future<void> startCall({
    List<Map<String, dynamic>> iceServers = KendaEnv.defaultIceServers,
    bool createOffer = true,
  }) async {
    await initialize();
    await _ensureLocalAudio();
    if (_fallback) return;
    try {
      final pc = await createPeerConnection({'iceServers': iceServers});
      _pc = pc;
      pc.onIceCandidate = (c) {
        if (c.candidate != null) {
          onIceCandidate?.call({
            'candidate': c.candidate,
            'sdpMid': c.sdpMid,
            'sdpMLineIndex': c.sdpMLineIndex,
          });
        }
      };
      final stream = _localStream;
      if (stream != null) {
        for (final track in stream.getAudioTracks()) {
          await pc.addTrack(track, stream);
        }
      }
      if (createOffer) {
        final offer = await pc.createOffer();
        await pc.setLocalDescription(offer);
        onLocalDescription?.call({'type': offer.type, 'sdp': offer.sdp});
      }
    } catch (e) {
      if (kDebugMode) {
        debugPrint('KENDA WebRTC peer connection fallback: $e');
      }
      _fallback = true;
    }
  }

  @override
  Future<void> handleRemoteOffer(Map<String, dynamic> sdp) async {
    if (_fallback) return;
    try {
      if (_pc == null) {
        await startCall(createOffer: false);
      }
      final pc = _pc;
      if (pc == null) return;
      await pc.setRemoteDescription(
        RTCSessionDescription(sdp['sdp'] as String?, sdp['type'] as String?),
      );
      final answer = await pc.createAnswer();
      await pc.setLocalDescription(answer);
      onLocalDescription?.call({'type': answer.type, 'sdp': answer.sdp});
    } catch (e) {
      if (kDebugMode) {
        debugPrint('KENDA handleRemoteOffer error: $e');
      }
    }
  }

  @override
  Future<void> handleRemoteAnswer(Map<String, dynamic> sdp) async {
    final pc = _pc;
    if (pc == null || _fallback) return;
    try {
      await pc.setRemoteDescription(
        RTCSessionDescription(sdp['sdp'] as String?, sdp['type'] as String?),
      );
    } catch (e) {
      if (kDebugMode) {
        debugPrint('KENDA handleRemoteAnswer error: $e');
      }
    }
  }

  @override
  Future<void> addIceCandidate(Map<String, dynamic> candidate) async {
    final pc = _pc;
    if (pc == null || _fallback) return;
    try {
      await pc.addCandidate(
        RTCIceCandidate(
          candidate['candidate'] as String?,
          candidate['sdpMid'] as String?,
          candidate['sdpMLineIndex'] as int?,
        ),
      );
    } catch (e) {
      if (kDebugMode) {
        debugPrint('KENDA addIceCandidate error: $e');
      }
    }
  }

  @override
  Future<void> setMicMuted(bool muted) async {
    _micMuted = muted;
    final stream = _localStream;
    if (stream != null) {
      for (final track in stream.getAudioTracks()) {
        track.enabled = !muted;
      }
    }
  }

  @override
  Future<void> setSpeakerOn(bool speakerOn) async {
    _speakerOn = speakerOn;
    if (_fallback) return;
    try {
      await Helper.setSpeakerphoneOn(speakerOn);
    } catch (_) {}
  }

  @override
  Future<void> endCall() async {
    final pc = _pc;
    _pc = null;
    try {
      await pc?.close();
    } catch (_) {}
    final stream = _localStream;
    _localStream = null;
    try {
      await stream?.dispose();
    } catch (_) {}
  }

  @override
  Future<void> dispose() => endCall();
}

/// Pure in-memory voice engine used in widget tests, offline demo mode, and headless hosts.
class DemoVoiceEngine extends VoiceEngine {
  bool _initialized = false;
  bool _micMuted = false;
  bool _speakerOn = true;
  bool isTransmitting = false;
  bool inCall = false;

  @override
  bool get isInitialized => _initialized;

  @override
  bool get isMicMuted => _micMuted;

  @override
  bool get isSpeakerOn => _speakerOn;

  @override
  bool get isDemoFallback => true;

  @override
  Future<void> initialize() async {
    _initialized = true;
  }

  @override
  Future<void> startTransmission() async {
    _initialized = true;
    isTransmitting = true;
  }

  @override
  Future<void> stopTransmission() async {
    isTransmitting = false;
  }

  @override
  Future<void> startCall({
    required List<Map<String, dynamic>> iceServers,
    bool createOffer = true,
  }) async {
    _initialized = true;
    inCall = true;
  }

  @override
  Future<void> handleRemoteOffer(Map<String, dynamic> sdp) async {}

  @override
  Future<void> handleRemoteAnswer(Map<String, dynamic> sdp) async {}

  @override
  Future<void> addIceCandidate(Map<String, dynamic> candidate) async {}

  @override
  Future<void> setMicMuted(bool muted) async {
    _micMuted = muted;
  }

  @override
  Future<void> setSpeakerOn(bool speakerOn) async {
    _speakerOn = speakerOn;
  }

  @override
  Future<void> endCall() async {
    inCall = false;
    isTransmitting = false;
  }

  @override
  Future<void> dispose() => endCall();
}
