import 'activity_event.dart';
import 'friend.dart';
import 'user.dart';

/// Canonical demo users seeded to match ARCHITECTURE.md §7 for graceful offline/demo fallback.
class DemoSeed {
  DemoSeed._();

  static const KendaUser primaryUser = KendaUser(
    id: 'demo-kunjila',
    pin: 'K9X-4M2',
    displayName: 'Kunjila',
    username: 'kunjila',
    statusText: 'down to talk',
    discoverableByUsername: true,
    email: 'kunjila@kenda.local',
    avatarColorHex: '#7C3AED',
    avatarEmoji: '⚡',
    authProvider: 'demo_google',
    age: 22,
    ageTier: AgeTier.adult,
    isTeenMode: false,
    isDemo: true,
  );

  static final List<KendaFriend> initialFriends = [
    KendaFriend(
      id: 'demo-devi',
      pin: 'D4V-9Q1',
      displayName: 'Devi',
      username: 'devi',
      statusText: 'walking home',
      isFavorite: true,
      avatarColorHex: '#D80000',
      avatarEmoji: '🎧',
      presence: PresenceStatus.online,
      lastSeenAt: DateTime.now(),
    ),
    KendaFriend(
      id: 'demo-dev',
      pin: 'D2V-7L3',
      displayName: 'Dev',
      username: 'dev',
      statusText: 'in the studio',
      isFavorite: false,
      avatarColorHex: '#0A84FF',
      avatarEmoji: '🔥',
      presence: PresenceStatus.offline,
      lastSeenAt: DateTime.now().subtract(const Duration(minutes: 18)),
    ),
  ];

  static final List<FriendRequestItem> initialIncomingRequests = [
    FriendRequestItem(
      id: 'demo-req-ponkra',
      userId: 'demo-ponkra',
      pin: 'M8P-2K4',
      displayName: 'Ponkra',
      username: 'ponkra',
      avatarEmoji: '🌊',
      status: 'pending',
      createdAt: DateTime.now().subtract(const Duration(minutes: 12)),
    ),
  ];

  static const List<LookupResult> discoverableUsers = [
    LookupResult(
      id: 'demo-maya',
      pin: 'M5Y-3N8',
      displayName: 'Maya',
      username: 'maya',
      avatarEmoji: '✨',
      relationship: 'none',
    ),
    LookupResult(
      id: 'demo-leo',
      pin: 'L7O-6R5',
      displayName: 'Leo',
      username: 'leo',
      avatarEmoji: '🎮',
      relationship: 'none',
    ),
    LookupResult(
      id: 'demo-ponkra',
      pin: 'M8P-2K4',
      displayName: 'Ponkra',
      username: 'ponkra',
      avatarEmoji: '🌊',
      relationship: 'incoming_pending',
    ),
    LookupResult(
      id: 'demo-devi',
      pin: 'D4V-9Q1',
      displayName: 'Devi',
      username: 'devi',
      avatarEmoji: '🎧',
      relationship: 'friend',
    ),
    LookupResult(
      id: 'demo-dev',
      pin: 'D2V-7L3',
      displayName: 'Dev',
      username: 'dev',
      avatarEmoji: '🔥',
      relationship: 'friend',
    ),
  ];

  static const Set<String> takenDemoUsernames = {
    'admin',
    'kenda',
    'support',
    'devi',
    'dev',
    'maya',
    'leo',
  };

  static List<ActivityEvent> initialActivity() {
    final now = DateTime.now();
    return [
      ActivityEvent(
        id: 'demo-act-1',
        type: ActivityEventType.pttPing,
        peerId: 'demo-devi',
        peerName: 'Devi',
        peerPin: 'D4V-9Q1',
        peerUsername: 'devi',
        peerEmoji: '🎧',
        createdAt: now.subtract(const Duration(minutes: 6)),
      ),
      ActivityEvent(
        id: 'demo-act-2',
        type: ActivityEventType.emojiPing,
        peerId: 'demo-devi',
        peerName: 'Devi',
        peerPin: 'D4V-9Q1',
        peerUsername: 'devi',
        peerEmoji: '🎧',
        emoji: '👋',
        createdAt: now.subtract(const Duration(minutes: 14)),
      ),
      ActivityEvent(
        id: 'demo-act-3',
        type: ActivityEventType.callCompleted,
        peerId: 'demo-dev',
        peerName: 'Dev',
        peerPin: 'D2V-7L3',
        peerUsername: 'dev',
        peerEmoji: '🔥',
        durationSec: 185,
        createdAt: now.subtract(const Duration(hours: 2)),
      ),
      ActivityEvent(
        id: 'demo-act-4',
        type: ActivityEventType.callMissed,
        peerId: 'demo-dev',
        peerName: 'Dev',
        peerPin: 'D2V-7L3',
        peerUsername: 'dev',
        peerEmoji: '🔥',
        createdAt: now.subtract(const Duration(hours: 5)),
      ),
      ActivityEvent(
        id: 'demo-act-5',
        type: ActivityEventType.friendAccepted,
        peerId: 'demo-devi',
        peerName: 'Devi',
        peerPin: 'D4V-9Q1',
        peerUsername: 'devi',
        peerEmoji: '🎧',
        createdAt: now.subtract(const Duration(days: 1)),
      ),
    ];
  }

  static List<AuthSessionItem> initialSessions() {
    final now = DateTime.now();
    return [
      AuthSessionItem(
        id: 'demo-sess-current',
        label: 'this device · kenda app',
        createdAt: now.subtract(const Duration(minutes: 30)),
        expiresAt: now.add(const Duration(days: 29)),
        isCurrent: true,
      ),
      AuthSessionItem(
        id: 'demo-sess-web',
        label: 'kenda web · linux desktop',
        createdAt: now.subtract(const Duration(days: 3)),
        expiresAt: now.add(const Duration(days: 27)),
        isCurrent: false,
      ),
    ];
  }

  static String normalizePin(String input) {
    final cleaned =
        input.toUpperCase().replaceAll(RegExp(r'[^A-Z0-9]'), '');
    if (cleaned.length <= 3) return cleaned;
    final trimmed = cleaned.length > 6 ? cleaned.substring(0, 6) : cleaned;
    return '${trimmed.substring(0, 3)}-${trimmed.substring(3)}';
  }
}
