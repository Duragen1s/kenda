import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:socket_io_client/socket_io_client.dart' as io;

/// Typed Socket.IO signaling event emitted by the KENDA backend.
class SignalingEvent {
  const SignalingEvent(this.name, this.payload);
  final String name;
  final Map<String, dynamic> payload;
}

/// Real-time Socket.IO signaling client matching ARCHITECTURE.md §6.
class SignalingService {
  io.Socket? _socket;
  bool _connected = false;
  final StreamController<SignalingEvent> _eventsController =
      StreamController<SignalingEvent>.broadcast();

  Stream<SignalingEvent> get events => _eventsController.stream;
  bool get isConnected => _connected;

  static const List<String> _inboundEvents = [
    'presence:update',
    'ptt:start',
    'ptt:stop',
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
        _connected = true;
        _eventsController.add(const SignalingEvent('connected', {}));
      });

      socket.onDisconnect((_) {
        _connected = false;
        _eventsController.add(const SignalingEvent('disconnected', {}));
      });

      socket.onConnectError((err) {
        _connected = false;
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
      if (kDebugMode) {
        debugPrint('KENDA signaling unavailable: $e');
      }
    }
  }

  void disconnect() {
    _connected = false;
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
    if (s == null || !_connected) return;
    if (ack != null) {
      s.emitWithAck(event, payload, ack: ack);
    } else {
      s.emit(event, payload);
    }
  }

  void updatePresence(String status) =>
      _emit('presence:update', {'status': status});

  void pttStart({required String toUserId, String? sessionId, void Function(dynamic)? ack}) =>
      _emit('ptt:start', {
        'toUserId': toUserId,
        'sessionId': ?sessionId,
      }, ack);

  void pttStop({required String toUserId, required String sessionId}) =>
      _emit('ptt:stop', {'toUserId': toUserId, 'sessionId': sessionId});

  void callInvite({required String toUserId, String? callId, void Function(dynamic)? ack}) =>
      _emit('call:invite', {
        'toUserId': toUserId,
        'callId': ?callId,
      }, ack);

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
  }
}
