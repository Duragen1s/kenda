import 'dart:async';
import 'package:flutter/foundation.dart';
import '../models/activity_event.dart';
import '../models/demo_seed.dart';
import '../services/api_client.dart';
import '../services/signaling_service.dart';

/// Metadata-only activity timeline state (zero audio recorded).
class ActivityProvider extends ChangeNotifier {
  ActivityProvider({
    required this.api,
    required this.signaling,
  }) {
    _events = DemoSeed.initialActivity();
    _sigSub = signaling.events.listen(_onSignalingEvent);
  }

  final KendaApiClient api;
  final SignalingService signaling;
  StreamSubscription<SignalingEvent>? _sigSub;

  List<ActivityEvent> _events = [];
  String _filter = 'all'; // 'all' | 'missed' | 'calls'
  bool _loading = false;
  bool _usingDemoData = true;

  List<ActivityEvent> get events => List.unmodifiable(_events);
  String get filter => _filter;
  bool get loading => _loading;
  bool get usingDemoData => _usingDemoData;

  List<ActivityEvent> get filteredEvents {
    return switch (_filter) {
      'missed' => _events
          .where((e) => e.type == ActivityEventType.callMissed)
          .toList(),
      'calls' => _events
          .where((e) =>
              e.type == ActivityEventType.callCompleted ||
              e.type == ActivityEventType.callMissed)
          .toList(),
      _ => _events,
    };
  }

  void setFilter(String next) {
    if (_filter == next) return;
    _filter = next;
    notifyListeners();
  }

  void addLocalEvent(ActivityEvent event) {
    _events = [event, ..._events];
    if (_events.length > 100) {
      _events = _events.sublist(0, 100);
    }
    notifyListeners();
  }

  Future<void> refresh({required bool preferDemo}) async {
    if (preferDemo || api.token == null || api.token!.startsWith('demo-')) {
      if (_events.isEmpty) {
        _events = DemoSeed.initialActivity();
      }
      _usingDemoData = true;
      notifyListeners();
      return;
    }

    _loading = true;
    notifyListeners();
    try {
      final res = await api.getActivity(filter: _filter, limit: 50);
      final raw = (res['events'] as List?) ?? const [];
      _events = raw
          .whereType<Map<String, dynamic>>()
          .map(ActivityEvent.fromJson)
          .toList();
      _usingDemoData = false;
    } on ApiException catch (e) {
      if (e.isNetworkError) {
        _usingDemoData = true;
      }
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  void _onSignalingEvent(SignalingEvent event) {
    if (event.name == 'ping:emoji') {
      final emoji = (event.payload['emoji'] ?? '👋').toString();
      final fromId = (event.payload['fromUserId'] ?? '').toString();
      final fromName = (event.payload['fromDisplayName'] ?? 'friend').toString();
      final fromPin = (event.payload['fromPin'] ?? '').toString();
      addLocalEvent(
        ActivityEvent(
          id: 'evt-${DateTime.now().millisecondsSinceEpoch}',
          type: ActivityEventType.emojiPing,
          peerId: fromId,
          peerName: fromName,
          peerPin: fromPin,
          emoji: emoji,
          createdAt: DateTime.now(),
        ),
      );
    }
  }

  @override
  void dispose() {
    _sigSub?.cancel();
    super.dispose();
  }
}
