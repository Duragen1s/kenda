enum CallPhase { idle, ringing, connecting, live, ended, ghosted }

enum PttStatus { idle, speaking, receiving, mutedBlocked }

class ActiveCallState {
  const ActiveCallState({
    this.callId,
    this.peerId,
    this.peerName,
    this.peerPin,
    this.peerAvatarUrl,
    this.phase = CallPhase.idle,
    this.isIncoming = false,
    this.micMuted = false,
    this.speakerOn = true,
    this.isReplying = false,
    this.elapsed = Duration.zero,
    this.peerSpeaking = false,
    this.statusNote,
  });

  final String? callId;
  final String? peerId;
  final String? peerName;
  final String? peerPin;
  final String? peerAvatarUrl;
  final CallPhase phase;
  final bool isIncoming;
  final bool micMuted;
  final bool speakerOn;
  final bool isReplying;
  final Duration elapsed;
  final bool peerSpeaking;
  final String? statusNote;

  ActiveCallState copyWith({
    String? callId,
    String? peerId,
    String? peerName,
    String? peerPin,
    String? peerAvatarUrl,
    CallPhase? phase,
    bool? isIncoming,
    bool? micMuted,
    bool? speakerOn,
    bool? isReplying,
    Duration? elapsed,
    bool? peerSpeaking,
    String? statusNote,
    bool clearNote = false,
  }) {
    return ActiveCallState(
      callId: callId ?? this.callId,
      peerId: peerId ?? this.peerId,
      peerName: peerName ?? this.peerName,
      peerPin: peerPin ?? this.peerPin,
      peerAvatarUrl: peerAvatarUrl ?? this.peerAvatarUrl,
      phase: phase ?? this.phase,
      isIncoming: isIncoming ?? this.isIncoming,
      micMuted: micMuted ?? this.micMuted,
      speakerOn: speakerOn ?? this.speakerOn,
      isReplying: isReplying ?? this.isReplying,
      elapsed: elapsed ?? this.elapsed,
      peerSpeaking: peerSpeaking ?? this.peerSpeaking,
      statusNote: clearNote ? null : (statusNote ?? this.statusNote),
    );
  }

  String get formattedTimer {
    final m = elapsed.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = elapsed.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$m:$s';
  }
}
