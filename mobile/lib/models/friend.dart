enum PresenceStatus { online, offline, inCall, dnd }

PresenceStatus parsePresence(String? raw) {
  return switch (raw) {
    'online' => PresenceStatus.online,
    'in_call' || 'inCall' => PresenceStatus.inCall,
    'dnd' => PresenceStatus.dnd,
    _ => PresenceStatus.offline,
  };
}

class KendaFriend {
  const KendaFriend({
    required this.id,
    required this.pin,
    required this.displayName,
    this.username,
    this.statusText,
    this.isFavorite = false,
    this.nickname,
    this.avatarUrl,
    this.avatarColorHex,
    this.avatarEmoji,
    this.presence = PresenceStatus.offline,
    this.lastSeenAt,
    this.isMutedByMe = false,
    this.muteExpiresAt,
    this.isMutedByFriend = false,
  });

  final String id;
  final String pin;
  final String displayName;
  final String? username;
  final String? statusText;
  final bool isFavorite;
  final String? nickname;
  final String? avatarUrl;
  final String? avatarColorHex;
  final String? avatarEmoji;
  final PresenceStatus presence;
  final DateTime? lastSeenAt;
  final bool isMutedByMe;
  final DateTime? muteExpiresAt;
  final bool isMutedByFriend;

  /// Effective name shown in lists (private nickname overrides displayName).
  String get label =>
      (nickname != null && nickname!.trim().isNotEmpty)
          ? nickname!.trim()
          : displayName;

  bool get isOnline =>
      presence == PresenceStatus.online || presence == PresenceStatus.inCall;

  bool get isEffectivelyMuted {
    if (!isMutedByMe) return false;
    if (muteExpiresAt == null) return true;
    return muteExpiresAt!.isAfter(DateTime.now());
  }

  String get muteRemainingLabel {
    if (!isEffectivelyMuted) return '';
    if (muteExpiresAt == null) return 'muted forever';
    final diff = muteExpiresAt!.difference(DateTime.now());
    if (diff.inMinutes < 1) return 'muted <1m';
    if (diff.inHours < 1) return 'muted ${diff.inMinutes}m left';
    if (diff.inHours < 24) return 'muted ${diff.inHours}h left';
    return 'muted ${diff.inDays}d left';
  }

  KendaFriend copyWith({
    String? id,
    String? pin,
    String? displayName,
    String? username,
    String? statusText,
    bool? isFavorite,
    String? nickname,
    bool clearNickname = false,
    String? avatarUrl,
    String? avatarColorHex,
    String? avatarEmoji,
    PresenceStatus? presence,
    DateTime? lastSeenAt,
    bool? isMutedByMe,
    DateTime? muteExpiresAt,
    bool clearMuteExpiry = false,
    bool? isMutedByFriend,
  }) {
    return KendaFriend(
      id: id ?? this.id,
      pin: pin ?? this.pin,
      displayName: displayName ?? this.displayName,
      username: username ?? this.username,
      statusText: statusText ?? this.statusText,
      isFavorite: isFavorite ?? this.isFavorite,
      nickname: clearNickname ? null : (nickname ?? this.nickname),
      avatarUrl: avatarUrl ?? this.avatarUrl,
      avatarColorHex: avatarColorHex ?? this.avatarColorHex,
      avatarEmoji: avatarEmoji ?? this.avatarEmoji,
      presence: presence ?? this.presence,
      lastSeenAt: lastSeenAt ?? this.lastSeenAt,
      isMutedByMe: isMutedByMe ?? this.isMutedByMe,
      muteExpiresAt:
          clearMuteExpiry ? null : (muteExpiresAt ?? this.muteExpiresAt),
      isMutedByFriend: isMutedByFriend ?? this.isMutedByFriend,
    );
  }

