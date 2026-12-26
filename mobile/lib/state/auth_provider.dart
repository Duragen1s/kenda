import 'package:flutter/foundation.dart';
import '../config/env.dart';
import '../models/activity_event.dart';
import '../models/demo_seed.dart';
import '../models/user.dart';
import '../services/api_client.dart';
import '../services/signaling_service.dart';
import '../services/storage_service.dart';

class OtpRequestResult {
  const OtpRequestResult({
    required this.sent,
    required this.channel,
    required this.target,
    this.devOtp,
    this.resendAfterSeconds = 60,
    this.usingDemoFallback = false,
  });

  final bool sent;
  final String channel;
  final String target;
  final String? devOtp;
  final int resendAfterSeconds;
  final bool usingDemoFallback;
}

class UsernameCheckResult {
  const UsernameCheckResult({
    required this.username,
    required this.valid,
    required this.available,
    this.reason,
    this.suggestions = const [],
  });

  final String username;
  final bool valid;
  final bool available;
  final String? reason;
  final List<String> suggestions;
}

/// Manages session auth, OTP flow, demo OAuth, age gate, username check,
/// profile edit, sessions, PIN rotation, data export, feedback, and logout/delete.
class AuthProvider extends ChangeNotifier {
  AuthProvider({
    required this.api,
    required this.signaling,
    StorageService? storage,
  }) : _storage = storage ?? StorageService();

  final KendaApiClient api;
  final SignalingService signaling;
  final StorageService _storage;

  KendaUser? _user;
  String? _token;
  bool _isDemoActive = false;
  bool _isDemoOauthSession = false;
  bool _loading = false;
  String? _lastError;
  List<AuthSessionItem> _sessions = [];

  // Pending OTP flow context (screen 08 -> 19)
  String _pendingChannel = 'email';
  String _pendingTarget = '';
  String? _pendingDevOtp;

  KendaUser? get user => _user;
  String? get token => _token;
  bool get isAuthenticated => _user != null && _token != null;
  bool get isDemoActive => _isDemoActive;
  bool get isDemoOauthSession => _isDemoOauthSession;
  bool get loading => _loading;
  String? get lastError => _lastError;
  List<AuthSessionItem> get sessions => List.unmodifiable(_sessions);

  String get pendingChannel => _pendingChannel;
  String get pendingTarget => _pendingTarget;
  String? get pendingDevOtp => _pendingDevOtp;

  /// Ensures we have a user for direct route previews/demo inspection.
  KendaUser get currentOrDemoUser => _user ?? DemoSeed.primaryUser;

  bool get _isLive =>
      !_isDemoActive && _token != null && !_token!.startsWith('demo-');

  Future<void> restoreSession() async {
    _token = await _storage.getToken();
    _user = await _storage.getCachedUser();
    if (_token != null && _token!.isNotEmpty) {
      api.updateToken(_token);
      if (_token!.startsWith('demo-')) {
        _isDemoActive = true;
      } else {
        try {
          final res = await api.me();
          final u = res['user'];
          if (u is Map<String, dynamic>) {
            _user = KendaUser.fromJson(u);
            await _storage.setCachedUser(_user);
            signaling.connect(baseUrl: api.baseUrl, token: _token!);
          }
        } on ApiException catch (e) {
          if (e.isNetworkError) {
            _lastError = 'server unreachable — using cached session';
          } else {
            await _clearLocalSession();
          }
        }
      }
    }
    notifyListeners();
  }

