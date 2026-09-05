import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:ravaal/core/persian.dart';
import 'package:ravaal/network/analytics.dart';
import 'package:ravaal/network/api_config.dart';
import 'package:ravaal/network/transport.dart';
import 'package:uuid/uuid.dart';

String normalizeIranianPhone(String input) {
  var value = normalizePersian(input).replaceAll(RegExp(r'[\s()\-]'), '');
  if (value.startsWith('0098')) {
    value = '+98${value.substring(4)}';
  } else if (value.startsWith('98')) {
    value = '+$value';
  } else if (value.startsWith('09')) {
    value = '+98${value.substring(1)}';
  }
  if (!RegExp(r'^\+989\d{9}$').hasMatch(value)) {
    throw const FormatException('PHONE_INVALID');
  }
  return value;
}

String normalizeOtpCode(String input) =>
    normalizePersian(input).replaceAll(RegExp(r'\s'), '');

class OtpChallenge {
  const OtpChallenge({
    required this.id,
    required this.phone,
    required this.retryAfterSeconds,
    this.developmentCode,
  });

  final String id;
  final String phone;
  final int retryAfterSeconds;
  final String? developmentCode;
}

class AuthSession {
  const AuthSession({
    required this.accessToken,
    required this.refreshToken,
    required this.accessExpiresAt,
    required this.deviceId,
    required this.userId,
    required this.installationId,
    required this.phone,
  });

  final String accessToken;
  final String refreshToken;
  final DateTime accessExpiresAt;
  final String deviceId;
  final String userId;
  final String installationId;
  final String phone;

  Map<String, Object?> toJson() => {
    'accessToken': accessToken,
    'refreshToken': refreshToken,
    'accessExpiresAt': accessExpiresAt.toIso8601String(),
    'deviceId': deviceId,
    'userId': userId,
    'installationId': installationId,
    'phone': phone,
  };

  static AuthSession fromJson(Map<String, Object?> json) => AuthSession(
    accessToken: json['accessToken']! as String,
    refreshToken: json['refreshToken']! as String,
    accessExpiresAt: DateTime.parse(json['accessExpiresAt']! as String),
    deviceId: json['deviceId']! as String,
    userId: json['userId']! as String,
    installationId: json['installationId']! as String,
    phone: json['phone']! as String,
  );
}

abstract interface class CredentialStore {
  Future<AuthSession?> readSession();
  Future<void> writeSession(AuthSession session);
  Future<void> clearSession();
  Future<String> installationId();
}

class SecureCredentialStore implements CredentialStore {
  SecureCredentialStore({FlutterSecureStorage? storage})
    : _storage =
          storage ??
          const FlutterSecureStorage(
            aOptions: AndroidOptions(
              // Never wipe the session on a cipher error: the user would be
              // silently signed out. Surface the failure instead.
              resetOnError: false,
              storageNamespace: 'ravaal_credentials',
              preferencesKeyPrefix: 'ravaal_',
            ),
          );

  static const _sessionKey = 'auth_session_v1';
  static const _installationKey = 'installation_id_v1';
  final FlutterSecureStorage _storage;

  @override
  Future<void> clearSession() => _storage.delete(key: _sessionKey);

  @override
  Future<String> installationId() async {
    final existing = await _storage.read(key: _installationKey);
    if (existing != null && existing.length >= 8) return existing;
    final created = const Uuid().v7();
    await _storage.write(key: _installationKey, value: created);
    return created;
  }

  @override
  Future<AuthSession?> readSession() async {
    final raw = await _storage.read(key: _sessionKey);
    if (raw == null) return null;
    try {
      return AuthSession.fromJson(
        (jsonDecode(raw) as Map).cast<String, Object?>(),
      );
    } on Object {
      await clearSession();
      return null;
    }
  }

  @override
  Future<void> writeSession(AuthSession session) =>
      _storage.write(key: _sessionKey, value: jsonEncode(session.toJson()));
}

class MemoryCredentialStore implements CredentialStore {
  AuthSession? session;
  String? storedInstallationId;

  @override
  Future<void> clearSession() async => session = null;

  @override
  Future<String> installationId() async =>
      storedInstallationId ??= const Uuid().v7();

