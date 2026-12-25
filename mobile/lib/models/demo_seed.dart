import '../models/friend.dart';
import '../models/user.dart';

/// Canonical demo users seeded to match ARCHITECTURE.md §7 for graceful offline/demo fallback.
class DemoSeed {
  DemoSeed._();

  static const KendaUser primaryUser = KendaUser(
    id: 'demo-kunjila',
    pin: 'K9X-4M2',
    displayName: 'Kunjila',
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
      avatarColorHex: '#D80000',
      avatarEmoji: '🎧',
      presence: PresenceStatus.online,
      lastSeenAt: DateTime.now(),
    ),
    KendaFriend(
      id: 'demo-dev',
      pin: 'D2V-7L3',
      displayName: 'Dev',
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
      avatarEmoji: '✨',
      relationship: 'none',
    ),
    LookupResult(
      id: 'demo-leo',
      pin: 'L7O-6R5',
      displayName: 'Leo',
      avatarEmoji: '🎮',
      relationship: 'none',
    ),
    LookupResult(
      id: 'demo-ponkra',
      pin: 'M8P-2K4',
      displayName: 'Ponkra',
      avatarEmoji: '🌊',
      relationship: 'incoming_pending',
    ),
    LookupResult(
      id: 'demo-devi',
      pin: 'D4V-9Q1',
      displayName: 'Devi',
      avatarEmoji: '🎧',
      relationship: 'friend',
    ),
    LookupResult(
      id: 'demo-dev',
      pin: 'D2V-7L3',
      displayName: 'Dev',
      avatarEmoji: '🔥',
      relationship: 'friend',
    ),
  ];

  static String normalizePin(String input) {
    final cleaned =
        input.toUpperCase().replaceAll(RegExp(r'[^A-Z0-9]'), '');
    if (cleaned.length <= 3) return cleaned;
    final trimmed = cleaned.length > 6 ? cleaned.substring(0, 6) : cleaned;
    return '${trimmed.substring(0, 3)}-${trimmed.substring(3)}';
  }
}
