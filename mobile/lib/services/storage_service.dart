import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../config/env.dart';
import '../models/user.dart';

/// Persistent local storage backed by SharedPreferences.
class StorageService {
  StorageService([this._prefs]);

  SharedPreferences? _prefs;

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
  static const _kWallpaperPreset = 'kenda_wallpaper_preset';
  static const _kUsername = 'kenda_username';

  Future<SharedPreferences> get _instance async {
    return _prefs ??= await SharedPreferences.getInstance();
  }

  Future<String?> getToken() async => (await _instance).getString(_kToken);

  Future<void> setToken(String? token) async {
    final p = await _instance;
    if (token == null || token.isEmpty) {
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

  Future<String> getWallpaperPreset() async =>
      (await _instance).getString(_kWallpaperPreset) ?? 'default';
  Future<void> setWallpaperPreset(String v) async =>
      (await _instance).setString(_kWallpaperPreset, v);

  Future<String> getUsername() async =>
      (await _instance).getString(_kUsername) ?? '';
  Future<void> setUsername(String v) async =>
      (await _instance).setString(_kUsername, v);

  Future<void> clearSession() async {
    final p = await _instance;
    await p.remove(_kToken);
    await p.remove(_kUser);
    await p.remove(_kUsername);
  }
}
