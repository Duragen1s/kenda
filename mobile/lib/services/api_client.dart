import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;
import '../config/env.dart';

class ApiException implements Exception {
  const ApiException({
    required this.code,
    required this.message,
    this.statusCode,
    this.isNetworkError = false,
  });

  final String code;
  final String message;
  final int? statusCode;
  final bool isNetworkError;

  @override
  String toString() => 'ApiException($code, $statusCode): $message';
}

/// REST API client implementing all KENDA backend endpoints including Phase 6 additions.
class KendaApiClient {
  KendaApiClient({
    String? baseUrl,
    http.Client? httpClient,
  })  : _baseUrl = (baseUrl ?? KendaEnv.defaultApiBaseUrl)
            .replaceAll(RegExp(r'/+$'), ''),
        _client = httpClient ?? http.Client();

  String _baseUrl;
  String? _token;
  final http.Client _client;

  String get baseUrl => _baseUrl;
  String? get token => _token;

  void updateBaseUrl(String url) {
    _baseUrl = url.trim().replaceAll(RegExp(r'/+$'), '');
  }

  void updateToken(String? token) {
    _token = token;
  }

  Map<String, String> _headers({bool authenticated = true}) {
    final headers = <String, String>{
      'Content-Type': 'application/json; charset=utf-8',
      'Accept': 'application/json',
    };
    if (authenticated && _token != null && _token!.isNotEmpty) {
      headers['Authorization'] = 'Bearer $_token';
    }
    return headers;
  }

  Uri _uri(String path, [Map<String, String>? query]) {
    return Uri.parse('$_baseUrl$path').replace(queryParameters: query);
  }

  Future<Map<String, dynamic>> _send(
    String method,
    String path, {
    Map<String, dynamic>? body,
    Map<String, String>? query,
    bool authenticated = true,
  }) async {
    final uri = _uri(path, query);
    http.Response response;
    try {
      final headers = _headers(authenticated: authenticated);
      final encoded = body != null ? jsonEncode(body) : null;
      response = await switch (method) {
        'GET' => _client.get(uri, headers: headers),
        'POST' => _client.post(uri, headers: headers, body: encoded),
        'PATCH' => _client.patch(uri, headers: headers, body: encoded),
        'PUT' => _client.put(uri, headers: headers, body: encoded),
        'DELETE' => _client.delete(uri, headers: headers, body: encoded),
        _ => throw ArgumentError('Unsupported HTTP method: $method'),
      }
          .timeout(KendaEnv.apiTimeout);
    } catch (e) {
      throw const ApiException(
        code: 'NETWORK_UNAVAILABLE',
        message: 'server unreachable',
        isNetworkError: true,
      );
    }

    Map<String, dynamic> decoded = {};
    if (response.body.isNotEmpty) {
      try {
        final raw = jsonDecode(response.body);
        if (raw is Map<String, dynamic>) decoded = raw;
      } catch (_) {}
    }

    if (response.statusCode >= 200 && response.statusCode < 300) {
      return decoded;
    }

    final errObj = decoded['error'];
    final code = errObj is Map
        ? (errObj['code'] ?? 'HTTP_ERROR').toString()
        : 'HTTP_${response.statusCode}';
    final msg = errObj is Map
        ? (errObj['message'] ?? 'something went wrong').toString()
        : 'request failed (${response.statusCode})';

    throw ApiException(
      code: code,
      message: msg,
      statusCode: response.statusCode,
    );
  }

  // Health & Config
  Future<Map<String, dynamic>> health() =>
      _send('GET', '/api/health', authenticated: false);

  Future<Map<String, dynamic>> getConfig() => _send('GET', '/api/config');

  // Auth
  Future<Map<String, dynamic>> requestOtp({
    required String channel,
    required String target,
  }) =>
      _send(
        'POST',
        '/api/auth/request-otp',
        body: {'channel': channel, 'target': target},
        authenticated: false,
      );

  Future<Map<String, dynamic>> verifyOtp({
    required String channel,
    required String target,
    required String code,
    String deviceLabel = 'kenda-flutter',
  }) =>
      _send(
        'POST',
        '/api/auth/verify-otp',
        body: {
          'channel': channel,
          'target': target,
          'code': code,
          'deviceLabel': deviceLabel,
        },
        authenticated: false,
      );

  Future<Map<String, dynamic>> demoOAuth({
    required String provider,
    String? email,
    String? displayName,
  }) =>
      _send(
        'POST',
        '/api/auth/oauth',
        body: {
          'provider': provider,
          'email': ?email,
          'displayName': ?displayName,
        },
        authenticated: false,
      );

  Future<Map<String, dynamic>> logout() =>
      _send('POST', '/api/auth/logout', body: {});

  Future<Map<String, dynamic>> me() => _send('GET', '/api/auth/me');

  // Sessions (Phase 6)
  Future<Map<String, dynamic>> getSessions() =>
      _send('GET', '/api/auth/sessions');

  Future<Map<String, dynamic>> revokeSession(String sessionId) =>
      _send('DELETE', '/api/auth/sessions/$sessionId');

  Future<Map<String, dynamic>> revokeOtherSessions() =>
      _send('DELETE', '/api/auth/sessions');