  @override
  Future<AuthSession?> readSession() async => session;

  @override
  Future<void> writeSession(AuthSession value) async => session = value;
}

class AuthRepository {
  AuthRepository(
    this._credentials, {
    required ApiConfig config,
    required HttpTransport transport,
    this.analytics = const NoOpAnalytics(),
    DateTime Function()? now,
  }) : _config = config,
       _api = ApiClient(config, transport),
       _now = now ?? DateTime.now;

  final ApiConfig _config;
  final ApiClient _api;
  final CredentialStore _credentials;
  final Analytics analytics;
  final DateTime Function() _now;
  final _changes = StreamController<AuthSession?>.broadcast();
  AuthSession? _session;
  Future<AuthSession>? _refreshing;

  AuthSession? get currentSession => _session;
  Stream<AuthSession?> get changes => _changes.stream;

  Future<AuthSession?> initialize() async {
    _session = await _credentials.readSession();
    _changes.add(_session);
    if (_session != null &&
        _session!.accessExpiresAt.isBefore(
          _now().add(const Duration(seconds: 30)),
        )) {
      try {
        return await refresh();
      } on Object {
        return null;
      }
    }
    return _session;
  }

  Future<OtpChallenge> requestOtp(String rawPhone) async {
    final phone = normalizeIranianPhone(rawPhone);
    final installation = await _credentials.installationId();
    final response = _map(
      await _api.request(
        'POST',
        '/v1/auth/otp/request',
        body: {
          'phone': phone,
          'installationId': installation,
          'platform': 'android',
          'appVersion': _config.appVersion,
        },
      ),
    );
    return OtpChallenge(
      id: response['challengeId']! as String,
      phone: phone,
      retryAfterSeconds: (response['retryAfterSeconds']! as num).toInt(),
      developmentCode: response['developmentCode'] as String?,
    );
  }

  Future<AuthSession> verifyOtp(
    OtpChallenge challenge,
    String rawCode, {
    bool publish = true,
  }) async {
    final code = normalizeOtpCode(rawCode);
    if (!RegExp(r'^\d{6}$').hasMatch(code)) {
      throw const FormatException('OTP_CODE_INVALID');
    }
    final installation = await _credentials.installationId();
    final response = _map(
      await _api.request(
        'POST',
        '/v1/auth/otp/verify',
        body: {
          'phone': challenge.phone,
          'code': code,
          'challengeId': challenge.id,
          'installationId': installation,
          'platform': 'android',
          'appVersion': _config.appVersion,
        },
      ),
    );
    final session = _sessionFromResponse(
      response,
      installation,
      challenge.phone,
    );
    await _setSession(session, publish: publish);
    await analytics.track(AnalyticsEvent.accountLogin);
    return session;
  }

  Future<AuthSession> refresh() {
    final active = _refreshing;
    if (active != null) return active;
    final operation = _refresh();
    _refreshing = operation;
    return operation.whenComplete(() => _refreshing = null);
  }

  Future<AuthSession> _refresh() async {
    final previous = _session ?? await _credentials.readSession();
    if (previous == null) throw const ApiException(401, 'SESSION_REQUIRED');
    try {
      final response = _map(
        await _api.request(
          'POST',
          '/v1/auth/refresh',
          body: {'refreshToken': previous.refreshToken},
        ),
      );
      final next = _sessionFromResponse(
        response,
        previous.installationId,
        previous.phone,
      );
      await _setSession(next);
      return next;
    } on ApiException catch (error) {
      if (error.statusCode == 401 ||
          error.code == 'REFRESH_TOKEN_REUSE_DETECTED') {
        await clearLocalSession();
      }
      rethrow;
    }
  }

