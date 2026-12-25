import 'package:flutter/foundation.dart';

/// Environment configuration for the KENDA mobile client.
class KendaEnv {
  KendaEnv._();

  static const String appVersion = '1.1.10';
  static const int buildNumber = 596;

  /// Build-time override via `--dart-define=API_URL=http://192.168.1.10:4000`.
  static const String _envApiUrl = String.fromEnvironment('API_URL');

  /// Default API base URL tailored to the host platform.
  /// Matches ARCHITECTURE.md (`http://10.0.2.2:4000` on Android emulator,
  /// `http://127.0.0.1:4000` elsewhere), overridable in Settings.
  static String get defaultApiBaseUrl {
    if (_envApiUrl.isNotEmpty) {
      return _envApiUrl.replaceAll(RegExp(r'/+$'), '');
    }
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      return 'http://10.0.2.2:4000';
    }
    return 'http://127.0.0.1:4000';
  }

  /// Free public STUN servers (₹0 budget).
  static const List<Map<String, dynamic>> defaultIceServers = [
    {'urls': 'stun:stun.l.google.com:19302'},
    {'urls': 'stun:stun1.l.google.com:19302'},
  ];

  static const Duration apiTimeout = Duration(seconds: 4);
}
