import 'dart:convert';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../config/env.dart';
import '../models/mute.dart';
import '../models/user.dart';

/// Persistent local storage backed by FlutterSecureStorage (for auth tokens)
/// with clean fallback to SharedPreferences in tests / unsupported platforms.
class StorageService {
  StorageService([this._prefs, FlutterSecureStorage? secureStorage])
      : _secure = secureStorage ?? const FlutterSecureStorage();

  SharedPreferences? _prefs;
  final FlutterSecureStorage _secure;

  static const _kToken = 'kenda_auth_token';
  static const _kUser = 'kenda_cached_user';
  static const _kApiBaseUrl = 'kenda_api_base_url';
  static const _kDemoMode = 'kenda_demo_mode';
  static const _kLockScreenTalk = 'kenda_pm_lock_screen_talk';
  static const _kPullDownGhost = 'kenda_pm_pull_down_ghost';
  static const _kLiveSpeaker = 'kenda_pm_live_speaker';
  static const _kTimedMuteEnabled = 'kenda_pm_timed_mute_enabled';
  static const _kTimedMuteMinutes = 'kenda_pm_timed_mute_minutes';
  static const _kMicPermission = 'kenda_perm_mic';
  static const _kNotifPermission = 'kenda_perm_notif';
  static const _kBgPermission = 'kenda_perm_bg';
  static const _kDarkMode = 'kenda_dark_mode';
  static const _kThemeMode = 'kenda_theme_mode';
  static const _kAccentPreset = 'kenda_accent_preset';
  static const _kPttMode = 'kenda_ptt_mode';
  static const _kQuietHours = 'kenda_quiet_hours';
  static const _kWallpaperPreset = 'kenda_wallpaper_preset';
  static const _kUsername = 'kenda_username';

  Future<SharedPreferences> get _instance async {
    return _prefs ??= await SharedPreferences.getInstance();
  }

  Future<String?> getToken() async {
    try {
      final secureVal = await _secure.read(key: _kToken);
      if (secureVal != null && secureVal.isNotEmpty) return secureVal;
    } catch (_) {
      // Fallback to SharedPreferences on platforms without keyring/keystore or in widget tests.
    }
    return (await _instance).getString(_kToken);
  }

  Future<void> setToken(String? token) async {
    final p = await _instance;
    if (token == null || token.isEmpty) {
      try {
        await _secure.delete(key: _kToken);
      } catch (_) {}
      await p.remove(_kToken);
      return;
    }
    var storedSecurely = false;
    try {
      await _secure.write(key: _kToken, value: token);
      storedSecurely = true;
    } catch (_) {}
    if (storedSecurely) {
      await p.remove(_kToken);
    } else {
      await p.setString(_kToken, token);
    }
  }

  Future<KendaUser?> getCachedUser() async {
    final raw = (await _instance).getString(_kUser);
    if (raw == null || raw.isEmpty) return null;
    try {
      return KendaUser.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return null;
    }
  }

  Future<void> setCachedUser(KendaUser? user) async {
    final p = await _instance;
    if (user == null) {
      await p.remove(_kUser);
    } else {
      await p.setString(_kUser, jsonEncode(user.toJson()));
    }
  }

  Future<String> getApiBaseUrl() async {
    return (await _instance).getString(_kApiBaseUrl) ??
        KendaEnv.defaultApiBaseUrl;
  }

  Future<void> setApiBaseUrl(String url) async {
    final normalized = url.trim().replaceAll(RegExp(r'/+$'), '');
    await (await _instance).setString(
      _kApiBaseUrl,
      normalized.isEmpty ? KendaEnv.defaultApiBaseUrl : normalized,
    );
  }

  Future<bool> getDemoMode() async {
    return (await _instance).getBool(_kDemoMode) ?? true;
  }

  Future<void> setDemoMode(bool value) async {
    await (await _instance).setBool(_kDemoMode, value);
  }

  Future<bool> getBool(String key, {required bool fallback}) async {
    return (await _instance).getBool(key) ?? fallback;
  }

  Future<void> setBool(String key, bool value) async {
    await (await _instance).setBool(key, value);
  }

