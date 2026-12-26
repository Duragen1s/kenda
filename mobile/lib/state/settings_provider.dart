import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import '../config/env.dart';
import '../models/mute.dart';
import '../services/storage_service.dart';

/// Manages local settings, server URL, theme/accent personalization, PTT mode,
/// quiet hours, permissions, and power moves.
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
  String _themeModePref = 'dark'; // 'dark' | 'light' | 'system'
  String _accentPreset = 'red'; // 'red' | 'blue' | 'emerald' | 'purple' | 'amber'
  String _pttMode = 'hold'; // 'hold' | 'toggle'
  QuietHoursConfig _quietHours = const QuietHoursConfig();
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
  String get themeModePref => _themeModePref;
  bool get isDarkMode => _themeModePref != 'light';
  ThemeMode get themeMode => switch (_themeModePref) {
        'light' => ThemeMode.light,
        'system' => ThemeMode.system,
        _ => ThemeMode.dark,
      };
  String get accentPreset => _accentPreset;
  String get pttMode => _pttMode;
  bool get isTapToTogglePtt => _pttMode == 'toggle';
  QuietHoursConfig get quietHours => _quietHours;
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
    _themeModePref = await _storage.getThemeMode();
    _accentPreset = await _storage.getAccentPreset();
    _pttMode = await _storage.getPttMode();
    _quietHours = await _storage.getQuietHours();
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

  Future<void> setThemeModePref(String mode) async {
    final normalized = (mode == 'light' || mode == 'system') ? mode : 'dark';
    _themeModePref = normalized;
    await _storage.setThemeMode(normalized);
    notifyListeners();
  }

  Future<void> setDarkMode(bool value) async {
    await setThemeModePref(value ? 'dark' : 'light');
  }

  Future<void> setAccentPreset(String preset) async {
    _accentPreset = preset;
    await _storage.setAccentPreset(preset);
    notifyListeners();
  }

  Future<void> setPttMode(String mode) async {
    _pttMode = mode == 'toggle' ? 'toggle' : 'hold';
    await _storage.setPttMode(_pttMode);
    notifyListeners();
  }

  Future<void> setQuietHours(QuietHoursConfig config) async {
    _quietHours = config;
    await _storage.setQuietHours(config);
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