  factory KendaFriend.fromJson(Map<String, dynamic> json) {
    return KendaFriend(
      id: (json['id'] ?? '').toString(),
      pin: (json['pin'] ?? '').toString(),
      displayName: (json['displayName'] ?? 'friend').toString(),
      username: json['username'] as String?,
      statusText: json['statusText'] as String?,
      isFavorite: (json['isFavorite'] as bool?) ?? false,
      nickname: json['nickname'] as String?,
      avatarUrl: json['avatarUrl'] as String?,
      avatarColorHex:
          (json['avatarColor'] ?? json['avatarColorHex']) as String?,
      avatarEmoji: (json['avatarPreset'] ?? json['avatarEmoji']) as String?,
      presence: parsePresence(json['presence'] as String?),
      lastSeenAt: json['lastSeenAt'] != null
          ? DateTime.tryParse(json['lastSeenAt'].toString())
          : null,
      isMutedByMe: (json['isMutedByMe'] as bool?) ?? false,
      muteExpiresAt: json['muteExpiresAt'] != null
          ? DateTime.tryParse(json['muteExpiresAt'].toString())
          : null,
      isMutedByFriend: (json['isMutedByFriend'] as bool?) ?? false,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'pin': pin,
        'displayName': displayName,
        'username': username,
        'statusText': statusText,
        'isFavorite': isFavorite,
        'nickname': nickname,
        'avatarUrl': avatarUrl,
        'avatarColor': avatarColorHex,
        'avatarPreset': avatarEmoji,
        'presence': presence.name,
        'lastSeenAt': lastSeenAt?.toIso8601String(),
        'isMutedByMe': isMutedByMe,
        'muteExpiresAt': muteExpiresAt?.toIso8601String(),
        'isMutedByFriend': isMutedByFriend,
      };
}

class FriendRequestItem {
  const FriendRequestItem({
    required this.id,
    required this.userId,
    required this.pin,
    required this.displayName,
    this.username,
    this.avatarUrl,
    this.avatarEmoji,
    this.status = 'pending',
    this.createdAt,
  });

  final String id;
  final String userId;
  final String pin;
  final String displayName;
  final String? username;
  final String? avatarUrl;
  final String? avatarEmoji;
  final String status;
  final DateTime? createdAt;

  factory FriendRequestItem.fromIncomingJson(Map<String, dynamic> json) {
    final from = (json['fromUser'] as Map<String, dynamic>?) ?? const {};
    return FriendRequestItem(
      id: (json['id'] ?? '').toString(),
      userId: (from['id'] ?? '').toString(),
      pin: (from['pin'] ?? '').toString(),
      displayName: (from['displayName'] ?? 'friend').toString(),
      username: from['username'] as String?,
      avatarUrl: from['avatarUrl'] as String?,
      avatarEmoji: (from['avatarPreset'] ?? from['avatarEmoji']) as String?,
      status: (json['status'] ?? 'pending').toString(),
      createdAt: json['createdAt'] != null
          ? DateTime.tryParse(json['createdAt'].toString())
          : null,
    );
  }

  factory FriendRequestItem.fromOutgoingJson(Map<String, dynamic> json) {
    final to = (json['toUser'] as Map<String, dynamic>?) ?? const {};
    return FriendRequestItem(
      id: (json['id'] ?? '').toString(),
      userId: (to['id'] ?? '').toString(),
      pin: (to['pin'] ?? '').toString(),
      displayName: (to['displayName'] ?? 'friend').toString(),
      username: to['username'] as String?,
      avatarUrl: to['avatarUrl'] as String?,
      avatarEmoji: (to['avatarPreset'] ?? to['avatarEmoji']) as String?,
      status: (json['status'] ?? 'pending').toString(),
      createdAt: json['createdAt'] != null
          ? DateTime.tryParse(json['createdAt'].toString())
          : null,
    );
  }
}

class LookupResult {
  const LookupResult({
    required this.id,
    required this.pin,
    required this.displayName,
    this.username,
    this.avatarUrl,
    this.avatarEmoji,
    this.relationship = 'none',
  });

  final String id;
  final String pin;
  final String displayName;
  final String? username;
  final String? avatarUrl;
  final String? avatarEmoji;
  final String relationship;

  factory LookupResult.fromJson(Map<String, dynamic> json) {
    return LookupResult(
      id: (json['id'] ?? '').toString(),
      pin: (json['pin'] ?? '').toString(),
      displayName: (json['displayName'] ?? 'friend').toString(),
      username: json['username'] as String?,
      avatarUrl: json['avatarUrl'] as String?,
      avatarEmoji: (json['avatarPreset'] ?? json['avatarEmoji']) as String?,
      relationship: (json['relationship'] ?? 'none').toString(),
    );
  }
}