  // Profile, Username & Age Gate
  Future<Map<String, dynamic>> checkUsername(String username) =>
      _send('GET', '/api/users/check-username', query: {'username': username});

  Future<Map<String, dynamic>> updateAge(int age) =>
      _send('PATCH', '/api/users/me/age', body: {'age': age});

  Future<Map<String, dynamic>> updateProfile({
    String? displayName,
    String? username,
    String? statusText,
    bool? discoverableByUsername,
    String? avatarUrl,
    bool clearAvatarUrl = false,
    String? avatarColor,
    String? avatarPreset,
  }) {
    final body = <String, dynamic>{};
    if (displayName != null) body['displayName'] = displayName;
    if (username != null) body['username'] = username;
    if (statusText != null) body['statusText'] = statusText;
    if (discoverableByUsername != null) {
      body['discoverableByUsername'] = discoverableByUsername;
    }
    if (clearAvatarUrl) {
      body['avatarUrl'] = null;
    } else if (avatarUrl != null) {
      body['avatarUrl'] = avatarUrl;
    }
    if (avatarColor != null) body['avatarColor'] = avatarColor;
    if (avatarPreset != null) body['avatarPreset'] = avatarPreset;
    return _send('PATCH', '/api/users/me', body: body);
  }

  Future<Map<String, dynamic>> rotatePin() =>
      _send('POST', '/api/users/me/rotate-pin', body: {});

  Future<Map<String, dynamic>> exportMyData() =>
      _send('GET', '/api/users/me/export');

  Future<Map<String, dynamic>> deleteAccount() =>
      _send('DELETE', '/api/users/me', body: {});

  // Friends, Lookup & Metadata
  Future<Map<String, dynamic>> lookupByPin(String pin) =>
      _send('GET', '/api/users/lookup', query: {'pin': pin});

  Future<Map<String, dynamic>> lookupByUsername(String username) =>
      _send('GET', '/api/users/lookup', query: {'username': username});

  Future<Map<String, dynamic>> getFriends() => _send('GET', '/api/friends');

  Future<Map<String, dynamic>> updateFriend({
    required String friendId,
    bool? isFavorite,
    String? nickname,
  }) {
    final body = <String, dynamic>{};
    if (isFavorite != null) body['isFavorite'] = isFavorite;
    if (nickname != null) body['nickname'] = nickname;
    return _send('PATCH', '/api/friends/$friendId', body: body);
  }

  Future<Map<String, dynamic>> removeFriend(String friendId) =>
      _send('DELETE', '/api/friends/$friendId');

  // Friend Requests
  Future<Map<String, dynamic>> getRequests() => _send('GET', '/api/requests');

  Future<Map<String, dynamic>> sendFriendRequest(String pin) =>
      _send('POST', '/api/requests', body: {'pin': pin});

  Future<Map<String, dynamic>> acceptRequest(String requestId) =>
      _send('POST', '/api/requests/$requestId/accept', body: {});

  Future<Map<String, dynamic>> declineRequest(String requestId) =>
      _send('POST', '/api/requests/$requestId/decline', body: {});

  // Activity Timeline (Phase 6)
  Future<Map<String, dynamic>> getActivity({
    String filter = 'all',
    int limit = 50,
  }) =>
      _send(
        'GET',
        '/api/activity',
        query: {'filter': filter, 'limit': limit.toString()},
      );

  // Mutes, Quiet Hours, Blocks, Reports
  Future<Map<String, dynamic>> getMutes() => _send('GET', '/api/mutes');

  Future<Map<String, dynamic>> setMute({
    required String scope,
    String? friendId,
    int? durationMinutes,
    Map<String, dynamic>? quietHours,
  }) =>
      _send('PUT', '/api/mutes', body: {
        'scope': scope,
        'friendId': ?friendId,
        'durationMinutes': durationMinutes,
        'quietHours': ?quietHours,
      });

  Future<Map<String, dynamic>> unmuteGlobal() =>
      _send('DELETE', '/api/mutes/global');

  Future<Map<String, dynamic>> unmuteFriend(String friendId) =>
      _send('DELETE', '/api/mutes/$friendId');

  Future<Map<String, dynamic>> getBlocks() => _send('GET', '/api/blocks');

  Future<Map<String, dynamic>> blockUser(String userId) =>
      _send('POST', '/api/blocks/$userId', body: {});

  Future<Map<String, dynamic>> unblockUser(String userId) =>
      _send('DELETE', '/api/blocks/$userId');

  Future<Map<String, dynamic>> reportUser({
    required String reportedUserId,
    String reason = 'harassment',
    String? details,
  }) =>
      _send('POST', '/api/reports', body: {
        'reportedUserId': reportedUserId,
        'reason': reason,
        if (details != null && details.isNotEmpty) 'details': details,
      });

  // Feedback
  Future<Map<String, dynamic>> submitFeedback({
    required String topic,
    required String message,
    required bool includeDiagnostics,
    Map<String, dynamic>? diagnostics,
  }) =>
      _send('POST', '/api/feedback', body: {
        'topic': topic,
        'message': message,
        'includeDiagnostics': includeDiagnostics,
        if (includeDiagnostics && diagnostics != null)
          'diagnostics': diagnostics,
      });
}
