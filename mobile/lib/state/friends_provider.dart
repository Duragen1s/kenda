import 'dart:async';
import 'package:flutter/foundation.dart';
import '../models/activity_event.dart';
import '../models/demo_seed.dart';
import '../models/friend.dart';
import '../models/mute.dart';
import '../services/api_client.dart';
import '../services/signaling_service.dart';

/// Manages friends list (favorites, nicknames), PIN/@username lookup,
/// requests, mutes, quiet hours, blocks, and reports.
class FriendsProvider extends ChangeNotifier {
  FriendsProvider({
    required this.api,
    required this.signaling,
  }) {
    _seedDemo();
    _sigSub = signaling.events.listen(_onSignalingEvent);
  }

  final KendaApiClient api;
  final SignalingService signaling;
  StreamSubscription<SignalingEvent>? _sigSub;

  List<KendaFriend> _friends = [];
  List<FriendRequestItem> _incomingRequests = [];
  List<FriendRequestItem> _outgoingRequests = [];
  final Set<String> _blockedIds = {};
  List<BlockedUserItem> _blockedUsers = [];
  final List<Map<String, String>> _submittedReports = [];
  MuteState _globalMute = const MuteState();
  QuietHoursConfig _quietHours = const QuietHoursConfig();
  int _activeIndex = 0;
  bool _usingDemoData = true;
  bool _loading = false;

  /// Returns friends sorted with favorites first, then online, then alphabetically.
  List<KendaFriend> get friends {
    final copy = List<KendaFriend>.from(_friends);
    copy.sort((a, b) {
      if (a.isFavorite != b.isFavorite) return a.isFavorite ? -1 : 1;
      if (a.isOnline != b.isOnline) return a.isOnline ? -1 : 1;
      return a.label.toLowerCase().compareTo(b.label.toLowerCase());
    });
    return List.unmodifiable(copy);
  }

  List<KendaFriend> get rawFriends => List.unmodifiable(_friends);
  List<FriendRequestItem> get incomingRequests =>
      List.unmodifiable(_incomingRequests);
  List<FriendRequestItem> get outgoingRequests =>
      List.unmodifiable(_outgoingRequests);
  List<BlockedUserItem> get blockedUsers => List.unmodifiable(_blockedUsers);
  MuteState get globalMute => _globalMute;
  QuietHoursConfig get quietHours => _quietHours;
  bool get usingDemoData => _usingDemoData;
  bool get loading => _loading;
  int get pendingRequestCount => _incomingRequests.length;
  int get onlineCount => _friends.where((f) => f.isOnline).length;
  int get activeIndex => _activeIndex;

  KendaFriend? get activeFriend {
    if (_friends.isEmpty) return null;
    final idx = _activeIndex.clamp(0, _friends.length - 1);
    return _friends[idx];
  }

  KendaFriend? get nextFriend {
    if (_friends.length < 2) return null;
    return _friends[(_activeIndex + 1) % _friends.length];
  }

  KendaFriend? get previousFriend {
    if (_friends.length < 2) return null;
    return _friends[(_activeIndex - 1 + _friends.length) % _friends.length];
  }

  KendaFriend? findById(String? id) {
    if (id == null) return null;
    for (final f in _friends) {
      if (f.id == id) return f;
    }
    return null;
  }

  bool get _isLive =>
      !_usingDemoData && api.token != null && !api.token!.startsWith('demo-');

  void _seedDemo() {
    _friends = List<KendaFriend>.from(DemoSeed.initialFriends);
    _incomingRequests =
        List<FriendRequestItem>.from(DemoSeed.initialIncomingRequests);
    _outgoingRequests = [];
    _activeIndex = 0;
    _usingDemoData = true;
  }

  void resetToDemo() {
    _blockedIds.clear();
    _blockedUsers = [];
    _globalMute = const MuteState();
    _quietHours = const QuietHoursConfig();
    _seedDemo();
    notifyListeners();
  }

  void selectFriendById(String id) {
    final idx = _friends.indexWhere((f) => f.id == id);
    if (idx != -1) {
      _activeIndex = idx;
      notifyListeners();
    }
  }

  void cycleNextFriend() {
    if (_friends.length < 2) return;
    _activeIndex = (_activeIndex + 1) % _friends.length;
    notifyListeners();
  }

