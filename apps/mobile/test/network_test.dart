import 'dart:convert';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ravaal/data/app_database.dart';
import 'package:ravaal/network/account_repository.dart';
import 'package:ravaal/network/analytics.dart';
import 'package:ravaal/network/api_config.dart';
import 'package:ravaal/network/auth_repository.dart';
import 'package:ravaal/network/sync_repository.dart';
import 'package:ravaal/network/transport.dart';

void main() {
  group('authentication transport', () {
    test(
      'normalizes Persian phone and rotates refresh before replaying 401',
      () async {
        final credentials = MemoryCredentialStore()
          ..storedInstallationId = 'install-1234';
        var refreshCalls = 0;
        final transport = FakeTransport((request) async {
          if (request.uri.path.endsWith('/otp/request')) {
            final body = jsonDecode(request.body!) as Map<String, Object?>;
            expect(body['phone'], '+989121234567');
            return jsonResponse(202, {
              'challengeId': '550e8400-e29b-41d4-a716-446655440000',
              'retryAfterSeconds': 60,
            });
          }
          if (request.uri.path.endsWith('/otp/verify')) {
            return jsonResponse(200, tokenResponse('access-1', 'refresh-1'));
          }
          if (request.uri.path.endsWith('/sessions') &&
              request.headers['authorization'] == 'Bearer ${jwt('access-1')}') {
            return jsonResponse(401, {'message': 'ACCESS_TOKEN_INVALID'});
          }
          if (request.uri.path.endsWith('/refresh')) {
            refreshCalls++;
            final body = jsonDecode(request.body!) as Map<String, Object?>;
            expect(body['refreshToken'], 'refresh-1');
            return jsonResponse(200, tokenResponse('access-2', 'refresh-2'));
          }
          if (request.uri.path.endsWith('/sessions')) {
            return jsonResponse(200, []);
          }
          throw StateError('Unexpected ${request.method} ${request.uri.path}');
        });
        final auth = AuthRepository(
          credentials,
          config: ApiConfig.fromValues('https://api.test'),
          transport: transport,
        );

        final challenge = await auth.requestOtp('۰۹۱۲ ۱۲۳ ۴۵۶۷');
        await auth.verifyOtp(challenge, '۱۲۳ ۴۵۶');
        await auth.sessions();

        expect(refreshCalls, 1);
        expect(credentials.session?.refreshToken, 'refresh-2');
        expect(
          transport.requests.last.headers['authorization'],
          'Bearer ${jwt('access-2')}',
        );
        await auth.dispose();
      },
    );

    test('concurrent refresh uses one rotation request', () async {
      final credentials = MemoryCredentialStore()
        ..session = session(access: 'old', refresh: 'refresh-old');
      var refreshCalls = 0;
      final transport = FakeTransport((request) async {
        refreshCalls++;
        await Future<void>.delayed(const Duration(milliseconds: 10));
        return jsonResponse(200, tokenResponse('new', 'refresh-new'));
      });
      final auth = AuthRepository(
        credentials,
        config: ApiConfig.fromValues('https://api.test'),
        transport: transport,
      );
      await auth.initialize();

      final results = await Future.wait([auth.refresh(), auth.refresh()]);

      expect(refreshCalls, 1);
      expect(
        results.map((value) => value.refreshToken),
        everyElement('refresh-new'),
      );
      await auth.dispose();
    });

    test(
      'export is idempotent and deletion requires a fresh OTP session',
      () async {
        final credentials = MemoryCredentialStore()
          ..storedInstallationId = 'install-1234'
          ..session = session(access: 'old', refresh: 'refresh-old');
        final transport = FakeTransport((request) async {
          if (request.uri.path.endsWith('/account/export')) {
            expect(request.headers['idempotency-key'], isNotEmpty);
            return jsonResponse(202, {
              'requestId': '550e8400-e29b-41d4-a716-446655440020',
              'state': 'queued',
            });
          }
          if (request.uri.path.endsWith('/otp/request')) {
            return jsonResponse(202, {
              'challengeId': '550e8400-e29b-41d4-a716-446655440021',
              'retryAfterSeconds': 60,
            });
          }
          if (request.uri.path.endsWith('/otp/verify')) {
            return jsonResponse(200, tokenResponse('fresh', 'refresh-fresh'));
          }
          if (request.uri.path.endsWith('/account/delete')) {
            expect(request.headers['authorization'], 'Bearer ${jwt('fresh')}');
            expect(request.headers['idempotency-key'], isNotEmpty);
            return jsonResponse(202, {
              'requestId': '550e8400-e29b-41d4-a716-446655440022',
              'state': 'queued',
              'executeAfter': '2026-09-03T10:00:00.000Z',
            });
          }
          throw StateError('Unexpected ${request.uri.path}');
        });
        final auth = AuthRepository(
          credentials,
          config: ApiConfig.fromValues('https://api.test'),
          transport: transport,
        );
        await auth.initialize();
        final account = AccountRepository(auth);

        final export = await account.requestExport();
        expect(export['state'], 'queued');
        final challenge = await auth.requestOtp('+989121234567');
        final deletion = await account.reauthenticateAndDelete(
          challenge: challenge,
          code: '123456',
          reason: 'درخواست کاربر',
        );

        expect(deletion.state, 'queued');
        expect(credentials.session, isNull);
        await auth.dispose();
      },
    );
  });

  group('foreground synchronization', () {
    late AppDatabase database;
    late LocalRepository local;
    late MemoryCredentialStore credentials;
    late AuthRepository auth;

    setUp(() {
      database = AppDatabase(NativeDatabase.memory());
      local = LocalRepository(database);
      credentials = MemoryCredentialStore()
        ..session = session(access: 'sync', refresh: 'refresh-sync');
    });

    tearDown(() async {
      await auth.dispose();
      await database.close();
    });

    test(
      'offline outbox retries with the same idempotency key and advances cursor',
      () async {
        var now = DateTime.utc(2026, 8, 27, 10);
        var calls = 0;
        String? firstKey;
        final transport = FakeTransport((request) async {
          if (request.uri.path.endsWith('/sync/conflicts')) {
            return jsonResponse(200, []);
          }
          calls++;
          final body = jsonDecode(request.body!) as Map<String, Object?>;
          final operation = ((body['operations']! as List).single as Map)
              .cast<String, Object?>();
          firstKey ??= operation['idempotencyKey']! as String;
          expect(operation['idempotencyKey'], firstKey);
          expect(operation['mutation'], 'upsert');
          expect(
            (operation['payload']! as Map).containsKey('changedFields'),
            isFalse,
          );
          if (calls == 1) throw const SocketException('offline');
          return jsonResponse(200, {
            'operations': [
              {
                'idempotencyKey': firstKey,
                'status': 'accepted',
                'revision': '1',
              },
            ],
            'changes': [],
            'nextCursor': '9',
            'serverTime': now.toIso8601String(),
          });
        });
        auth = AuthRepository(
          credentials,
          config: ApiConfig.fromValues('https://api.test'),
          transport: transport,
          now: () => now,
        );
        final sync = SyncRepository(
          database: database,
          auth: auth,
          now: () => now,
        );
        await sync.initialize();
        await local.createTask(title: 'متن محلی');

        await sync.syncForeground();
        expect(sync.snapshot.phase, SyncPhase.offline);
        expect(await local.outboxCount(), 1);
        final queued = await database
            .select(database.outboxOperations)
            .getSingle();
        expect(queued.attempts, 1);

        now = now.add(const Duration(minutes: 10));
        await sync.syncForeground();
        expect(await local.outboxCount(), 0);
        expect(sync.snapshot.phase, SyncPhase.idle);
        final cursor = await database.select(database.syncMetaRecords).get();
        expect(cursor.singleWhere((row) => row.key == 'cursor').value, '9');
        await sync.dispose();
      },
    );

    test(
      'explicit local merge binds the account and rebuilds safe operations',
      () async {
        final transport = FakeTransport(
          (request) async => jsonResponse(200, []),
        );
        auth = AuthRepository(
          credentials,
          config: ApiConfig.fromValues('https://api.test'),
          transport: transport,
        );
        final sync = SyncRepository(database: database, auth: auth);
        await sync.initialize();
        await local.createTask(
          title: 'کار محلی',
          dueDate: DateTime(2026, 8, 28),
          dueMinutes: 8 * 60,
        );

        await sync.prepareLocalMerge(credentials.session!.userId);

        expect(await sync.isBoundTo(credentials.session!.userId), isTrue);
        final operation = await database
            .select(database.outboxOperations)
            .getSingle();
        final stored = jsonDecode(operation.payload) as Map<String, Object?>;
        expect(operation.mutation, 'upsert');
        expect(stored['changedFields'], ['title', 'dueAt', 'status']);
        expect(stored.containsKey('dueLocalDate'), isFalse);
        await sync.dispose();
      },
    );

    test('server conflict never overwrites meaningful local text', () async {
      const conflictId = '550e8400-e29b-41d4-a716-446655440001';
      late String taskId;
      final transport = FakeTransport((request) async {
        if (request.uri.path.endsWith('/sync')) {
          final body = jsonDecode(request.body!) as Map<String, Object?>;
          final operation = ((body['operations']! as List).single as Map)
              .cast<String, Object?>();
          return jsonResponse(200, {
            'operations': [
              {
                'idempotencyKey': operation['idempotencyKey'],
                'status': 'conflict',
                'conflictId': conflictId,
              },
            ],
            'changes': [
              {
                'sequence': '1',
                'entityType': 'task',
                'entityId': taskId,
                'revision': '2',
                'operation': 'upsert',
                'changedFields': ['title'],
                'data': {'title': 'متن سرور', 'status': 'pending'},
                'serverTimestamp': '2026-08-27T10:00:00.000Z',
              },
            ],
            'nextCursor': '1',
            'serverTime': '2026-08-27T10:00:00.000Z',
          });
        }
        if (request.uri.path.endsWith('/sync/conflicts')) {
          return jsonResponse(200, [
            {
              'id': conflictId,
              'entityType': 'task',
              'entityId': taskId,
              'localRevision': '0',
              'remoteRevision': '2',
              'fields': ['title'],
              'state': 'open',
              'createdAt': '2026-08-27T10:00:00.000Z',
            },
          ]);
        }
        if (request.uri.path.endsWith('/sync/conflicts/$conflictId')) {
          return jsonResponse(200, {
            'id': conflictId,
            'entityType': 'task',
            'entityId': taskId,
            'localRevision': '0',
            'remoteRevision': '2',
            'fields': ['title'],
            'localPayload': {'title': 'متن محلی'},
            'remotePayload': {'title': 'متن سرور'},
            'state': 'open',
            'createdAt': '2026-08-27T10:00:00.000Z',
          });
        }
        throw StateError('Unexpected ${request.uri.path}');
      });
      auth = AuthRepository(
        credentials,
        config: ApiConfig.fromValues('https://api.test'),
        transport: transport,
      );
      final sync = SyncRepository(database: database, auth: auth);
      await sync.initialize();
      taskId = await local.createTask(title: 'متن محلی');

      await sync.syncForeground();

      final task = await (database.select(
        database.taskRecords,
      )..where((row) => row.id.equals(taskId))).getSingle();
      expect(task.title, 'متن محلی');
      expect(task.syncState, 'conflict');
      expect((await sync.watchConflicts().first).single.id, conflictId);
      await sync.dispose();
    });

    test('remote tombstone moves a synced task to recoverable trash', () async {
      final taskId = await local.createTask(title: 'کار حذف‌شده از سرور');
      await database.delete(database.outboxOperations).go();
      final transport = FakeTransport((request) async {
        if (request.uri.path.endsWith('/sync/conflicts')) {
          return jsonResponse(200, []);
        }
        return jsonResponse(200, {
          'operations': [],
          'changes': [
            {
              'sequence': '2',
              'entityType': 'task',
              'entityId': taskId,
              'revision': '3',
              'operation': 'tombstone',
              'changedFields': ['status'],
              'data': null,
              'serverTimestamp': '2026-08-27T10:00:00.000Z',
            },
          ],
          'nextCursor': '2',
          'serverTime': '2026-08-27T10:00:00.000Z',
        });
      });
      auth = AuthRepository(
        credentials,
        config: ApiConfig.fromValues('https://api.test'),
        transport: transport,
      );
      final sync = SyncRepository(database: database, auth: auth);
      await sync.initialize();

      await sync.syncForeground();

      expect((await local.watchTrash().first).single.id, taskId);
      await sync.dispose();
    });
  });

  test('API configuration rejects non-HTTPS production origins', () {
    expect(() => ApiConfig.fromValues('http://api.test'), throwsStateError);
  });

  test(
    'analytics rejects content-like properties and arbitrary strings',
    () async {
      const analytics = NoOpAnalytics();
      await expectLater(
        analytics.track(
          AnalyticsEvent.syncCompleted,
          properties: {'title': 'private task'},
        ),
        throwsArgumentError,
      );
      await expectLater(
        analytics.track(
          AnalyticsEvent.syncCompleted,
          properties: {'result': 'private task'},
        ),
        throwsArgumentError,
      );
    },
  );
}

