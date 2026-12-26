/// Named routes for all 19 KENDA screens matching ARCHITECTURE.md.
class AppRoutes {
  AppRoutes._();

  static const String welcome = '/'; // 01
  static const String addFirstFriend = '/onboarding/add-first-friend'; // 02
  static const String home = '/home'; // 03
  static const String friendsDrawer = '/friends'; // 04
  static const String lockedPreview = '/live-activity-preview'; // 05
  static const String settings = '/settings'; // 06
  static const String signIn = '/auth/select'; // 07
  static const String emailPhoneAuth = '/auth/contact'; // 08
  static const String addFriendPin = '/friends/add'; // 09
  static const String incomingRequest = '/requests'; // 10
  static const String liveCall = '/call'; // 11
  static const String friendOptions = '/friends/options'; // 12
  static const String enterAge = '/onboarding/age'; // 12
  static const String editProfile = '/settings/profile'; // 13
  static const String powerMoves = '/settings/power-moves'; // 14
  static const String legalStuff = '/settings/legal'; // 15
  static const String sendFeedback = '/settings/feedback'; // 16
  static const String dangerZone = '/settings/danger-zone'; // 17
  static const String verifyOtp = '/auth/verify'; // 18
  static const String chooseUsername = '/onboarding/username'; // 19 (new)
}
