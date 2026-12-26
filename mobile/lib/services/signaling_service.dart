import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:socket_io_client/socket_io_client.dart' as io;

enum SignalingConnectionState { disconnected, connecting, connected }

/// Typed Socket.IO signaling event emitted by the KENDA backend.
class SignalingEvent {
  const SignalingEvent(this.name, this.payload);
  final String name;
  final Map<String, dynamic> payload;
}

/// Real-time Socket.IO signaling client matching backend contract + Phase 6 events.
class SignalingService {
  io.Socket? _socket;
  SignalingConnectionState _connectionState =
      SignalingConnectionState.disconnected;
  final StreamController<SignalingEvent> _eventsController =
      StreamController<SignalingEvent>.broadcast();
  final StreamController<SignalingConnectionState> _connectionController =
      StreamController<SignalingConnectionState>.broadcast();

  Stream<SignalingEvent> get events => _eventsController.stream;
  Stream<SignalingConnectionState> get connectionStateStream =>
      _connectionController.stream;
  SignalingConnectionState get connectionState => _connectionState;
  bool get isConnected =>
      _connectionState == SignalingConnectionState.connected;

  void _setConnectionState(SignalingConnectionState next) {
    if (_connectionState == next) return;
    _connectionState = next;
    if (!_connectionController.isClosed) {
      _connectionController.add(next);
    }
  }

  static const List<String> _inboundEvents = [
    'presence:update',
    'ptt:start',
    'ptt:stop',
    'ping:emoji',
    'call:invite',
    'call:accept',
    'call:decline',
    'call:ghost',
    'call:end',
    'webrtc:offer',
    'webrtc:answer',
    'webrtc:ice',
    'friend:request',
    'friend:accepted',
    'mute:updated',
    'error',
  ];

  void connect({required String baseUrl, required String token}) {
    disconnect();
    if (token.isEmpty) return;

    _setConnectionState(SignalingConnectionState.connecting);
    try {
      final socket = io.io(
        baseUrl,
        io.OptionBuilder()
            .setTransports(['websocket', 'polling'])
            .disableAutoConnect()
            .setAuth({'token': token})
            .enableReconnection()
            .setReconnectionAttempts(5)
            .build(),
      );

      socket.onConnect((_) {
        _setConnectionState(SignalingConnectionState.connected);
        _eventsController.add(const SignalingEvent('connected', {}));
      });

      socket.onDisconnect((_) {
        _setConnectionState(SignalingConnectionState.disconnected);
        _eventsController.add(const SignalingEvent('disconnected', {}));
      });

      socket.io.on('reconnect_attempt', (_) {
        _setConnectionState(SignalingConnectionState.connecting);
      });

      socket.onConnectError((err) {
        _setConnectionState(SignalingConnectionState.disconnected);
        if (kDebugMode) {
          debugPrint('KENDA signaling connect error: $err');
        }
      });

      for (final eventName in _inboundEvents) {
        socket.on(eventName, (data) {
          final map = data is Map
              ? Map<String, dynamic>.from(data)
              : <String, dynamic>{'raw': data};
          _eventsController.add(SignalingEvent(eventName, map));
        });
      }

      _socket = socket;
      socket.connect();
    } catch (e) {
      _setConnectionState(SignalingConnectionState.disconnected);
      if (kDebugMode) {
        debugPrint('KENDA signaling unavailable: $e');
      }
    }
  }

  void disconnect() {
    _setConnectionState(SignalingConnectionState.disconnected);
    final s = _socket;
    _socket = null;
    if (s != null) {
      s.clearListeners();
      s.disconnect();
      s.dispose();
    }
  }

  void _emit(String event, Map<String, dynamic> payload,
      [void Function(dynamic)? ack]) {
    final s = _socket;
    if (s == null || !isConnected) return;
    if (ack != null) {
      s.emitWithAck(event, payload, ack: ack);
    } else {
      s.emit(event, payload);
    }
  }

  void updatePresence(String status) =>
      _emit('presence:update', {'status': status});

  void pttStart({
    required String toUserId,
    String? sessionId,
    void Function(dynamic)? ack,
  }) =>
      _emit(
        'ptt:start',
        {
          'toUserId': toUserId,
          'sessionId': ?sessionId,
        },
        ack,
      );

  void pttStop({required String toUserId, required String sessionId}) =>
      _emit('ptt:stop', {'toUserId': toUserId, 'sessionId': sessionId});

  void sendEmojiPing({required String toUserId, required String emoji}) =>
      _emit('ping:emoji', {'toUserId': toUserId, 'emoji': emoji});

  void callInvite({
    required String toUserId,
    String? callId,
    void Function(dynamic)? ack,
  }) =>
      _emit(
        'call:invite',
        {
          'toUserId': toUserId,
          'callId': ?callId,
        },
        ack,
      );

  void callAccept({required String callId, required String toUserId}) =>
      _emit('call:accept', {'callId': callId, 'toUserId': toUserId});

  void callDecline({required String callId, required String toUserId}) =>
      _emit('call:decline', {'callId': callId, 'toUserId': toUserId});

  void callGhost({required String callId, required String toUserId}) =>
      _emit('call:ghost', {'callId': callId, 'toUserId': toUserId});

  void callEnd({required String callId, required String toUserId}) =>
      _emit('call:end', {'callId': callId, 'toUserId': toUserId});

  void sendOffer({
    required String callId,
    required String toUserId,
    required Map<String, dynamic> sdp,
  }) =>
      _emit('webrtc:offer', {
        'callId': callId,
        'toUserId': toUserId,
        'sdp': sdp,
      });

  void sendAnswer({
    required String callId,
    required String toUserId,
    required Map<String, dynamic> sdp,
  }) =>
      _emit('webrtc:answer', {
        'callId': callId,
        'toUserId': toUserId,
        'sdp': sdp,
      });

  void sendIceCandidate({
    required String callId,
    required String toUserId,
    required Map<String, dynamic> candidate,
  }) =>
      _emit('webrtc:ice', {
        'callId': callId,
        'toUserId': toUserId,
        'candidate': candidate,
      });

  void dispose() {
    disconnect();
    _eventsController.close();
    _connectionController.close();
  }
}