  Future<OtpRequestResult> requestOtp({
    required String channel,
    required String target,
    required bool preferDemo,
  }) async {
    _loading = true;
    _lastError = null;
    notifyListeners();

    final normalizedTarget = target.trim().toLowerCase();
    _pendingChannel = channel;
    _pendingTarget = normalizedTarget;

    try {
      if (!preferDemo) {
        final res = await api.requestOtp(
          channel: channel,
          target: normalizedTarget,
        );
        final devOtp = res['devOtp']?.toString();
        _pendingDevOtp = devOtp;
        _isDemoActive = false;
        return OtpRequestResult(
          sent: true,
          channel: channel,
          target: normalizedTarget,
          devOtp: devOtp,
          resendAfterSeconds:
              (res['resendAfterSeconds'] as num?)?.toInt() ?? 60,
        );
      }
    } on ApiException catch (e) {
      if (!e.isNetworkError) {
        _lastError = e.message;
        _loading = false;
        notifyListeners();
        rethrow;
      }
    } finally {
      _loading = false;
      notifyListeners();
    }

    // Graceful offline/demo fallback
    _isDemoActive = true;
    _pendingDevOtp = '482910';
    return OtpRequestResult(
      sent: true,
      channel: channel,
      target: normalizedTarget,
      devOtp: _pendingDevOtp,
      resendAfterSeconds: 60,
      usingDemoFallback: true,
    );
  }

  Future<KendaUser> verifyOtp({
    required String code,
    required bool preferDemo,
  }) async {
    _loading = true;
    _lastError = null;
    notifyListeners();

    try {
      if (!preferDemo && !_isDemoActive) {
        final res = await api.verifyOtp(
          channel: _pendingChannel,
          target: _pendingTarget,
          code: code.trim(),
        );
        final tok = (res['token'] ?? '').toString();
        final u = KendaUser.fromJson(res['user'] as Map<String, dynamic>);
        await _persistSession(tok, u, demo: false);
        return u;
      }
    } on ApiException catch (e) {
      if (!e.isNetworkError) {
        _lastError = e.message;
        _loading = false;
        notifyListeners();
        rethrow;
      }
    } finally {
      _loading = false;
      notifyListeners();
    }

    final cleaned = code.trim();
    if (cleaned.length != 6 || !RegExp(r'^\d{6}$').hasMatch(cleaned)) {
      _lastError = 'enter a valid 6-digit code';
      notifyListeners();
      throw const ApiException(
        code: 'INVALID_OTP',
        message: 'enter a valid 6-digit code',
        statusCode: 401,
      );
    }

    final u = DemoSeed.primaryUser.copyWith(
      email: _pendingChannel == 'email'
          ? _pendingTarget
          : DemoSeed.primaryUser.email,
      phone: _pendingChannel == 'phone' ? _pendingTarget : null,
      authProvider: _pendingChannel,
      age: null,
      ageTier: AgeTier.unverified,
      isTeenMode: false,
    );
    await _persistSession(
      'demo-token-${DateTime.now().millisecondsSinceEpoch}',
      u,
      demo: true,
    );
    return u;
  }

  Future<KendaUser> signInDemoOAuth({
    required String provider,
    required bool preferDemo,
  }) async {
    _loading = true;
    _lastError = null;
    notifyListeners();

    try {
      if (!preferDemo) {
        final res = await api.demoOAuth(
          provider: provider,
          email: DemoSeed.primaryUser.email,
          displayName: DemoSeed.primaryUser.displayName,
        );
        final tok = (res['token'] ?? '').toString();
        final u = KendaUser.fromJson(res['user'] as Map<String, dynamic>);
        await _persistSession(
          tok,
          u,
          demo: false,
          demoOauthSession: res['demoMode'] == true,
        );
        return u;
      }
    } on ApiException catch (e) {
      if (!e.isNetworkError) {
        _lastError = e.message;
        _loading = false;
        notifyListeners();
        rethrow;
      }
    } finally {
      _loading = false;
      notifyListeners();
    }

    final u = DemoSeed.primaryUser.copyWith(authProvider: 'demo_$provider');
    await _persistSession('demo-token-$provider', u, demo: true);
    return u;
  }

