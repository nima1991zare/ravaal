import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:drift/drift.dart';
import 'package:ravaal/core/persian.dart';
import 'package:ravaal/data/app_database.dart';
import 'package:ravaal/network/analytics.dart';
import 'package:ravaal/network/auth_repository.dart';
import 'package:ravaal/network/transport.dart';
import 'package:uuid/uuid.dart';

enum SyncPhase { idle, syncing, offline, pending, conflicts, error }

class SyncSnapshot {
  const SyncSnapshot({
    required this.phase,
    this.pendingCount = 0,
    this.conflictCount = 0,
    this.safeErrorCode,
    this.lastSuccessAt,
  });

  final SyncPhase phase;
  final int pendingCount;
  final int conflictCount;
  final String? safeErrorCode;
  final DateTime? lastSuccessAt;
}

class SyncRepository {
  SyncRepository({
    required this.database,
    required this.auth,
    this.analytics = const NoOpAnalytics(),
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now;

  static const _supportedEntities = {'task', 'habit', 'habit_entry'};

  final AppDatabase database;
  final AuthRepository auth;
  final Analytics analytics;
  final DateTime Function() _now;
  final _changes = StreamController<SyncSnapshot>.broadcast();
  SyncSnapshot _snapshot = const SyncSnapshot(phase: SyncPhase.idle);
  Future<void>? _activeSync;

  SyncSnapshot get snapshot => _snapshot;
  Stream<SyncSnapshot> get changes => _changes.stream;

  Future<void> initialize() async {
    await (database.delete(
      database.outboxOperations,
    )..where((row) => row.entityType.equals('setting'))).go();
    await _emitCurrent();
  }

  Future<bool> isBoundTo(String userId) async =>
      await _meta('account_user_id') == userId;

  Future<void> prepareLocalMerge(String userId) async {
    await database.transaction(() async {
      await (database.delete(
        database.outboxOperations,
      )..where((row) => row.entityType.isIn(_supportedEntities))).go();
      final tasks = await database.select(database.taskRecords).get();
      for (final task in tasks) {
        await (database.update(
          database.taskRecords,
        )..where((row) => row.id.equals(task.id))).write(
          const TaskRecordsCompanion(
            serverRevision: Value(0),
            syncState: Value('pending'),
          ),
        );
        final dueAt = task.dueLocalDate == null
            ? null
            : DateTime(
                dateFromLocalKey(task.dueLocalDate!).year,
                dateFromLocalKey(task.dueLocalDate!).month,
                dateFromLocalKey(task.dueLocalDate!).day,
                (task.dueMinutes ?? 0) ~/ 60,
                (task.dueMinutes ?? 0) % 60,
              ).toUtc().toIso8601String();
        await _insertMergeOperation(
          entityType: 'task',
          entityId: task.id,
          mutation: task.status == 'trashed' ? 'delete' : 'upsert',
          fields: task.status == 'trashed'
              ? const ['status']
              : const ['title', 'dueAt', 'status'],
          payload: task.status == 'trashed'
              ? const {}
              : {
                  'title': task.title,
                  'dueAt': dueAt,
                  'status': task.status == 'completed'
                      ? 'completed'
                      : 'pending',
                },
        );
      }
      final habits = await database.select(database.habitRecords).get();
      for (final habit in habits) {
        await (database.update(
          database.habitRecords,
        )..where((row) => row.id.equals(habit.id))).write(
          const HabitRecordsCompanion(
            serverRevision: Value(0),
            syncState: Value('pending'),
          ),
        );
        await _insertMergeOperation(
          entityType: 'habit',
          entityId: habit.id,
          mutation: 'upsert',
          fields: const ['title', 'paused'],
          payload: {'title': habit.title, 'paused': habit.paused},
        );
      }
      final entries = await database.select(database.habitEntries).get();
      for (final entry in entries) {
        final syncId = entry.syncId ?? const Uuid().v7();
        await (database.update(database.habitEntries)..where(
              (row) =>
                  row.habitId.equals(entry.habitId) &
                  row.localDate.equals(entry.localDate),
            ))
            .write(
              HabitEntriesCompanion(
                syncId: Value(syncId),
                serverRevision: const Value(0),
              ),
            );
        await _insertMergeOperation(
          entityType: 'habit_entry',
          entityId: syncId,
          mutation: 'upsert',
          fields: const ['habitId', 'localDate', 'value'],
          payload: {
            'habitId': entry.habitId,
            'localDate': entry.localDate,
            'value': 1,
          },
        );
      }
      await _setMeta('account_user_id', userId);
      await _setMeta('cursor', '0');
    });
    await _emitCurrent();
  }

  Future<void> _insertMergeOperation({
    required String entityType,
    required String entityId,
    required String mutation,
    required List<String> fields,
    required Map<String, Object?> payload,
  }) {
    return database
        .into(database.outboxOperations)
        .insert(
          OutboxOperationsCompanion.insert(
            id: const Uuid().v7(),
            entityType: entityType,
            entityId: entityId,
            mutation: mutation,
            payload: jsonEncode({'changedFields': fields, ...payload}),
            createdAt: _now().toUtc(),
          ),
        );
  }

  Future<void> syncForeground() {
    final current = _activeSync;
    if (current != null) return current;
    final operation = _sync();
    _activeSync = operation;
    return operation.whenComplete(() => _activeSync = null);
  }

  Future<void> _sync() async {
    final session = auth.currentSession ?? await auth.initialize();
    if (session == null) return;
    final now = _now().toUtc();
    final operations =
        await (database.select(database.outboxOperations)
              ..where(
                (row) =>
                    row.entityType.isIn(_supportedEntities) &
                    (row.nextAttemptAt.isNull() |
                        row.nextAttemptAt.isSmallerOrEqualValue(now)),
              )
              ..orderBy([(row) => OrderingTerm.asc(row.createdAt)])
              ..limit(100))
            .get();
    _setSnapshot(
      SyncSnapshot(
        phase: SyncPhase.syncing,
        pendingCount: await _pendingCount(),
        conflictCount: await _conflictCount(),
      ),
    );
    await analytics.track(
      AnalyticsEvent.syncStarted,
      properties: {'operationCount': operations.length},
    );
    try {
      final cursor = await _meta('cursor') ?? '0';
      final response = _map(
        await auth.authorizedRequest(
          'POST',
          '/v1/sync',
          body: {
            'cursor': cursor,
            'deviceId': session.deviceId,
            'operations': operations.map(_operationJson).toList(),
            'limit': 200,
          },
        ),
      );
      await database.transaction(() async {
        for (final raw
            in response['operations'] as List<Object?>? ?? const []) {
          await _applyOperationResult(_map(raw));
        }
        for (final raw in response['changes'] as List<Object?>? ?? const []) {
          await _applyRemoteChange(_map(raw));
        }
        await _setMeta('cursor', response['nextCursor'].toString());
        await _setMeta('last_success_at', now.toIso8601String());
      });
      await refreshConflicts();
      final pending = await _pendingCount();
      final conflicts = await _conflictCount();
      _setSnapshot(
        SyncSnapshot(
          phase: conflicts > 0
              ? SyncPhase.conflicts
              : pending > 0
              ? SyncPhase.pending
              : SyncPhase.idle,
          pendingCount: pending,
          conflictCount: conflicts,
          lastSuccessAt: now,
        ),
      );
      await analytics.track(
        AnalyticsEvent.syncCompleted,
        properties: {
          'operationCount': operations.length,
          'changeCount':
              (response['changes'] as List<Object?>? ?? const []).length,
          'conflictCount': conflicts,
        },
      );
      if ((response['changes'] as List<Object?>? ?? const []).length == 200) {
        await _sync();
      }
    } on Object catch (error) {
      final offline = isOfflineError(error);
      await _backoff(operations, error);
      _setSnapshot(
        SyncSnapshot(
          phase: offline ? SyncPhase.offline : SyncPhase.error,
          pendingCount: await _pendingCount(),
          conflictCount: await _conflictCount(),
          safeErrorCode: _safeCode(error),
        ),
      );
    }
  }

  Map<String, Object?> _operationJson(OutboxOperation operation) {
    final stored = _map(jsonDecode(operation.payload));
    final fields =
        (stored.remove('changedFields') as List<Object?>? ?? const [])
            .whereType<String>()
            .toList(growable: false);
    return {
      'schemaVersion': 1,
      'idempotencyKey': operation.id,
      'entityType': operation.entityType,
      'entityId': operation.entityId,
      'mutation': operation.mutation,
      'baseRevision': operation.baseRevision,
      'changedFields': fields,
      'payload': operation.mutation == 'delete' ? <String, Object?>{} : stored,
      'clientTimestamp': operation.createdAt.toUtc().toIso8601String(),
    };
  }

  Future<void> _applyOperationResult(Map<String, Object?> result) async {
    final id = result['idempotencyKey']! as String;
    final operation = await (database.select(
      database.outboxOperations,
    )..where((row) => row.id.equals(id))).getSingleOrNull();
    if (operation == null) return;
    if (result['status'] == 'accepted') {
      final revision = int.parse(result['revision'].toString());
      await _markEntitySynced(
        operation.entityType,
        operation.entityId,
        revision,
      );
      await (database.update(database.outboxOperations)..where(
            (row) =>
                row.entityType.equals(operation.entityType) &
                row.entityId.equals(operation.entityId) &
                row.id.equals(operation.id).not(),
          ))
          .write(OutboxOperationsCompanion(baseRevision: Value(revision)));
    } else if (result['status'] == 'conflict') {
      await _markEntityConflict(operation.entityType, operation.entityId);
    }
    await (database.delete(
      database.outboxOperations,
    )..where((row) => row.id.equals(id))).go();
  }

  Future<void> _markEntitySynced(String type, String id, int revision) async {
    if (type == 'task') {
      await (database.update(
        database.taskRecords,
      )..where((row) => row.id.equals(id))).write(
        TaskRecordsCompanion(
          serverRevision: Value(revision),
          syncState: const Value('synced'),
        ),
      );
    } else if (type == 'habit') {
      await (database.update(
        database.habitRecords,
      )..where((row) => row.id.equals(id))).write(
        HabitRecordsCompanion(
          serverRevision: Value(revision),
          syncState: const Value('synced'),
        ),
      );
    } else if (type == 'habit_entry') {
      await (database.update(database.habitEntries)
            ..where((row) => row.syncId.equals(id)))
          .write(HabitEntriesCompanion(serverRevision: Value(revision)));
    }
  }

  Future<void> _markEntityConflict(String type, String id) async {
    if (type == 'task') {
      await (database.update(database.taskRecords)
            ..where((row) => row.id.equals(id)))
          .write(const TaskRecordsCompanion(syncState: Value('conflict')));
    } else if (type == 'habit') {
      await (database.update(database.habitRecords)
            ..where((row) => row.id.equals(id)))
          .write(const HabitRecordsCompanion(syncState: Value('conflict')));
    }
  }

  Future<void> _applyRemoteChange(Map<String, Object?> change) async {
    final type = change['entityType']! as String;
    final id = change['entityId']! as String;
    final revision = int.parse(change['revision'].toString());
    final tombstone = change['operation'] == 'tombstone';
    final pending =
        await (database.select(database.outboxOperations)..where(
              (row) => row.entityType.equals(type) & row.entityId.equals(id),
            ))
            .getSingleOrNull();
    if (pending != null) return;
    final data = change['data'] == null
        ? <String, Object?>{}
        : _map(change['data']);
    if (type == 'task') {
      await _applyRemoteTask(id, revision, tombstone, data);
    } else if (type == 'habit') {
      await _applyRemoteHabit(id, revision, tombstone, data);
    } else if (type == 'habit_entry') {
      await _applyRemoteHabitEntry(id, revision, tombstone, data);
    }
  }

  Future<void> _applyRemoteTask(
    String id,
    int revision,
    bool tombstone,
    Map<String, Object?> data,
  ) async {
    final existing = await (database.select(
      database.taskRecords,
    )..where((row) => row.id.equals(id))).getSingleOrNull();
    if (existing?.syncState == 'conflict') return;
    final now = _now().toUtc();
    if (tombstone) {
      if (existing != null) {
        await (database.update(
          database.taskRecords,
        )..where((row) => row.id.equals(id))).write(
          TaskRecordsCompanion(
            status: const Value('trashed'),
            deletedAt: Value(now),
            serverRevision: Value(revision),
            syncState: const Value('synced'),
          ),
        );
      }
      return;
    }
    final title =
        data['title'] as String? ?? existing?.title ?? 'کار بدون عنوان';
    final due = _parseDueAt(data['dueAt']);
    final status = switch (data['status']) {
      'completed' => 'completed',
      'cancelled' => 'trashed',
      _ => 'active',
    };
    if (existing == null) {
      await database
          .into(database.taskRecords)
          .insert(
            TaskRecordsCompanion.insert(
              id: id,
              title: title,
              normalizedTitle: normalizePersian(title),
              dueLocalDate: Value(due?.$1),
              dueMinutes: Value(due?.$2),
              status: Value(status),
              createdAt: now,
              updatedAt: now,
              completedAt: Value(status == 'completed' ? now : null),
              deletedAt: Value(status == 'trashed' ? now : null),
              serverRevision: Value(revision),
              syncState: const Value('synced'),
            ),
          );
    } else {
      await (database.update(
        database.taskRecords,
      )..where((row) => row.id.equals(id))).write(
        TaskRecordsCompanion(
          title: Value(title),
          normalizedTitle: Value(normalizePersian(title)),
          dueLocalDate: Value(due?.$1),
          dueMinutes: Value(due?.$2),
          status: Value(status),
          completedAt: Value(status == 'completed' ? now : null),
          deletedAt: Value(status == 'trashed' ? now : null),
          updatedAt: Value(now),
          serverRevision: Value(revision),
          syncState: const Value('synced'),
        ),
      );
    }
  }

  Future<void> _applyRemoteHabit(
    String id,
    int revision,
    bool tombstone,
    Map<String, Object?> data,
  ) async {
    final existing = await (database.select(
      database.habitRecords,
    )..where((row) => row.id.equals(id))).getSingleOrNull();
    if (existing?.syncState == 'conflict') return;
    if (tombstone) {
      if (existing != null) {
        await (database.update(
          database.habitRecords,
        )..where((row) => row.id.equals(id))).write(
          HabitRecordsCompanion(
            paused: const Value(true),
            serverRevision: Value(revision),
            syncState: const Value('synced'),
          ),
        );
      }
      return;
    }
    final now = _now().toUtc();
    final title =
        data['title'] as String? ?? existing?.title ?? 'عادت بدون عنوان';
    final paused = data['paused'] as bool? ?? false;
    if (existing == null) {
      await database
          .into(database.habitRecords)
          .insert(
            HabitRecordsCompanion.insert(
              id: id,
              title: title,
              paused: Value(paused),
              createdAt: now,
              updatedAt: now,
              serverRevision: Value(revision),
              syncState: const Value('synced'),
            ),
          );
    } else {
      await (database.update(
        database.habitRecords,
      )..where((row) => row.id.equals(id))).write(
        HabitRecordsCompanion(
          title: Value(title),
          paused: Value(paused),
          updatedAt: Value(now),
          serverRevision: Value(revision),
          syncState: const Value('synced'),
        ),
      );
    }
  }

  Future<void> _applyRemoteHabitEntry(
    String id,
    int revision,
    bool tombstone,
    Map<String, Object?> data,
  ) async {
    final existing = await (database.select(
      database.habitEntries,
    )..where((row) => row.syncId.equals(id))).getSingleOrNull();
    if (tombstone) {
      if (existing != null) {
        await (database.delete(
          database.habitEntries,
        )..where((row) => row.syncId.equals(id))).go();
      }
      return;
    }
    final habitId = data['habitId'] as String?;
    final date = data['localDate'] as String?;
    if (habitId == null || date == null) return;
    final habitExists = await (database.select(
      database.habitRecords,
    )..where((row) => row.id.equals(habitId))).getSingleOrNull();
    if (habitExists == null) return;
    await database
        .into(database.habitEntries)
        .insertOnConflictUpdate(
          HabitEntriesCompanion.insert(
            habitId: habitId,
            syncId: Value(id),
            localDate: date,
            updatedAt: _now().toUtc(),
            serverRevision: Value(revision),
          ),
        );
  }

  (String, int)? _parseDueAt(Object? raw) {
    if (raw is! String) return null;
    final local = DateTime.parse(raw).toLocal();
    return (localDateKey(local), local.hour * 60 + local.minute);
  }

  Future<void> refreshConflicts() async {
    final response = await auth.authorizedRequest('GET', '/v1/sync/conflicts');
    final rows = response as List<Object?>? ?? const [];
    final remoteIds = <String>{};
    for (final raw in rows) {
      final summary = _map(raw);
      final id = summary['id']! as String;
      remoteIds.add(id);
      final detail = _map(
        await auth.authorizedRequest('GET', '/v1/sync/conflicts/$id'),
      );
      await _saveConflict(detail);
    }
    final local = await database.select(database.conflictRecords).get();
    for (final conflict in local) {
      if (conflict.state == 'open' && !remoteIds.contains(conflict.id)) {
        await (database.update(database.conflictRecords)
              ..where((row) => row.id.equals(conflict.id)))
            .write(const ConflictRecordsCompanion(state: Value('resolved')));
      }
    }
  }

  Future<void> _saveConflict(Map<String, Object?> detail) async {
    await database
        .into(database.conflictRecords)
        .insertOnConflictUpdate(
          ConflictRecordsCompanion.insert(
            id: detail['id']! as String,
            entityType: detail['entityType']! as String,
            entityId: detail['entityId']! as String,
            localRevision: detail['localRevision'].toString(),
            remoteRevision: detail['remoteRevision'].toString(),
            fieldsJson: jsonEncode(detail['fields']),
            localPayload: jsonEncode(detail['localPayload']),
            remotePayload: jsonEncode(detail['remotePayload']),
            state: Value(detail['state']! as String),
            createdAt: DateTime.parse(detail['createdAt']! as String),
          ),
        );
    await analytics.track(AnalyticsEvent.syncConflict);
  }

  Stream<List<ConflictRecord>> watchConflicts() {
    final query = database.select(database.conflictRecords)
      ..where((row) => row.state.equals('open'))
      ..orderBy([(row) => OrderingTerm.desc(row.createdAt)]);
    return query.watch();
  }

  Stream<ConflictRecord?> watchConflict(String id) => (database.select(
    database.conflictRecords,
  )..where((row) => row.id.equals(id))).watchSingleOrNull();

  Future<void> resolveConflict(
    ConflictRecord conflict,
    String resolution, {
    Map<String, Object?>? payload,
  }) async {
    await auth.authorizedRequest(
      'POST',
      '/v1/sync/conflicts/${conflict.id}/resolve',
      body: {
        'resolution': resolution,
        ...payload == null ? const {} : {'payload': payload},
      },
    );
    await (database.update(
      database.conflictRecords,
    )..where((row) => row.id.equals(conflict.id))).write(
      ConflictRecordsCompanion(
        state: const Value('resolved'),
        remotePayload: payload == null
            ? const Value.absent()
            : Value(jsonEncode(payload)),
      ),
    );
    await _markEntitySynced(
      conflict.entityType,
      conflict.entityId,
      int.tryParse(conflict.remoteRevision) ?? 0,
    );
    await syncForeground();
  }

  Future<void> _backoff(List<OutboxOperation> operations, Object error) async {
    for (final operation in operations) {
      final attempts = operation.attempts + 1;
      final exponential = min(300, pow(2, min(attempts, 8)).toInt());
      final retryAfter = error is ApiException
          ? error.retryAfter?.inSeconds
          : null;
      final seconds = max(exponential, retryAfter ?? 0);
      final jitter = operation.id.hashCode.abs() % 1000;
      await (database.update(
        database.outboxOperations,
      )..where((row) => row.id.equals(operation.id))).write(
        OutboxOperationsCompanion(
          attempts: Value(attempts),
          nextAttemptAt: Value(
            _now().toUtc().add(
              Duration(seconds: seconds, milliseconds: jitter),
            ),
          ),
          lastSafeErrorCode: Value(_safeCode(error)),
        ),
      );
    }
  }

  Future<String?> _meta(String key) async => (await (database.select(
    database.syncMetaRecords,
  )..where((row) => row.key.equals(key))).getSingleOrNull())?.value;

  Future<void> _setMeta(String key, String value) => database
      .into(database.syncMetaRecords)
      .insertOnConflictUpdate(
        SyncMetaRecordsCompanion.insert(
          key: key,
          value: value,
          updatedAt: _now().toUtc(),
        ),
      );

  Future<int> _pendingCount() async {
    final count = database.outboxOperations.id.count();
    final query = database.selectOnly(database.outboxOperations)
      ..addColumns([count])
      ..where(database.outboxOperations.entityType.isIn(_supportedEntities));
    return (await query.getSingle()).read(count) ?? 0;
  }

  Future<int> _conflictCount() async {
    final count = database.conflictRecords.id.count();
    final query = database.selectOnly(database.conflictRecords)
      ..addColumns([count])
      ..where(database.conflictRecords.state.equals('open'));
    return (await query.getSingle()).read(count) ?? 0;
  }

  Future<void> _emitCurrent() async {
    final pending = await _pendingCount();
    final conflicts = await _conflictCount();
    _setSnapshot(
      SyncSnapshot(
        phase: conflicts > 0
            ? SyncPhase.conflicts
            : pending > 0
            ? SyncPhase.pending
            : SyncPhase.idle,
        pendingCount: pending,
        conflictCount: conflicts,
      ),
    );
  }

  void _setSnapshot(SyncSnapshot value) {
    _snapshot = value;
    _changes.add(value);
  }

  String _safeCode(Object error) => switch (error) {
    ApiException() => error.code,
    _ when isOfflineError(error) => 'NETWORK_UNAVAILABLE',
    _ => 'SYNC_FAILED',
  };

  Future<void> dispose() => _changes.close();
}

Map<String, Object?> _map(Object? value) {
  if (value is! Map) throw const FormatException('INVALID_SERVER_RESPONSE');
  return value.cast<String, Object?>();
}