  void cyclePreviousFriend() {
    if (_friends.length < 2) return;
    _activeIndex = (_activeIndex - 1 + _friends.length) % _friends.length;
    notifyListeners();
  }

  Future<void> refresh({required bool preferDemo}) async {
    if (preferDemo || api.token == null || api.token!.startsWith('demo-')) {
      if (_friends.isEmpty && _incomingRequests.isEmpty) {
        _seedDemo();
      }
      _usingDemoData = true;
      notifyListeners();
      return;
    }

    _loading = true;
    notifyListeners();
    try {
      final fRes = await api.getFriends();
      final rRes = await api.getRequests();
      final rawFriends = (fRes['friends'] as List?) ?? [];
      _friends = rawFriends
          .whereType<Map<String, dynamic>>()
          .map(KendaFriend.fromJson)
          .toList();
      if (fRes['globalMute'] is Map<String, dynamic>) {
        _globalMute = MuteState.fromJson(
          fRes['globalMute'] as Map<String, dynamic>,
        );
      }
      final rawIn = (rRes['incoming'] as List?) ?? [];
      final rawOut = (rRes['outgoing'] as List?) ?? [];
      _incomingRequests = rawIn
          .whereType<Map<String, dynamic>>()
          .map(FriendRequestItem.fromIncomingJson)
          .toList();
      _outgoingRequests = rawOut
          .whereType<Map<String, dynamic>>()
          .map(FriendRequestItem.fromOutgoingJson)
          .toList();
      _usingDemoData = false;
      if (_activeIndex >= _friends.length) _activeIndex = 0;
    } on ApiException catch (e) {
      if (e.isNetworkError) {
        _usingDemoData = true;
      }
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  /// Smart lookup accepting either `#PIN` (`M5Y-3N8`) or `@username` (`@maya`).
  Future<LookupResult> lookupByQuery(String rawInput) async {
    final trimmed = rawInput.trim();
    if (trimmed.isEmpty) {
      throw const ApiException(
        code: 'INVALID_QUERY',
        message: 'enter a #pin or @username',
        statusCode: 400,
      );
    }

    final isUsername = trimmed.startsWith('@') ||
        (RegExp(r'^[a-zA-Z0-9_]{3,24}$').hasMatch(trimmed) &&
            !RegExp(r'^[A-Za-z0-9]{3}-[A-Za-z0-9]{3}$').hasMatch(trimmed) &&
            trimmed.length != 6);

    if (isUsername) {
      final handle = trimmed.toLowerCase().replaceFirst(RegExp(r'^@+'), '');
      if (!RegExp(r'^[a-z0-9_]{3,24}$').hasMatch(handle)) {
        throw const ApiException(
          code: 'INVALID_USERNAME',
          message: 'enter a valid @username (3–24 chars)',
          statusCode: 400,
        );
      }
      if (_isLive) {
        try {
          final res = await api.lookupByUsername(handle);
          return LookupResult.fromJson(res['user'] as Map<String, dynamic>);
        } on ApiException catch (e) {
          if (!e.isNetworkError) rethrow;
          _usingDemoData = true;
        }
      }
      for (final u in DemoSeed.discoverableUsers) {
        if (u.username?.toLowerCase() == handle) {
          return _withDemoRelationship(u);
        }
      }
      throw ApiException(
        code: 'USER_NOT_FOUND',
        message: 'no user found with @$handle',
        statusCode: 404,
      );
    }

    return lookupByPin(trimmed);
  }

  Future<LookupResult> lookupByPin(String rawPin) async {
    final pin = DemoSeed.normalizePin(rawPin);
    if (!RegExp(r'^[A-Z0-9]{3}-[A-Z0-9]{3}$').hasMatch(pin)) {
      throw const ApiException(
        code: 'INVALID_PIN',
        message: 'enter a 6-character pin like M5Y-3N8',
        statusCode: 400,
      );
    }

    if (_isLive) {
      try {
        final res = await api.lookupByPin(pin);
        return LookupResult.fromJson(res['user'] as Map<String, dynamic>);
      } on ApiException catch (e) {
        if (!e.isNetworkError) rethrow;
        _usingDemoData = true;
      }
    }

    for (final u in DemoSeed.discoverableUsers) {
      if (u.pin == pin) {
        return _withDemoRelationship(u);
      }
    }

    throw const ApiException(
      code: 'USER_NOT_FOUND',
      message: 'no user found with that pin',
      statusCode: 404,
    );
  }

  LookupResult _withDemoRelationship(LookupResult u) {
    final isAlreadyFriend = _friends.any((f) => f.pin == u.pin);
    final isOutgoing = _outgoingRequests.any((r) => r.pin == u.pin);
    final isIncoming = _incomingRequests.any((r) => r.pin == u.pin);
    final rel = isAlreadyFriend
        ? 'friend'
        : isOutgoing
            ? 'outgoing_pending'
            : isIncoming
                ? 'incoming_pending'
                : 'none';
    return LookupResult(
      id: u.id,
      pin: u.pin,
      displayName: u.displayName,
      username: u.username,
      avatarEmoji: u.avatarEmoji,
      relationship: rel,
    );
  }

  Future<FriendRequestItem> sendFriendRequest(String rawPin) async {
    final pin = DemoSeed.normalizePin(rawPin);
    if (_isLive) {
      try {
        final res = await api.sendFriendRequest(pin);
        final item = FriendRequestItem.fromOutgoingJson(
          res['request'] as Map<String, dynamic>,
        );
        _outgoingRequests = [..._outgoingRequests, item];
        notifyListeners();
        return item;
      } on ApiException catch (e) {
        if (!e.isNetworkError) rethrow;
        _usingDemoData = true;
      }
    }

    final target = await lookupByPin(pin);
    if (target.relationship == 'friend') {
      throw const ApiException(
        code: 'ALREADY_FRIENDS',
        message: 'you are already friends!',
        statusCode: 409,
      );
    }
    if (target.relationship == 'outgoing_pending') {
      throw const ApiException(
        code: 'REQUEST_EXISTS',
        message: 'request already sent',
        statusCode: 409,
      );
    }

    final item = FriendRequestItem(
      id: 'demo-out-${DateTime.now().millisecondsSinceEpoch}',
      userId: target.id,
      pin: target.pin,
      displayName: target.displayName,
      username: target.username,
      avatarEmoji: target.avatarEmoji,
      status: 'pending',
      createdAt: DateTime.now(),
    );
    _outgoingRequests = [..._outgoingRequests, item];
    notifyListeners();
    return item;
  }

  Future<void> cancelOutgoingRequest(String requestId) async {
    if (_isLive) {
      try {
        await api.declineRequest(requestId);
      } on ApiException catch (e) {
        if (!e.isNetworkError) rethrow;
        _usingDemoData = true;
      }
    }
    _outgoingRequests =
        _outgoingRequests.where((r) => r.id != requestId).toList();
    notifyListeners();
  }

  Future<KendaFriend> acceptRequest(String requestId) async {
    final idx = _incomingRequests.indexWhere((r) => r.id == requestId);
    if (idx == -1) {
      throw const ApiException(
        code: 'REQUEST_NOT_FOUND',
        message: 'request not found',
        statusCode: 404,
      );
    }
    final req = _incomingRequests[idx];

    if (_isLive) {
      try {
        final res = await api.acceptRequest(requestId);
        final friend = KendaFriend.fromJson(
          res['friend'] as Map<String, dynamic>,
        );
        _incomingRequests =
            _incomingRequests.where((r) => r.id != requestId).toList();
        _friends = [friend, ..._friends.where((f) => f.id != friend.id)];
        _activeIndex = 0;
        notifyListeners();
        return friend;
      } on ApiException catch (e) {
        if (!e.isNetworkError) rethrow;
        _usingDemoData = true;
      }
    }

    final newFriend = KendaFriend(
      id: req.userId,
      pin: req.pin,
      displayName: req.displayName,
      username: req.username,
      avatarEmoji: req.avatarEmoji,
      presence: PresenceStatus.online,
      lastSeenAt: DateTime.now(),
    );
    _incomingRequests =
        _incomingRequests.where((r) => r.id != requestId).toList();
    _friends = [newFriend, ..._friends.where((f) => f.id != newFriend.id)];
    _activeIndex = 0;
    notifyListeners();
    return newFriend;
  }

  Future<void> declineRequest(String requestId) async {
    if (_isLive) {
      try {
        await api.declineRequest(requestId);
      } on ApiException catch (e) {
        if (!e.isNetworkError) rethrow;
        _usingDemoData = true;
      }
    }
    _incomingRequests =
        _incomingRequests.where((r) => r.id != requestId).toList();
    notifyListeners();
  }

  Future<void> toggleFavorite(String friendId) async {
    final target = findById(friendId);
    if (target == null) return;
    final next = !target.isFavorite;
    if (_isLive) {
      try {
        await api.updateFriend(friendId: friendId, isFavorite: next);
      } on ApiException catch (e) {
        if (!e.isNetworkError) rethrow;
        _usingDemoData = true;
      }
    }
    _friends = _friends
        .map((f) => f.id == friendId ? f.copyWith(isFavorite: next) : f)
        .toList();
    notifyListeners();
  }

  Future<void> setNickname(String friendId, String? nickname) async {
    final clean = (nickname ?? '').trim();
    if (_isLive) {
      try {
        await api.updateFriend(friendId: friendId, nickname: clean);
      } on ApiException catch (e) {
        if (!e.isNetworkError) rethrow;
        _usingDemoData = true;
      }
    }
    _friends = _friends.map((f) {
      if (f.id == friendId) {
        return clean.isEmpty
            ? f.copyWith(clearNickname: true)
            : f.copyWith(nickname: clean);
      }
      return f;
    }).toList();
    notifyListeners();
  }

  Future<void> muteFriend(String friendId, {int? durationMinutes}) async {
    final expiresAt = durationMinutes == null
        ? null
        : DateTime.now().add(Duration(minutes: durationMinutes));

    if (_isLive) {
      try {
        await api.setMute(
          scope: 'friend',
          friendId: friendId,
          durationMinutes: durationMinutes,
        );
      } on ApiException catch (e) {
        if (!e.isNetworkError) rethrow;
        _usingDemoData = true;
      }
    }

    _friends = _friends.map((f) {
      if (f.id == friendId) {
        return f.copyWith(
          isMutedByMe: true,
          muteExpiresAt: expiresAt,
          clearMuteExpiry: expiresAt == null,
        );
      }
      return f;
    }).toList();
    notifyListeners();
  }

  Future<void> unmuteFriend(String friendId) async {
    if (_isLive) {
      try {
        await api.unmuteFriend(friendId);
      } on ApiException catch (e) {
        if (!e.isNetworkError) rethrow;
        _usingDemoData = true;
      }
    }
    _friends = _friends.map((f) {
      if (f.id == friendId) {
        return f.copyWith(isMutedByMe: false, clearMuteExpiry: true);
      }
      return f;
    }).toList();
    notifyListeners();
  }

  Future<void> muteEveryone({int? durationMinutes}) async {
    final expiresAt = durationMinutes == null
        ? null
        : DateTime.now().add(Duration(minutes: durationMinutes));
    if (_isLive) {
      try {
        await api.setMute(
          scope: 'global',
          durationMinutes: durationMinutes,
        );
      } on ApiException catch (e) {
        if (!e.isNetworkError) rethrow;
        _usingDemoData = true;
      }
    }
    _globalMute = MuteState(active: true, expiresAt: expiresAt);
    signaling.updatePresence('dnd');
    notifyListeners();
  }

  Future<void> unmuteEveryone() async {
    if (_isLive) {
      try {
        await api.unmuteGlobal();
      } on ApiException catch (e) {
        if (!e.isNetworkError) rethrow;
        _usingDemoData = true;
      }
    }
    _globalMute = const MuteState(active: false);
    signaling.updatePresence('online');
    notifyListeners();
  }

  Future<void> syncQuietHours(QuietHoursConfig config) async {
    _quietHours = config;
    if (_isLive) {
      try {
        await api.setMute(
          scope: 'global',
          quietHours: config.toJson(),
        );
      } on ApiException catch (e) {
        if (!e.isNetworkError) rethrow;
        _usingDemoData = true;
      }
    }
    notifyListeners();
  }

  Future<void> removeFriend(String friendId) async {
    if (_isLive) {
      try {
        await api.removeFriend(friendId);
      } on ApiException catch (e) {
        if (!e.isNetworkError) rethrow;
        _usingDemoData = true;
      }
    }
    _friends = _friends.where((f) => f.id != friendId).toList();
    if (_activeIndex >= _friends.length) _activeIndex = 0;
    notifyListeners();
  }

  Future<List<BlockedUserItem>> fetchBlocks() async {
    if (_isLive) {
      try {
        final res = await api.getBlocks();
        final raw = (res['blocks'] as List?) ?? const [];
        _blockedUsers = raw
            .whereType<Map<String, dynamic>>()
            .map(BlockedUserItem.fromJson)
            .toList();
        _blockedIds
          ..clear()
          ..addAll(_blockedUsers.map((b) => b.id));
        notifyListeners();
        return _blockedUsers;
      } on ApiException catch (e) {
        if (!e.isNetworkError) rethrow;
        _usingDemoData = true;
      }
    }
    notifyListeners();
    return _blockedUsers;
  }

  Future<void> blockUser(String userId) async {
    final existingFriend = findById(userId);
    if (_isLive) {
      try {
        await api.blockUser(userId);
      } on ApiException catch (e) {
        if (!e.isNetworkError) rethrow;
        _usingDemoData = true;
      }
    }
    _blockedIds.add(userId);
    if (existingFriend != null &&
        !_blockedUsers.any((b) => b.id == userId)) {
      _blockedUsers = [
        BlockedUserItem(
          id: existingFriend.id,
          pin: existingFriend.pin,
          displayName: existingFriend.displayName,
          username: existingFriend.username,
          avatarEmoji: existingFriend.avatarEmoji,
        ),
        ..._blockedUsers,
      ];
    }
    _friends = _friends.where((f) => f.id != userId).toList();
    _incomingRequests =
        _incomingRequests.where((r) => r.userId != userId).toList();
    if (_activeIndex >= _friends.length) _activeIndex = 0;
    notifyListeners();
  }

  Future<void> unblockUser(String userId) async {
    if (_isLive) {
      try {
        await api.unblockUser(userId);
      } on ApiException catch (e) {
        if (!e.isNetworkError) rethrow;
        _usingDemoData = true;
      }
    }
    _blockedIds.remove(userId);
    _blockedUsers = _blockedUsers.where((b) => b.id != userId).toList();
    notifyListeners();
  }

  bool isBlocked(String userId) => _blockedIds.contains(userId);

  Future<void> reportUser({
    required String userId,
    String reason = 'harassment',
    String? details,
  }) async {
    if (_isLive) {
      try {
        await api.reportUser(
          reportedUserId: userId,
          reason: reason,
          details: details,
        );
      } on ApiException catch (e) {
        if (!e.isNetworkError) rethrow;
        _usingDemoData = true;
      }
    }
    _submittedReports.add({'userId': userId, 'reason': reason});
    notifyListeners();
  }

  void _onSignalingEvent(SignalingEvent event) {
    switch (event.name) {
      case 'presence:update':
        final uid = event.payload['userId']?.toString();
        final status = parsePresence(event.payload['status']?.toString());
        if (uid != null) {
          _friends = _friends.map((f) {
            if (f.id == uid) {
              return f.copyWith(presence: status, lastSeenAt: DateTime.now());
            }
            return f;
          }).toList();
          notifyListeners();
        }
      case 'friend:request':
        final raw = event.payload['request'];
        if (raw is Map<String, dynamic>) {
          final item = FriendRequestItem.fromIncomingJson(raw);
          if (!_incomingRequests.any((r) => r.id == item.id)) {
            _incomingRequests = [item, ..._incomingRequests];
            notifyListeners();
          }
        }
      case 'friend:accepted':
        final raw = event.payload['friend'];
        if (raw is Map<String, dynamic>) {
          final friend = KendaFriend.fromJson(raw);
          if (!_friends.any((f) => f.id == friend.id)) {
            _friends = [friend, ..._friends];
            notifyListeners();
          }
        }
      case 'mute:updated':
        final scope = event.payload['scope']?.toString();
        final active = event.payload['active'] == true;
        final rawExpiry = event.payload['expiresAt'];
        final expiresAt = rawExpiry != null
            ? DateTime.tryParse(rawExpiry.toString())
            : null;
        if (scope == 'global') {
          _globalMute = MuteState(active: active, expiresAt: expiresAt);
          notifyListeners();
        } else if (scope == 'friend') {
          final friendId = event.payload['friendId']?.toString();
          if (friendId != null && friendId.isNotEmpty) {
            _friends = _friends.map((f) {
              if (f.id == friendId) {
                return f.copyWith(
                  isMutedByMe: active,
                  muteExpiresAt: active ? expiresAt : null,
                  clearMuteExpiry: !active || expiresAt == null,
                );
              }
              return f;
            }).toList();
            notifyListeners();
          }
        }
    }
  }

  @override
  void dispose() {
    _sigSub?.cancel();
    super.dispose();
  }
}
