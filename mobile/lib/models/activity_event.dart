enum ActivityEventType {
  callMissed,
  callCompleted,
  pttPing,
  emojiPing,
  friendAccepted,
}

ActivityEventType parseActivityType(String? raw) {
  return switch (raw) {
    'call_missed' => ActivityEventType.callMissed,
    'call_completed' => ActivityEventType.callCompleted,
    'ptt_ping' => ActivityEventType.pttPing,
    'emoji_ping' => ActivityEventType.emojiPing,
    'friend_accepted' => ActivityEventType.friendAccepted,
    _ => ActivityEventType.pttPing,
  };
}

/// Metadata-only activity timeline item (zero audio recorded).
class ActivityEvent {
  const ActivityEvent({
    required this.id,
    required this.type,
    required this.peerId,
    required this.peerName,
    required this.peerPin,
    this.peerUsername,
    this.peerEmoji,
    this.durationSec,
    this.emoji,
    required this.createdAt,
  });

  final String id;
  final ActivityEventType type;
  final String peerId;
  final String peerName;
  final String peerPin;
  final String? peerUsername;
  final String? peerEmoji;
  final int? durationSec;
  final String? emoji;
  final DateTime createdAt;

  String get typeWireName => switch (type) {
        ActivityEventType.callMissed => 'call_missed',
        ActivityEventType.callCompleted => 'call_completed',
        ActivityEventType.pttPing => 'ptt_ping',
        ActivityEventType.emojiPing => 'emoji_ping',
        ActivityEventType.friendAccepted => 'friend_accepted',
      };

  String get summaryLabel => switch (type) {
        ActivityEventType.callMissed => 'missed live call',
        ActivityEventType.callCompleted => durationSec != null && durationSec! > 0
            ? 'live call · ${_formatDuration(durationSec!)}'
            : 'live call',
        ActivityEventType.pttPing => 'voice ping (not recorded)',
        ActivityEventType.emojiPing =>
          'sent ${emoji ?? '👋'} ping',
        ActivityEventType.friendAccepted => 'joined your circle',
      };

  static String _formatDuration(int sec) {
    if (sec < 60) return '${sec}s';
    final m = sec ~/ 60;
    final s = sec % 60;
    return s == 0 ? '${m}m' : '${m}m ${s}s';
  }

  String get relativeTime {
    final diff = DateTime.now().difference(createdAt);
    if (diff.inSeconds < 60) return 'just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    return '${diff.inDays}d ago';
  }

  factory ActivityEvent.fromJson(Map<String, dynamic> json) {
    return ActivityEvent(
      id: (json['id'] ?? '').toString(),
      type: parseActivityType(json['type'] as String?),
      peerId: (json['peerId'] ?? '').toString(),
      peerName: (json['peerName'] ?? 'friend').toString(),
      peerPin: (json['peerPin'] ?? '').toString(),
      peerUsername: json['peerUsername'] as String?,
      peerEmoji: json['peerEmoji'] as String?,
      durationSec: (json['durationSec'] as num?)?.toInt(),
      emoji: json['emoji'] as String?,
      createdAt: json['createdAt'] != null
          ? (DateTime.tryParse(json['createdAt'].toString()) ?? DateTime.now())
          : DateTime.now(),
    );
  }
}

/// Active login session returned by `GET /api/auth/sessions`.
class AuthSessionItem {
  const AuthSessionItem({
    required this.id,
    required this.label,
    required this.createdAt,
    this.expiresAt,
    this.isCurrent = false,
  });

  final String id;
  final String label;
  final DateTime createdAt;
  final DateTime? expiresAt;
  final bool isCurrent;

  factory AuthSessionItem.fromJson(Map<String, dynamic> json) {
    return AuthSessionItem(
      id: (json['id'] ?? '').toString(),
      label: (json['label'] ?? json['userAgent'] ?? 'kenda device').toString(),
      createdAt: json['createdAt'] != null
          ? (DateTime.tryParse(json['createdAt'].toString()) ?? DateTime.now())
          : DateTime.now(),
      expiresAt: json['expiresAt'] != null
          ? DateTime.tryParse(json['expiresAt'].toString())
          : null,
      isCurrent: (json['isCurrent'] as bool?) ?? false,
    );
  }
}

/// Blocked user item returned by `GET /api/blocks`.
class BlockedUserItem {
  const BlockedUserItem({
    required this.id,
    required this.pin,
    required this.displayName,
    this.username,
    this.avatarEmoji,
  });

  final String id;
  final String pin;
  final String displayName;
  final String? username;
  final String? avatarEmoji;

  factory BlockedUserItem.fromJson(Map<String, dynamic> json) {
    final userObj = json['blockedUser'] ?? json['user'];
    final map = userObj is Map<String, dynamic> ? userObj : json;
    return BlockedUserItem(
      id: (map['id'] ?? json['blockedUserId'] ?? '').toString(),
      pin: (map['pin'] ?? '').toString(),
      displayName: (map['displayName'] ?? 'user').toString(),
      username: map['username'] as String?,
      avatarEmoji: (map['avatarPreset'] ?? map['avatarEmoji']) as String?,
    );
  }
}
