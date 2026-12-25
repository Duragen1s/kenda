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