  Future<int> getInt(String key, {required int fallback}) async {
    return (await _instance).getInt(key) ?? fallback;
  }

  Future<void> setInt(String key, int value) async {
    await (await _instance).setInt(key, value);
  }

  // Typed power-move & permission helpers
  Future<bool> getLockScreenTalk() =>
      getBool(_kLockScreenTalk, fallback: true);
  Future<void> setLockScreenTalk(bool v) => setBool(_kLockScreenTalk, v);

  Future<bool> getPullDownGhost() =>
      getBool(_kPullDownGhost, fallback: true);
  Future<void> setPullDownGhost(bool v) => setBool(_kPullDownGhost, v);

  Future<bool> getLiveSpeaker() => getBool(_kLiveSpeaker, fallback: true);
  Future<void> setLiveSpeaker(bool v) => setBool(_kLiveSpeaker, v);

  Future<bool> getTimedMuteEnabled() =>
      getBool(_kTimedMuteEnabled, fallback: false);
  Future<void> setTimedMuteEnabled(bool v) => setBool(_kTimedMuteEnabled, v);

  Future<int> getTimedMuteMinutes() =>
      getInt(_kTimedMuteMinutes, fallback: 60);
  Future<void> setTimedMuteMinutes(int v) => setInt(_kTimedMuteMinutes, v);

  Future<bool> getMicPermission() => getBool(_kMicPermission, fallback: true);
  Future<void> setMicPermission(bool v) => setBool(_kMicPermission, v);

  Future<bool> getNotifPermission() =>
      getBool(_kNotifPermission, fallback: true);
  Future<void> setNotifPermission(bool v) => setBool(_kNotifPermission, v);

  Future<bool> getBgPermission() => getBool(_kBgPermission, fallback: false);
  Future<void> setBgPermission(bool v) => setBool(_kBgPermission, v);

  Future<bool> getDarkMode() => getBool(_kDarkMode, fallback: true);
  Future<void> setDarkMode(bool v) => setBool(_kDarkMode, v);

  Future<String> getThemeMode() async {
    final p = await _instance;
    final raw = p.getString(_kThemeMode);
    if (raw == 'dark' || raw == 'light' || raw == 'system') return raw!;
    final legacyDark = p.getBool(_kDarkMode) ?? true;
    return legacyDark ? 'dark' : 'light';
  }

  Future<void> setThemeMode(String mode) async {
    final p = await _instance;
    final normalized = (mode == 'light' || mode == 'system') ? mode : 'dark';
    await p.setString(_kThemeMode, normalized);
    await p.setBool(_kDarkMode, normalized != 'light');
  }

  Future<String> getAccentPreset() async =>
      (await _instance).getString(_kAccentPreset) ?? 'red';
  Future<void> setAccentPreset(String preset) async =>
      (await _instance).setString(_kAccentPreset, preset);

  Future<String> getPttMode() async =>
      (await _instance).getString(_kPttMode) ?? 'hold';
  Future<void> setPttMode(String mode) async =>
      (await _instance).setString(_kPttMode, mode == 'toggle' ? 'toggle' : 'hold');

  Future<QuietHoursConfig> getQuietHours() async {
    final raw = (await _instance).getString(_kQuietHours);
    if (raw == null || raw.isEmpty) return const QuietHoursConfig();
    try {
      return QuietHoursConfig.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return const QuietHoursConfig();
    }
  }

  Future<void> setQuietHours(QuietHoursConfig config) async {
    await (await _instance).setString(_kQuietHours, jsonEncode(config.toJson()));
  }

  Future<String> getWallpaperPreset() async =>
      (await _instance).getString(_kWallpaperPreset) ?? 'default';
  Future<void> setWallpaperPreset(String v) async =>
      (await _instance).setString(_kWallpaperPreset, v);

  Future<String> getUsername() async =>
      (await _instance).getString(_kUsername) ?? '';
  Future<void> setUsername(String v) async =>
      (await _instance).setString(_kUsername, v);

  Future<void> clearSession() async {
    try {
      await _secure.delete(key: _kToken);
    } catch (_) {}
    final p = await _instance;
    await p.remove(_kToken);
    await p.remove(_kUser);
    await p.remove(_kUsername);
  }
}