  /// Age gate enforcement: `<13` blocked, `13..17` teen mode, `18..120` adult.
  Future<KendaUser> submitAge(int age) async {
    if (age < 13) {
      const err = ApiException(
        code: 'AGE_RESTRICTED',
        message: 'sorry, you must be 13 or older to continue',
        statusCode: 403,
      );
      _lastError = err.message;
      notifyListeners();
      throw err;
    }
    if (age > 120) {
      const err = ApiException(
        code: 'VALIDATION_ERROR',
        message: 'please enter a valid age',
        statusCode: 400,
      );
      _lastError = err.message;
      notifyListeners();
      throw err;
    }

    if (_isLive) {
      try {
        final res = await api.updateAge(age);
        final updated = KendaUser.fromJson(res['user'] as Map<String, dynamic>);
        _user = updated;
        await _storage.setCachedUser(updated);
        _lastError = null;
        notifyListeners();
        return updated;
      } on ApiException catch (e) {
        if (!e.isNetworkError) {
          _lastError = e.message;
          notifyListeners();
          rethrow;
        }
        _isDemoActive = true;
      }
    }

    final base = currentOrDemoUser;
    final isTeen = age < 18;
    final updated = base.copyWith(
      age: age,
      ageTier: isTeen ? AgeTier.teen : AgeTier.adult,
      isTeenMode: isTeen,
      discoverableByUsername: !isTeen,
    );
    _user = updated;
    _token ??= 'demo-token-local';
    await _storage.setCachedUser(updated);
    _lastError = null;
    notifyListeners();
    return updated;
  }

  /// Live server username availability check with offline demo fallback.
  Future<UsernameCheckResult> checkUsername(String raw) async {
    final normalized = raw.trim().toLowerCase().replaceFirst(RegExp(r'^@+'), '');
    final valid = RegExp(r'^[a-z0-9_]{3,24}$').hasMatch(normalized);
    if (!valid) {
      return UsernameCheckResult(
        username: normalized,
        valid: false,
        available: false,
        reason: 'use 3–24 lowercase letters, numbers, or underscores',
      );
    }

    if (_isLive) {
      try {
        final res = await api.checkUsername(normalized);
        final rawSuggestions = (res['suggestions'] as List?) ?? const [];
        return UsernameCheckResult(
          username: (res['username'] ?? normalized).toString(),
          valid: (res['valid'] as bool?) ?? true,
          available: (res['available'] as bool?) ?? false,
          reason: res['reason'] as String?,
          suggestions: rawSuggestions.map((e) => e.toString()).toList(),
        );
      } on ApiException catch (e) {
        if (!e.isNetworkError) rethrow;
        _isDemoActive = true;
      }
    }

    final isMine = currentOrDemoUser.username?.toLowerCase() == normalized;
    final taken = !isMine && DemoSeed.takenDemoUsernames.contains(normalized);
    return UsernameCheckResult(
      username: normalized,
      valid: true,
      available: !taken,
      reason: taken ? 'already taken' : null,
      suggestions: taken
          ? ['${normalized}_1', '${normalized}_24', 'its_$normalized']
          : const [],
    );
  }

