import 'package:flutter/foundation.dart';
import '../config/env.dart';
import '../services/storage_service.dart';

/// Manages local settings, server URL, demo-mode toggle, permissions, and power moves.
class SettingsProvider extends ChangeNotifier {
  SettingsProvider({StorageService? storage})
      : _storage = storage ?? StorageService();

  final StorageService _storage;

  String _apiBaseUrl = KendaEnv.defaultApiBaseUrl;
  bool _demoMode = true;
  bool _lockScreenTalk = true;
  bool _pullDownGhost = true;
  bool _liveSpeaker = true;
  bool _timedMuteEnabled = false;
  int _timedMuteMinutes = 60;
  bool _micPermission = true;
  bool _notifPermission = true;
  bool _bgPermission = false;
  bool _isDarkMode = true;
  String _wallpaperPreset = 'default';
  String _username = '';
  bool _loaded = false;

  String get apiBaseUrl => _apiBaseUrl;
  bool get demoMode => _demoMode;
  bool get lockScreenTalk => _lockScreenTalk;
  bool get pullDownGhost => _pullDownGhost;
  bool get liveSpeaker => _liveSpeaker;
  bool get timedMuteEnabled => _timedMuteEnabled;
  int get timedMuteMinutes => _timedMuteMinutes;
  bool get micPermission => _micPermission;
  bool get notifPermission => _notifPermission;
  bool get bgPermission => _bgPermission;
  bool get isDarkMode => _isDarkMode;
  String get wallpaperPreset => _wallpaperPreset;
  String get username => _username;
  bool get loaded => _loaded;

  Future<void> load() async {
    _apiBaseUrl = await _storage.getApiBaseUrl();
    _demoMode = await _storage.getDemoMode();
    _lockScreenTalk = await _storage.getLockScreenTalk();
    _pullDownGhost = await _storage.getPullDownGhost();
    _liveSpeaker = await _storage.getLiveSpeaker();
    _timedMuteEnabled = await _storage.getTimedMuteEnabled();
    _timedMuteMinutes = await _storage.getTimedMuteMinutes();
    _micPermission = await _storage.getMicPermission();
    _notifPermission = await _storage.getNotifPermission();
    _bgPermission = await _storage.getBgPermission();
    _isDarkMode = await _storage.getDarkMode();
    _wallpaperPreset = await _storage.getWallpaperPreset();
    _username = await _storage.getUsername();
    _loaded = true;
    notifyListeners();
  }

  /// Validates a server base URL. Returns an error message when invalid, or `null` when valid.
  static String? validateApiBaseUrl(String raw) {
    final normalized = raw.trim().replaceAll(RegExp(r'/+$'), '');
    if (normalized.isEmpty) return null; // empty resets to default
    final uri = Uri.tryParse(normalized);
    if (uri == null || uri.host.isEmpty) {
      return 'enter a valid url with host (e.g. http://10.0.2.2:4000)';
    }
    final scheme = uri.scheme.toLowerCase();
    if (scheme != 'http' && scheme != 'https') {
      return 'url must start with http:// or https://';
    }
    if (kReleaseMode && scheme != 'https') {
      return 'https:// is required in release builds';
    }
    return null;
  }

  Future<void> setApiBaseUrl(String url) async {
    final normalized = url.trim().replaceAll(RegExp(r'/+$'), '');
    final error = validateApiBaseUrl(normalized);
    if (error != null) {
      throw ArgumentError.value(url, 'url', error);
    }
    _apiBaseUrl = normalized.isEmpty ? KendaEnv.defaultApiBaseUrl : normalized;
    await _storage.setApiBaseUrl(_apiBaseUrl);
    notifyListeners();
  }

  Future<void> setDemoMode(bool value) async {
    _demoMode = value;
    await _storage.setDemoMode(value);
    notifyListeners();
  }

  Future<void> setLockScreenTalk(bool value) async {
    _lockScreenTalk = value;
    await _storage.setLockScreenTalk(value);
    notifyListeners();
  }

  Future<void> setPullDownGhost(bool value) async {
    _pullDownGhost = value;
    await _storage.setPullDownGhost(value);
    notifyListeners();
  }

  Future<void> setLiveSpeaker(bool value) async {
    _liveSpeaker = value;
    await _storage.setLiveSpeaker(value);
    notifyListeners();
  }

  Future<void> setTimedMuteEnabled(bool value) async {
    _timedMuteEnabled = value;
    await _storage.setTimedMuteEnabled(value);
    notifyListeners();
  }

  Future<void> setTimedMuteMinutes(int minutes) async {
    _timedMuteMinutes = minutes;
    await _storage.setTimedMuteMinutes(minutes);
    notifyListeners();
  }

  Future<void> setMicPermission(bool value) async {
    _micPermission = value;
    await _storage.setMicPermission(value);
    notifyListeners();
  }

  Future<void> setNotifPermission(bool value) async {
    _notifPermission = value;
    await _storage.setNotifPermission(value);
    notifyListeners();
  }

  Future<void> setBgPermission(bool value) async {
    _bgPermission = value;
    await _storage.setBgPermission(value);
    notifyListeners();
  }

  Future<void> setDarkMode(bool value) async {
    _isDarkMode = value;
    await _storage.setDarkMode(value);
    notifyListeners();
  }

  Future<void> setWallpaperPreset(String preset) async {
    _wallpaperPreset = preset;
    await _storage.setWallpaperPreset(preset);
    notifyListeners();
  }

  Future<void> setUsername(String value) async {
    _username = value;
    await _storage.setUsername(value);
    notifyListeners();
  }
}
