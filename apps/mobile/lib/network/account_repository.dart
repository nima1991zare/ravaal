import 'package:ravaal/network/analytics.dart';
import 'package:ravaal/network/auth_repository.dart';
import 'package:uuid/uuid.dart';

class ExportJob {
  const ExportJob({
    required this.id,
    required this.state,
    required this.createdAt,
    this.expiresAt,
    this.failureCode,
  });

  final String id;
  final String state;
  final DateTime createdAt;
  final DateTime? expiresAt;
  final String? failureCode;

  static ExportJob fromJson(Map<String, Object?> json) => ExportJob(
    id: json['id']! as String,
    state: json['state']! as String,
    createdAt: DateTime.parse(json['createdAt']! as String),
    expiresAt: json['expiresAt'] == null
        ? null
        : DateTime.parse(json['expiresAt']! as String),
    failureCode: json['failureCode'] as String?,
  );
}

class DeletionRequest {
  const DeletionRequest({
    required this.requestId,
    required this.state,
    required this.executeAfter,
  });

  final String requestId;
  final String state;
  final DateTime executeAfter;
}

class AccountRepository {
  AccountRepository(
    this.auth, {
    this.analytics = const NoOpAnalytics(),
    this.uuid = const Uuid(),
  });

  final AuthRepository auth;
  final Analytics analytics;
  final Uuid uuid;

  Future<Map<String, Object?>> requestExport() async {
    final response = _map(
      await auth.authorizedRequest(
        'POST',
        '/v1/account/export',
        body: const {'format': 'json'},
        headers: {'idempotency-key': uuid.v7()},
      ),
    );
    await analytics.track(AnalyticsEvent.exportRequested);
    return response;
  }

  Future<List<ExportJob>> exports() async {
    final response = await auth.authorizedRequest('GET', '/v1/account/exports');
    final rows = response as List<Object?>? ?? const [];
    return rows.map((row) => ExportJob.fromJson(_map(row))).toList();
  }

  Future<Map<String, Object?>> exportArtifact(String id) async =>
      _map(await auth.authorizedRequest('GET', '/v1/account/exports/$id'));

  Future<DeletionRequest> reauthenticateAndDelete({
    required OtpChallenge challenge,
    required String code,
    String? reason,
  }) async {
    await auth.verifyOtp(challenge, code);
    final response = _map(
      await auth.authorizedRequest(
        'POST',
        '/v1/account/delete',
        body: {
          if (reason != null && reason.trim().isNotEmpty)
            'reason': reason.trim(),
        },
        headers: {'idempotency-key': uuid.v7()},
      ),
    );
    final result = DeletionRequest(
      requestId: response['requestId']! as String,
      state: response['state']! as String,
      executeAfter: DateTime.parse(response['executeAfter']! as String),
    );
    await auth.clearLocalSession();
    await analytics.track(AnalyticsEvent.deletionRequested);
    return result;
  }
}

Map<String, Object?> _map(Object? value) {
  if (value is! Map) throw const FormatException('INVALID_SERVER_RESPONSE');
  return value.cast<String, Object?>();
}