class FakeTransport implements HttpTransport {
  FakeTransport(this.handler);

  final Future<TransportResponse> Function(TransportRequest request) handler;
  final requests = <TransportRequest>[];

  @override
  Future<TransportResponse> send(TransportRequest request) {
    requests.add(request);
    return handler(request);
  }
}

TransportResponse jsonResponse(int status, Object body) => TransportResponse(
  status,
  jsonEncode(body),
  const {'content-type': 'application/json'},
);

Map<String, Object?> tokenResponse(String access, String refresh) => {
  'accessToken': jwt(access),
  'refreshToken': refresh,
  'accessExpiresInSeconds': 900,
};

String jwt(String marker) {
  final header = base64Url.encode(utf8.encode('{}')).replaceAll('=', '');
  final payload = base64Url
      .encode(
        utf8.encode(
          jsonEncode({
            'sub': '550e8400-e29b-41d4-a716-446655440010',
            'did': '550e8400-e29b-41d4-a716-446655440011',
            'marker': marker,
          }),
        ),
      )
      .replaceAll('=', '');
  return '$header.$payload.signature';
}

AuthSession session({required String access, required String refresh}) =>
    AuthSession(
      accessToken: jwt(access),
      refreshToken: refresh,
      accessExpiresAt: DateTime.now().add(const Duration(hours: 1)),
      deviceId: '550e8400-e29b-41d4-a716-446655440011',
      userId: '550e8400-e29b-41d4-a716-446655440010',
      installationId: 'install-1234',
      phone: '+989121234567',
    );
