class QuietHoursConfig {
  const QuietHoursConfig({
    this.enabled = false,
    this.startHour = 23,
    this.startMinute = 0,
    this.endHour = 7,
    this.endMinute = 0,
    this.tzOffsetMinutes = 0,
  });

  final bool enabled;
  final int startHour;
  final int startMinute;
  final int endHour;
  final int endMinute;
  final int tzOffsetMinutes;

  String get startFormatted =>
      '${startHour.toString().padLeft(2, '0')}:${startMinute.toString().padLeft(2, '0')}';

  String get endFormatted =>
      '${endHour.toString().padLeft(2, '0')}:${endMinute.toString().padLeft(2, '0')}';

  QuietHoursConfig copyWith({
    bool? enabled,
    int? startHour,
    int? startMinute,
    int? endHour,
    int? endMinute,
    int? tzOffsetMinutes,
  }) {
    return QuietHoursConfig(
      enabled: enabled ?? this.enabled,
      startHour: startHour ?? this.startHour,
      startMinute: startMinute ?? this.startMinute,
      endHour: endHour ?? this.endHour,
      endMinute: endMinute ?? this.endMinute,
      tzOffsetMinutes: tzOffsetMinutes ?? this.tzOffsetMinutes,
    );
  }

  factory QuietHoursConfig.fromJson(Map<String, dynamic> json) {
    return QuietHoursConfig(
      enabled: (json['enabled'] as bool?) ?? false,
      startHour: (json['startHour'] as num?)?.toInt() ?? 23,
      startMinute: (json['startMinute'] as num?)?.toInt() ?? 0,
      endHour: (json['endHour'] as num?)?.toInt() ?? 7,
      endMinute: (json['endMinute'] as num?)?.toInt() ?? 0,
      tzOffsetMinutes: (json['tzOffsetMinutes'] as num?)?.toInt() ?? 0,
    );
  }

  Map<String, dynamic> toJson() => {
        'enabled': enabled,
        'startHour': startHour,
        'startMinute': startMinute,
        'endHour': endHour,
        'endMinute': endMinute,
        'tzOffsetMinutes': tzOffsetMinutes,
      };
}

class MuteState {
  const MuteState({
    this.active = false,
    this.expiresAt,
  });

  final bool active;
  final DateTime? expiresAt;

  bool get isCurrentlyActive {
    if (!active) return false;
    if (expiresAt == null) return true;
    return expiresAt!.isAfter(DateTime.now());
  }

  String get remainingLabel {
    if (!isCurrentlyActive) return 'off';
    if (expiresAt == null) return 'forever';
    final diff = expiresAt!.difference(DateTime.now());
    if (diff.inMinutes < 1) return '<1m';
    if (diff.inHours < 1) return '${diff.inMinutes}m';
    if (diff.inHours < 24) return '${diff.inHours}h';
    return '${diff.inDays}d';
  }

  factory MuteState.fromJson(Map<String, dynamic> json) {
    return MuteState(
      active: (json['active'] as bool?) ?? false,
      expiresAt: json['expiresAt'] != null
          ? DateTime.tryParse(json['expiresAt'].toString())
          : null,
    );
  }
}

class MutePreset {
  const MutePreset({
    required this.label,
    required this.shortLabel,
    required this.minutes,
  });

  final String label;
  final String shortLabel;
  /// `null` represents "forever".
  final int? minutes;

  static const List<MutePreset> friendSheetPresets = [
    MutePreset(label: '15m', shortLabel: '15m', minutes: 15),
    MutePreset(label: '1 hour', shortLabel: '1h', minutes: 60),
    MutePreset(label: '4 hours', shortLabel: '4h', minutes: 240),
    MutePreset(label: '24 hours', shortLabel: '24h', minutes: 1440),
    MutePreset(label: 'forever ☠️', shortLabel: 'forever', minutes: null),
  ];

  static const List<MutePreset> powerMovePresets = [
    MutePreset(label: '1h', shortLabel: '1h', minutes: 60),
    MutePreset(label: '2h', shortLabel: '2h', minutes: 120),
    MutePreset(label: '8h', shortLabel: '8h', minutes: 480),
    MutePreset(label: '24h', shortLabel: '24h', minutes: 1440),
  ];
}