  Future<Object?> authorizedRequest(
    String method,
    String path, {
    Map<String, Object?>? body,
    Map<String, String> headers = const {},
  }) async {
    var session = _session ?? await initialize();
    if (session == null) throw const ApiException(401, 'SESSION_REQUIRED');
    if (session.accessExpiresAt.isBefore(
      _now().add(const Duration(seconds: 30)),
    )) {
      session = await refresh();
    }
    final attemptedAccess = session.accessToken;
    try {
      return await _api.request(
        method,
        path,
        body: body,
        headers: {...headers, 'authorization': 'Bearer ${session.accessToken}'},
      );
    } on ApiException catch (error) {
      if (!error.isUnauthorized) rethrow;
      final latest = _session;
      session = latest != null && latest.accessToken != attemptedAccess
          ? latest
          : await refresh();
      return _api.request(
        method,
        path,
        body: body,
        headers: {...headers, 'authorization': 'Bearer ${session.accessToken}'},
      );
    }
  }

  Future<List<DeviceSession>> sessions() async {
    final response = await authorizedRequest('GET', '/v1/sessions');
    final rows = response as List<Object?>? ?? const [];
    return rows.map((row) => DeviceSession.fromJson(_map(row))).toList();
  }

  Future<void> revokeDevice(String id) async {
    await authorizedRequest('POST', '/v1/devices/$id/revoke');
    if (_session?.deviceId == id) await clearLocalSession();
  }

  Future<void> logout() async {
    try {
      if (_session != null) {
        await authorizedRequest('POST', '/v1/auth/logout', body: const {});
      }
    } finally {
      await clearLocalSession();
      await analytics.track(AnalyticsEvent.accountLogout);
    }
  }

  Future<void> logoutAll() async {
    try {
      await authorizedRequest('POST', '/v1/auth/logout-all');
    } finally {
      await clearLocalSession();
      await analytics.track(AnalyticsEvent.accountLogout);
    }
  }

  Future<void> clearLocalSession() async {
    _session = null;
    await _credentials.clearSession();
    _changes.add(null);
  }

  void publishSession() {
    if (_session != null) _changes.add(_session);
  }

  Future<void> dispose() => _changes.close();

  Future<void> _setSession(AuthSession session, {bool publish = true}) async {
    await _credentials.writeSession(session);
    _session = session;
    if (publish) _changes.add(session);
  }

  AuthSession _sessionFromResponse(
    Map<String, Object?> response,
    String installation,
    String phone,
  ) {
    final access = response['accessToken']! as String;
    final claims = _jwtClaims(access);
    return AuthSession(
      accessToken: access,
      refreshToken: response['refreshToken']! as String,
      accessExpiresAt: _now().add(
        Duration(seconds: (response['accessExpiresInSeconds']! as num).toInt()),
      ),
      deviceId: claims['did']! as String,
      userId: claims['sub']! as String,
      installationId: installation,
      phone: phone,
    );
  }
}

class DeviceSession {
  const DeviceSession({
    required this.id,
    required this.deviceId,
    required this.platform,
    required this.appVersion,
    required this.lastUsedAt,
    required this.expiresAt,
    required this.revokedAt,
  });

  final String id;
  final String deviceId;
  final String? platform;
  final String? appVersion;
  final DateTime lastUsedAt;
  final DateTime expiresAt;
  final DateTime? revokedAt;

  bool isCurrent(AuthSession? session) =>
      session?.refreshToken.startsWith('$id.') ?? false;

  static DeviceSession fromJson(Map<String, Object?> json) => DeviceSession(
    id: json['id']! as String,
    deviceId: json['deviceId']! as String,
    platform: json['platform'] as String?,
    appVersion: json['appVersion'] as String?,
    lastUsedAt: DateTime.parse(json['lastUsedAt']! as String),
    expiresAt: DateTime.parse(json['expiresAt']! as String),
    revokedAt: json['revokedAt'] == null
        ? null
        : DateTime.parse(json['revokedAt']! as String),
  );
}

Map<String, Object?> _map(Object? value) {
  if (value is! Map) throw const FormatException('INVALID_SERVER_RESPONSE');
  return value.cast<String, Object?>();
}

Map<String, Object?> _jwtClaims(String token) {
  final parts = token.split('.');
  if (parts.length != 3) throw const FormatException('ACCESS_TOKEN_INVALID');
  final decoded = utf8.decode(base64Url.decode(base64Url.normalize(parts[1])));
  return _map(jsonDecode(decoded));
}

bool isOfflineError(Object error) =>
    error is SocketException ||
    error is TimeoutException ||
    error is HttpException ||
    error is HandshakeException;