  /// Updates profile fields independently so editing `displayName` never sends `username`,
  /// and editing `username` never erases `displayName`.
  Future<KendaUser> updateProfile({
    String? displayName,
    String? username,
    String? statusText,
    bool? discoverableByUsername,
    String? avatarColorHex,
    String? avatarEmoji,
  }) async {
    String? trimmedName;
    if (displayName != null) {
      trimmedName = displayName.trim();
      if (trimmedName.isEmpty || trimmedName.length > 28) {
        throw const ApiException(
          code: 'VALIDATION_ERROR',
          message: 'name must be 1 to 28 characters',
          statusCode: 400,
        );
      }
    }

    String? normalizedUsername;
    if (username != null) {
      normalizedUsername =
          username.trim().toLowerCase().replaceFirst(RegExp(r'^@+'), '');
      if (!RegExp(r'^[a-z0-9_]{3,24}$').hasMatch(normalizedUsername)) {
        throw const ApiException(
          code: 'VALIDATION_ERROR',
          message: 'use 3–24 lowercase letters, numbers, or underscores',
          statusCode: 400,
        );
      }
    }

    String? trimmedStatus;
    if (statusText != null) {
      trimmedStatus = statusText.trim();
      if (trimmedStatus.length > 80) {
        trimmedStatus = trimmedStatus.substring(0, 80);
      }
    }

    if (_isLive) {
      try {
        final res = await api.updateProfile(
          displayName: trimmedName,
          username: normalizedUsername,
          statusText: trimmedStatus,
          discoverableByUsername: discoverableByUsername,
          avatarColor: avatarColorHex,
          avatarPreset: avatarEmoji,
        );
        final updated = KendaUser.fromJson(res['user'] as Map<String, dynamic>);
        _user = updated.copyWith(
          avatarColorHex: updated.avatarColorHex ??
              avatarColorHex ??
              _user?.avatarColorHex,
          avatarEmoji:
              updated.avatarEmoji ?? avatarEmoji ?? _user?.avatarEmoji,
        );
        await _storage.setCachedUser(_user);
        notifyListeners();
        return _user!;
      } on ApiException catch (e) {
        if (!e.isNetworkError) rethrow;
        _isDemoActive = true;
      }
    }

    final base = currentOrDemoUser;
    final updated = base.copyWith(
      displayName: trimmedName ?? base.displayName,
      username: normalizedUsername ?? base.username,
      statusText: trimmedStatus ?? base.statusText,
      discoverableByUsername:
          discoverableByUsername ?? base.discoverableByUsername,
      avatarColorHex: avatarColorHex ?? base.avatarColorHex,
      avatarEmoji: avatarEmoji ?? base.avatarEmoji,
    );
    _user = updated;
    await _storage.setCachedUser(updated);
    notifyListeners();
    return updated;
  }

  Future<KendaUser> rotatePin() async {
    if (_isLive) {
      try {
        final res = await api.rotatePin();
        final updated = KendaUser.fromJson(res['user'] as Map<String, dynamic>);
        _user = updated;
        await _storage.setCachedUser(updated);
        notifyListeners();
        return updated;
      } on ApiException catch (e) {
        if (!e.isNetworkError) rethrow;
        _isDemoActive = true;
      }
    }

    const chars = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
    final seed = DateTime.now().microsecondsSinceEpoch;
    String pick(int i) => chars[(seed ~/ (i + 1) + i * 7) % chars.length];
    final nextPin =
        '${pick(1)}${pick(2)}${pick(3)}-${pick(4)}${pick(5)}${pick(6)}';
    final updated = currentOrDemoUser.copyWith(pin: nextPin);
    _user = updated;
    await _storage.setCachedUser(updated);
    notifyListeners();
    return updated;
  }

  Future<Map<String, dynamic>> exportMyData() async {
    if (_isLive) {
      try {
        return await api.exportMyData();
      } on ApiException catch (e) {
        if (!e.isNetworkError) rethrow;
        _isDemoActive = true;
      }
    }
    final u = currentOrDemoUser;
    return {
      'exportedAt': DateTime.now().toIso8601String(),
      'demoMode': true,
      'note': 'audio is never recorded or stored by kenda',
      'user': {
        'id': u.id,
        'pin': u.pin,
        'displayName': u.displayName,
        'username': u.username,
        'statusText': u.statusText,
        'discoverableByUsername': u.discoverableByUsername,
        'ageTier': u.ageTier.name,
      },
    };
  }

  Future<List<AuthSessionItem>> fetchSessions() async {
    if (_isLive) {
      try {
        final res = await api.getSessions();
        final raw = (res['sessions'] as List?) ?? const [];
        _sessions = raw
            .whereType<Map<String, dynamic>>()
            .map(AuthSessionItem.fromJson)
            .toList();
        notifyListeners();
        return _sessions;
      } on ApiException catch (e) {
        if (!e.isNetworkError) rethrow;
        _isDemoActive = true;
      }
    }
    if (_sessions.isEmpty) {
      _sessions = DemoSeed.initialSessions();
    }
    notifyListeners();
    return _sessions;
  }

