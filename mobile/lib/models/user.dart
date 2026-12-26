enum AgeTier { unverified, teen, adult }

class KendaUser {
  const KendaUser({
    required this.id,
    required this.pin,
    required this.displayName,
    this.username,
    this.statusText,
    this.discoverableByUsername = true,
    this.avatarUrl,
    this.avatarColorHex,
    this.avatarEmoji,
    this.email,
    this.phone,
    this.authProvider = 'email',
    this.age,
    this.ageTier = AgeTier.unverified,
    this.isTeenMode = false,
    this.isDemo = false,
    this.createdAt,
  });

  final String id;
  final String pin;
  final String displayName;
  final String? username;
  final String? statusText;
  final bool discoverableByUsername;
  final String? avatarUrl;
  final String? avatarColorHex;
  final String? avatarEmoji;
  final String? email;
  final String? phone;
  final String authProvider;
  final int? age;
  final AgeTier ageTier;
  final bool isTeenMode;
  final bool isDemo;
  final DateTime? createdAt;

  KendaUser copyWith({
    String? id,
    String? pin,
    String? displayName,
    String? username,
    bool clearUsername = false,
    String? statusText,
    bool clearStatusText = false,
    bool? discoverableByUsername,
    String? avatarUrl,
    String? avatarColorHex,
    String? avatarEmoji,
    String? email,
    String? phone,
    String? authProvider,
    int? age,
    AgeTier? ageTier,
    bool? isTeenMode,
    bool? isDemo,
    DateTime? createdAt,
  }) {
    return KendaUser(
      id: id ?? this.id,
      pin: pin ?? this.pin,
      displayName: displayName ?? this.displayName,
      username: clearUsername ? null : (username ?? this.username),
      statusText: clearStatusText ? null : (statusText ?? this.statusText),
      discoverableByUsername:
          discoverableByUsername ?? this.discoverableByUsername,
      avatarUrl: avatarUrl ?? this.avatarUrl,
      avatarColorHex: avatarColorHex ?? this.avatarColorHex,
      avatarEmoji: avatarEmoji ?? this.avatarEmoji,
      email: email ?? this.email,
      phone: phone ?? this.phone,
      authProvider: authProvider ?? this.authProvider,
      age: age ?? this.age,
      ageTier: ageTier ?? this.ageTier,
      isTeenMode: isTeenMode ?? this.isTeenMode,
      isDemo: isDemo ?? this.isDemo,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  factory KendaUser.fromJson(Map<String, dynamic> json) {
    final tierStr = (json['ageTier'] as String?) ?? 'unverified';
    final tier = switch (tierStr) {
      'teen' => AgeTier.teen,
      'adult' => AgeTier.adult,
      _ => AgeTier.unverified,
    };
    return KendaUser(
      id: (json['id'] ?? '').toString(),
      pin: (json['pin'] ?? '').toString(),
      displayName: (json['displayName'] ?? 'friend').toString(),
      username: json['username'] as String?,
      statusText: json['statusText'] as String?,
      discoverableByUsername:
          (json['discoverableByUsername'] as bool?) ?? (tier != AgeTier.teen),
      avatarUrl: json['avatarUrl'] as String?,
      avatarColorHex:
          (json['avatarColor'] ?? json['avatarColorHex']) as String?,
      avatarEmoji: (json['avatarPreset'] ?? json['avatarEmoji']) as String?,
      email: json['email'] as String?,
      phone: json['phone'] as String?,
      authProvider: (json['authProvider'] ?? 'email').toString(),
      age: (json['age'] as num?)?.toInt(),
      ageTier: tier,
      isTeenMode: (json['isTeenMode'] as bool?) ?? (tier == AgeTier.teen),
      isDemo: (json['isDemo'] as bool?) ?? false,
      createdAt: json['createdAt'] != null
          ? DateTime.tryParse(json['createdAt'].toString())
          : null,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'pin': pin,
        'displayName': displayName,
        'username': username,
        'statusText': statusText,
        'discoverableByUsername': discoverableByUsername,
        'avatarUrl': avatarUrl,
        'avatarColor': avatarColorHex,
        'avatarPreset': avatarEmoji,
        'email': email,
        'phone': phone,
        'authProvider': authProvider,
        'age': age,
        'ageTier': ageTier.name,
        'isTeenMode': isTeenMode,
        'isDemo': isDemo,
        'createdAt': createdAt?.toIso8601String(),
      };
}

class AuthSession {
  const AuthSession({
    required this.token,
    required this.user,
    this.isNewUser = false,
    this.demoMode = false,
    this.notice,
  });

  final String token;
  final KendaUser user;
  final bool isNewUser;
  final bool demoMode;
  final String? notice;
}