  Future<void> revokeSession(String sessionId) async {
    if (_isLive) {
      try {
        await api.revokeSession(sessionId);
      } on ApiException catch (e) {
        if (!e.isNetworkError) rethrow;
        _isDemoActive = true;
      }
    }
    _sessions = _sessions.where((s) => s.id != sessionId).toList();
    notifyListeners();
  }

  Future<void> revokeOtherSessions() async {
    if (_isLive) {
      try {
        await api.revokeOtherSessions();
      } on ApiException catch (e) {
        if (!e.isNetworkError) rethrow;
        _isDemoActive = true;
      }
    }
    _sessions = _sessions.where((s) => s.isCurrent).toList();
    notifyListeners();
  }

  Future<bool> submitFeedback({
    required String topic,
    required String message,
    required bool includeDiagnostics,
  }) async {
    final trimmed = message.trim();
    if (trimmed.isEmpty) {
      throw const ApiException(
        code: 'VALIDATION_ERROR',
        message: 'please write a short message first',
        statusCode: 400,
      );
    }
    if (_isLive) {
      try {
        await api.submitFeedback(
          topic: topic,
          message: trimmed,
          includeDiagnostics: includeDiagnostics,
          diagnostics: includeDiagnostics
              ? {
                  'appVersion': KendaEnv.appVersion,
                  'buildNumber': KendaEnv.buildNumber,
                  'platform': defaultTargetPlatform.name,
                  'displayName': currentOrDemoUser.displayName,
                }
              : null,
        );
        return true;
      } on ApiException catch (e) {
        if (!e.isNetworkError) rethrow;
        _isDemoActive = true;
      }
    }
    return true;
  }

  Future<void> logout() async {
    if (_isLive) {
      try {
        await api.logout();
      } catch (_) {}
    }
    await _clearLocalSession();
    notifyListeners();
  }

  Future<void> deleteAccount() async {
    if (_isLive) {
      try {
        await api.deleteAccount();
      } catch (_) {}
    }
    await _clearLocalSession();
    notifyListeners();
  }

  void ensureDemoSession() {
    if (_user == null) {
      _user = DemoSeed.primaryUser;
      _token = 'demo-token-kunjila';
      _isDemoActive = true;
      notifyListeners();
    }
  }

  void reconnectSignaling([String? baseUrl]) {
    final targetUrl =
        (baseUrl ?? api.baseUrl).trim().replaceAll(RegExp(r'/+$'), '');
    if (targetUrl.isNotEmpty) {
      api.updateBaseUrl(targetUrl);
    }
    if (!_isDemoActive &&
        _token != null &&
        _token!.isNotEmpty &&
        !_token!.startsWith('demo-')) {
      signaling.connect(baseUrl: api.baseUrl, token: _token!);
    }
  }

  Future<void> _persistSession(
    String token,
    KendaUser user, {
    required bool demo,
    bool demoOauthSession = false,
  }) async {
    _token = token;
    _user = user;
    _isDemoActive = demo;
    _isDemoOauthSession = demoOauthSession;
    api.updateToken(token);
    await _storage.setToken(token);
    await _storage.setCachedUser(user);
    if (!demo) {
      signaling.connect(baseUrl: api.baseUrl, token: token);
    } else {
      signaling.disconnect();
    }
  }

  Future<void> _clearLocalSession() async {
    _token = null;
    _user = null;
    _isDemoActive = false;
    _isDemoOauthSession = false;
    _pendingDevOtp = null;
    _sessions = [];
    api.updateToken(null);
    signaling.disconnect();
    await _storage.clearSession();
  }
}
