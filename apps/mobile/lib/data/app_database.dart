import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';
import 'package:ravaal/core/persian.dart';
import 'package:ravaal/core/repeat.dart';
import 'package:uuid/uuid.dart';

part 'app_database.g.dart';

class TaskRecords extends Table {
  TextColumn get id => text()();
  TextColumn get title => text().withLength(min: 1, max: 500)();
  TextColumn get normalizedTitle => text()();
  TextColumn get dueLocalDate => text().nullable()();
  IntColumn get dueMinutes => integer().nullable()();
  TextColumn get status => text().withDefault(const Constant('active'))();
  TextColumn get projectId => text().nullable()();
  TextColumn get notes => text().nullable()();
  IntColumn get priority => integer().withDefault(const Constant(0))();
  IntColumn get durationMinutes => integer().nullable()();
  IntColumn get reminderLead => integer().nullable()();
  TextColumn get repeatRule => text().nullable()();
  IntColumn get sortOrder => integer().withDefault(const Constant(0))();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();
  DateTimeColumn get completedAt => dateTime().nullable()();
  DateTimeColumn get deletedAt => dateTime().nullable()();
  IntColumn get localRevision => integer().withDefault(const Constant(1))();
  IntColumn get serverRevision => integer().withDefault(const Constant(0))();
  TextColumn get syncState => text().withDefault(const Constant('pending'))();

  @override
  String get tableName => 'tasks';

  @override
  Set<Column<Object>> get primaryKey => {id};
}

class HabitRecords extends Table {
  TextColumn get id => text()();
  TextColumn get title => text().withLength(min: 1, max: 200)();
  BoolColumn get paused => boolean().withDefault(const Constant(false))();
  IntColumn get scheduleMask => integer().withDefault(const Constant(127))();
  IntColumn get reminderMinutes => integer().nullable()();
  IntColumn get colorIndex => integer().withDefault(const Constant(0))();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();
  IntColumn get localRevision => integer().withDefault(const Constant(1))();
  IntColumn get serverRevision => integer().withDefault(const Constant(0))();
  TextColumn get syncState => text().withDefault(const Constant('pending'))();

  @override
  String get tableName => 'habits';

  @override
  Set<Column<Object>> get primaryKey => {id};
}

class HabitEntries extends Table {
  TextColumn get habitId => text().references(HabitRecords, #id)();
  TextColumn get syncId => text().nullable()();
  TextColumn get localDate => text()();
  TextColumn get status => text().withDefault(const Constant('checked'))();
  DateTimeColumn get updatedAt => dateTime()();
  IntColumn get serverRevision => integer().withDefault(const Constant(0))();

  @override
  Set<Column<Object>> get primaryKey => {habitId, localDate};
}

class SettingRecords extends Table {
  TextColumn get key => text()();
  TextColumn get value => text()();
  DateTimeColumn get updatedAt => dateTime()();
  IntColumn get localRevision => integer().withDefault(const Constant(1))();
  IntColumn get serverRevision => integer().withDefault(const Constant(0))();

  @override
  String get tableName => 'settings';

  @override
  Set<Column<Object>> get primaryKey => {key};
}

class OutboxOperations extends Table {
  TextColumn get id => text()();
  TextColumn get entityType => text()();
  TextColumn get entityId => text()();
  TextColumn get mutation => text()();
  TextColumn get payload => text()();
  IntColumn get baseRevision => integer().withDefault(const Constant(0))();
  IntColumn get attempts => integer().withDefault(const Constant(0))();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get nextAttemptAt => dateTime().nullable()();
  TextColumn get lastSafeErrorCode => text().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

class SyncMetaRecords extends Table {
  TextColumn get key => text()();
  TextColumn get value => text()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  String get tableName => 'sync_meta';

  @override
  Set<Column<Object>> get primaryKey => {key};
}

class ConflictRecords extends Table {
  TextColumn get id => text()();
  TextColumn get entityType => text()();
  TextColumn get entityId => text()();
  TextColumn get localRevision => text()();
  TextColumn get remoteRevision => text()();
  TextColumn get fieldsJson => text()();
  TextColumn get localPayload => text()();
  TextColumn get remotePayload => text()();
  TextColumn get state => text().withDefault(const Constant('open'))();
  DateTimeColumn get createdAt => dateTime()();

  @override
  String get tableName => 'conflicts';

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// A user-defined bucket for tasks and meetings ("دسته‌بندی").
class ProjectRecords extends Table {
  TextColumn get id => text()();
  TextColumn get title => text().withLength(min: 1, max: 120)();
  IntColumn get colorIndex => integer().withDefault(const Constant(0))();
  IntColumn get iconIndex => integer().withDefault(const Constant(0))();
  IntColumn get sortOrder => integer().withDefault(const Constant(0))();
  BoolColumn get archived => boolean().withDefault(const Constant(false))();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  String get tableName => 'projects';

  @override
  Set<Column<Object>> get primaryKey => {id};
}

class SubtaskRecords extends Table {
  TextColumn get id => text()();
  TextColumn get taskId => text()();
  TextColumn get title => text().withLength(min: 1, max: 300)();
  BoolColumn get done => boolean().withDefault(const Constant(false))();
  IntColumn get sortOrder => integer().withDefault(const Constant(0))();
  DateTimeColumn get createdAt => dateTime()();

  @override
  String get tableName => 'subtasks';

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// A scheduled meeting ("جلسه") with a start and end on a single local day.
class MeetingRecords extends Table {
  TextColumn get id => text()();
  TextColumn get title => text().withLength(min: 1, max: 300)();
  TextColumn get localDate => text()();
  IntColumn get startMinutes => integer()();
  IntColumn get endMinutes => integer()();
  TextColumn get location => text().nullable()();
  TextColumn get attendees => text().withDefault(const Constant(''))();
  TextColumn get notes => text().nullable()();
  TextColumn get projectId => text().nullable()();
  TextColumn get status => text().withDefault(const Constant('planned'))();
  IntColumn get reminderLead => integer().nullable()();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  String get tableName => 'meetings';

  @override
  Set<Column<Object>> get primaryKey => {id};
}

class FocusSessionRecords extends Table {
  TextColumn get id => text()();
  TextColumn get taskId => text().nullable()();
  TextColumn get label => text().nullable()();
  IntColumn get plannedMinutes => integer()();
  IntColumn get elapsedSeconds => integer().withDefault(const Constant(0))();
  TextColumn get localDate => text()();
  DateTimeColumn get startedAt => dateTime()();
  DateTimeColumn get endedAt => dateTime().nullable()();

  @override
  String get tableName => 'focus_sessions';

  @override
  Set<Column<Object>> get primaryKey => {id};
}

@DriftDatabase(
  tables: [
    TaskRecords,
    HabitRecords,
    HabitEntries,
    SettingRecords,
    OutboxOperations,
    SyncMetaRecords,
    ConflictRecords,
    ProjectRecords,
    SubtaskRecords,
    MeetingRecords,
    FocusSessionRecords,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase([QueryExecutor? executor])
    : super(executor ?? driftDatabase(name: 'ravaal'));

  @override
  int get schemaVersion => 4;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (migrator) async {
      await migrator.createAll();
      await customStatement(
        'CREATE INDEX tasks_status_due_idx '
        'ON tasks (status, due_local_date)',
      );
      await customStatement(
        'CREATE INDEX outbox_created_idx '
        'ON outbox_operations (created_at)',
      );
      await customStatement(
        'CREATE INDEX meetings_date_idx ON meetings (local_date, start_minutes)',
      );
      await customStatement(
        'CREATE INDEX subtasks_task_idx ON subtasks (task_id, sort_order)',
      );
    },
    onUpgrade: (migrator, from, to) async {
      if (from < 2) {
        await migrator.addColumn(taskRecords, taskRecords.serverRevision);
        await migrator.addColumn(habitRecords, habitRecords.serverRevision);
        await migrator.addColumn(habitEntries, habitEntries.serverRevision);
        await migrator.addColumn(settingRecords, settingRecords.serverRevision);
      }
      if (from < 3) {
        await migrator.addColumn(habitEntries, habitEntries.syncId);
        await migrator.createTable(syncMetaRecords);
        await migrator.createTable(conflictRecords);
      }
      if (from < 4) {
        await migrator.addColumn(taskRecords, taskRecords.projectId);
        await migrator.addColumn(taskRecords, taskRecords.notes);
        await migrator.addColumn(taskRecords, taskRecords.priority);
        await migrator.addColumn(taskRecords, taskRecords.durationMinutes);
        await migrator.addColumn(taskRecords, taskRecords.reminderLead);
        await migrator.addColumn(taskRecords, taskRecords.repeatRule);
        await migrator.addColumn(taskRecords, taskRecords.sortOrder);
        await migrator.addColumn(habitRecords, habitRecords.scheduleMask);
        await migrator.addColumn(habitRecords, habitRecords.reminderMinutes);
        await migrator.addColumn(habitRecords, habitRecords.colorIndex);
        await migrator.createTable(projectRecords);
        await migrator.createTable(subtaskRecords);
        await migrator.createTable(meetingRecords);
        await migrator.createTable(focusSessionRecords);
        await customStatement(
          'CREATE INDEX IF NOT EXISTS meetings_date_idx '
          'ON meetings (local_date, start_minutes)',
        );
        await customStatement(
          'CREATE INDEX IF NOT EXISTS subtasks_task_idx '
          'ON subtasks (task_id, sort_order)',
        );
      }
    },
    beforeOpen: (details) async {
      await customStatement('PRAGMA foreign_keys = ON');
    },
  );
}

class FreeLimitException implements Exception {
  const FreeLimitException(this.kind, this.limit, this.current);

  final String kind;
  final int limit;
  final int current;

  @override
  String toString() => '$kind limit $current/$limit';
}

/// Sentinel telling an update method "leave this column alone", so that
/// `null` keeps its own meaning of "clear this column".
const _unset = Object();

class LocalRepository {
  LocalRepository(this.database, {Uuid? uuid}) : _uuid = uuid ?? const Uuid();

  static const freeTaskLimit = 30;
  static const freeHabitLimit = 2;
  static const freeProjectLimit = 1;
  static const taskTitleMaxLength = 500;
  static const habitTitleMaxLength = 200;
  static const projectTitleMaxLength = 120;

  final AppDatabase database;
  final Uuid _uuid;

  Stream<List<TaskRecord>> watchToday(DateTime date) {
    final query = database.select(database.taskRecords)
      ..where(
        (task) =>
            task.status.equals('active') &
            task.dueLocalDate.equals(localDateKey(date)),
      )
      ..orderBy([
        (task) => OrderingTerm(
          expression: task.dueMinutes,
          mode: OrderingMode.asc,
          nulls: NullsOrder.last,
        ),
        (task) => OrderingTerm.asc(task.createdAt),
      ]);
    return query.watch();
  }

  Stream<List<TaskRecord>> watchInbox() {
    final query = database.select(database.taskRecords)
      ..where(
        (task) => task.status.equals('active') & task.dueLocalDate.isNull(),
      )
      ..orderBy([(task) => OrderingTerm.desc(task.createdAt)]);
    return query.watch();
  }

  Stream<List<TaskRecord>> watchTasksForDate(DateTime date) => watchToday(date);

  Stream<List<TaskRecord>> watchTrash() {
    final query = database.select(database.taskRecords)
      ..where((task) => task.status.equals('trashed'))
      ..orderBy([(task) => OrderingTerm.desc(task.deletedAt)]);
    return query.watch();
  }

  Stream<List<TaskRecord>> watchCompleted() {
    final query = database.select(database.taskRecords)
      ..where((task) => task.status.equals('completed'))
      ..orderBy([(task) => OrderingTerm.desc(task.completedAt)]);
    return query.watch();
  }

  Stream<TaskRecord?> watchTask(String id) => (database.select(
    database.taskRecords,
  )..where((task) => task.id.equals(id))).watchSingleOrNull();

  Future<String> createTask({
    required String title,
    DateTime? dueDate,
    int? dueMinutes,
    String? projectId,
    String? notes,
    int priority = 0,
    int? durationMinutes,
    int? reminderLead,
    String? repeatRule,
    bool premium = false,
  }) async {
    final cleanTitle = title.trim();
    if (cleanTitle.isEmpty) throw ArgumentError.value(title, 'title');
    if (cleanTitle.length > taskTitleMaxLength) {
      throw ArgumentError.value(title, 'title', 'Title is too long');
    }
    return database.transaction(() async {
      final count = await activeTaskCount();
      if (!premium && count >= freeTaskLimit) {
        throw FreeLimitException('task', freeTaskLimit, count);
      }
      final id = _uuid.v7();
      final now = DateTime.now().toUtc();
      await database
          .into(database.taskRecords)
          .insert(
            TaskRecordsCompanion.insert(
              id: id,
              title: cleanTitle,
              normalizedTitle: normalizePersian(cleanTitle),
              dueLocalDate: Value(
                dueDate == null ? null : localDateKey(dueDate),
              ),
              dueMinutes: Value(dueMinutes),
              projectId: Value(projectId),
              notes: Value(notes?.trim().isEmpty ?? true ? null : notes?.trim()),
              priority: Value(priority),
              durationMinutes: Value(durationMinutes),
              reminderLead: Value(reminderLead),
              repeatRule: Value(repeatRule),
              createdAt: now,
              updatedAt: now,
            ),
          );
      await _enqueue('task', id, 'upsert', {
        'changedFields': ['title', 'dueAt', 'status'],
        'title': cleanTitle,
        'dueAt': _serverDueAt(dueDate, dueMinutes),
        'status': 'pending',
      }, baseRevision: 0);
      return id;
    });
  }

  Future<void> updateTaskTitle(String id, String title) async {
    final cleanTitle = title.trim();
    if (cleanTitle.isEmpty) throw ArgumentError.value(title, 'title');
    if (cleanTitle.length > taskTitleMaxLength) {
      throw ArgumentError.value(title, 'title', 'Title is too long');
    }
    await database.transaction(() async {
      final existing = await _task(id);
      await (database.update(
        database.taskRecords,
      )..where((task) => task.id.equals(id))).write(
        TaskRecordsCompanion(
          title: Value(cleanTitle),
          normalizedTitle: Value(normalizePersian(cleanTitle)),
          updatedAt: Value(DateTime.now().toUtc()),
          localRevision: Value(existing.localRevision + 1),
          syncState: const Value('pending'),
        ),
      );
      await _enqueue('task', id, 'upsert', {
        'changedFields': ['title'],
        'title': cleanTitle,
      }, baseRevision: existing.serverRevision);
    });
  }

  /// Completes a task and, when it repeats, files the next occurrence so the
  /// active count stays flat instead of drifting against the free limit.
  Future<String?> completeTask(String id) async {
    final existing = await (database.select(
      database.taskRecords,
    )..where((task) => task.id.equals(id))).getSingleOrNull();
    await _setTaskState(id, 'completed');
    if (existing == null || existing.dueLocalDate == null) return null;
    final rule = RepeatRule.parse(existing.repeatRule);
    final next = rule.nextAfter(dateFromLocalKey(existing.dueLocalDate!));
    if (next == null) return null;
    return createTask(
      title: existing.title,
      dueDate: next,
      dueMinutes: existing.dueMinutes,
      projectId: existing.projectId,
      notes: existing.notes,
      priority: existing.priority,
      durationMinutes: existing.durationMinutes,
      reminderLead: existing.reminderLead,
      repeatRule: existing.repeatRule,
      premium: true,
    );
  }

  Future<void> trashTask(String id) => _setTaskState(id, 'trashed');

  Future<void> reopenTask(String id) async {
    await database.transaction(() async {
      final existing = await _task(id);
      await (database.update(
        database.taskRecords,
      )..where((task) => task.id.equals(id))).write(
        TaskRecordsCompanion(
          status: const Value('active'),
          completedAt: const Value(null),
          updatedAt: Value(DateTime.now().toUtc()),
          localRevision: Value(existing.localRevision + 1),
          syncState: const Value('pending'),
        ),
      );
      await _enqueue('task', id, 'upsert', {
        'changedFields': ['title', 'dueAt', 'status'],
        'title': existing.title,
        'dueAt': _serverDueAt(
          existing.dueLocalDate == null
              ? null
              : dateFromLocalKey(existing.dueLocalDate!),
          existing.dueMinutes,
        ),
        'status': 'pending',
      }, baseRevision: existing.serverRevision);
    });
  }

  Future<void> recoverTask(String id) async {
    await database.transaction(() async {
      final existing = await _task(id);
      await (database.update(
        database.taskRecords,
      )..where((task) => task.id.equals(id))).write(
        TaskRecordsCompanion(
          status: const Value('active'),
          deletedAt: const Value(null),
          completedAt: const Value(null),
          updatedAt: Value(DateTime.now().toUtc()),
          localRevision: Value(existing.localRevision + 1),
          syncState: const Value('pending'),
        ),
      );
      await _enqueue('task', id, 'upsert', {
        'changedFields': ['title', 'dueAt', 'status'],
        'title': existing.title,
        'dueAt': _serverDueAt(
          existing.dueLocalDate == null
              ? null
              : dateFromLocalKey(existing.dueLocalDate!),
          existing.dueMinutes,
        ),
        'status': 'pending',
      }, baseRevision: existing.serverRevision);
    });
  }

  Future<void> _setTaskState(String id, String state) async {
    await database.transaction(() async {
      final existing = await _task(id);
      final now = DateTime.now().toUtc();
      await (database.update(
        database.taskRecords,
      )..where((task) => task.id.equals(id))).write(
        TaskRecordsCompanion(
          status: Value(state),
          completedAt: Value(state == 'completed' ? now : null),
          deletedAt: Value(state == 'trashed' ? now : null),
          updatedAt: Value(now),
          localRevision: Value(existing.localRevision + 1),
          syncState: const Value('pending'),
        ),
      );
      if (state == 'trashed') {
        await _enqueue('task', id, 'delete', {
          'changedFields': ['status'],
        }, baseRevision: existing.serverRevision);
      } else {
        await _enqueue('task', id, 'upsert', {
          'changedFields': ['status'],
          'status': 'completed',
        }, baseRevision: existing.serverRevision);
      }
    });
  }

  Future<TaskRecord> _task(String id) => (database.select(
    database.taskRecords,
  )..where((task) => task.id.equals(id))).getSingle();

  Future<int> activeTaskCount() async {
    final count = database.taskRecords.id.count();
    final query = database.selectOnly(database.taskRecords)
      ..addColumns([count])
      ..where(database.taskRecords.status.equals('active'));
    return (await query.getSingle()).read(count) ?? 0;
  }

  Stream<int> watchActiveTaskCount() {
    final count = database.taskRecords.id.count();
    final query = database.selectOnly(database.taskRecords)
      ..addColumns([count])
      ..where(database.taskRecords.status.equals('active'));
    return query.watchSingle().map((row) => row.read(count) ?? 0);
  }

  Stream<List<HabitRecord>> watchHabits() {
    final query = database.select(database.habitRecords)
      ..where((habit) => habit.paused.equals(false))
      ..orderBy([(habit) => OrderingTerm.asc(habit.createdAt)]);
    return query.watch();
  }

  Stream<HabitRecord?> watchHabit(String id) => (database.select(
    database.habitRecords,
  )..where((habit) => habit.id.equals(id))).watchSingleOrNull();

  Stream<Set<String>> watchCheckedHabitIds(DateTime date) {
    final query = database.select(database.habitEntries)
      ..where((entry) => entry.localDate.equals(localDateKey(date)));
    return query.watch().map(
      (entries) => entries.map((entry) => entry.habitId).toSet(),
    );
  }

  Future<String> createHabit(String title) async {
    final cleanTitle = title.trim();
    if (cleanTitle.isEmpty) throw ArgumentError.value(title, 'title');
    if (cleanTitle.length > habitTitleMaxLength) {
      throw ArgumentError.value(title, 'title', 'Title is too long');
    }
    return database.transaction(() async {
      final count = await activeHabitCount();
      if (count >= freeHabitLimit) {
        throw FreeLimitException('habit', freeHabitLimit, count);
      }
      final id = _uuid.v7();
      final now = DateTime.now().toUtc();
      await database
          .into(database.habitRecords)
          .insert(
            HabitRecordsCompanion.insert(
              id: id,
              title: cleanTitle,
              createdAt: now,
              updatedAt: now,
            ),
          );
      await _enqueue('habit', id, 'upsert', {
        'changedFields': ['title', 'paused'],
        'title': cleanTitle,
        'paused': false,
      }, baseRevision: 0);
      return id;
    });
  }

  Future<int> activeHabitCount() async {
    final count = database.habitRecords.id.count();
    final query = database.selectOnly(database.habitRecords)
      ..addColumns([count])
      ..where(database.habitRecords.paused.equals(false));
    return (await query.getSingle()).read(count) ?? 0;
  }

  Future<void> setHabitChecked(String id, DateTime date, bool checked) async {
    await database.transaction(() async {
      final key = localDateKey(date);
      final existing =
          await (database.select(database.habitEntries)..where(
                (entry) =>
                    entry.habitId.equals(id) & entry.localDate.equals(key),
              ))
              .getSingleOrNull();
      final syncId = existing?.syncId ?? _uuid.v7();
      if (checked) {
        await database
            .into(database.habitEntries)
            .insertOnConflictUpdate(
              HabitEntriesCompanion.insert(
                habitId: id,
                syncId: Value(syncId),
                localDate: key,
                updatedAt: DateTime.now().toUtc(),
              ),
            );
      } else {
        await (database.delete(database.habitEntries)..where(
              (entry) => entry.habitId.equals(id) & entry.localDate.equals(key),
            ))
            .go();
        if (existing?.syncId == null) return;
      }
      await _enqueue(
        'habit_entry',
        syncId,
        checked ? 'upsert' : 'delete',
        checked
            ? {
                'changedFields': ['habitId', 'localDate', 'value'],
                'habitId': id,
                'localDate': key,
                'value': 1,
              }
            : {
                'changedFields': ['value'],
              },
        baseRevision: existing?.serverRevision ?? 0,
      );
    });
  }

  Stream<String?> watchSetting(String key) =>
      (database.select(database.settingRecords)
            ..where((setting) => setting.key.equals(key)))
          .watchSingleOrNull()
          .map((setting) => setting?.value);

  Future<String?> getSetting(String key) async => (await (database.select(
    database.settingRecords,
  )..where((setting) => setting.key.equals(key))).getSingleOrNull())?.value;

  Future<void> setSetting(String key, String value) async {
    await setLocalSetting(key, value);
  }

  Future<void> setLocalSetting(String key, String value) async {
    final previous = await (database.select(
      database.settingRecords,
    )..where((setting) => setting.key.equals(key))).getSingleOrNull();
    await database
        .into(database.settingRecords)
        .insertOnConflictUpdate(
          SettingRecordsCompanion.insert(
            key: key,
            value: value,
            updatedAt: DateTime.now().toUtc(),
            localRevision: Value((previous?.localRevision ?? 0) + 1),
            serverRevision: Value(previous?.serverRevision ?? 0),
          ),
        );
  }

  Future<int> outboxCount() async {
    final count = database.outboxOperations.id.count();
    final query = database.selectOnly(database.outboxOperations)
      ..addColumns([count]);
    return (await query.getSingle()).read(count) ?? 0;
  }

  Stream<int> watchPendingSyncCount() {
    final count = database.outboxOperations.id.count();
    final query = database.selectOnly(database.outboxOperations)
      ..addColumns([count])
      ..where(
        database.outboxOperations.entityType.isIn({
          'task',
          'habit',
          'habit_entry',
        }),
      );
    return query.watchSingle().map((row) => row.read(count) ?? 0);
  }

  Future<void> _enqueue(
    String entityType,
    String entityId,
    String mutation,
    Map<String, Object?> data, {
    required int baseRevision,
  }) async {
    final previous =
        await (database.select(database.outboxOperations)
              ..where(
                (row) =>
                    row.entityType.equals(entityType) &
                    row.entityId.equals(entityId) &
                    row.baseRevision.equals(baseRevision) &
                    row.attempts.equals(0) &
                    row.nextAttemptAt.isNull(),
              )
              ..orderBy([(row) => OrderingTerm.desc(row.createdAt)])
              ..limit(1))
            .getSingleOrNull();
    var compacted = data;
    if (previous != null) {
      if (previous.mutation == 'upsert' && mutation == 'upsert') {
        final old = (jsonDecode(previous.payload) as Map)
            .cast<String, Object?>();
        final next = Map<String, Object?>.from(data);
        final oldFields = (old.remove('changedFields') as List)
            .whereType<String>();
        final nextFields = (next.remove('changedFields') as List)
            .whereType<String>();
        compacted = {
          'changedFields': {...oldFields, ...nextFields}.toList(),
          ...old,
          ...next,
        };
      }
      await (database.delete(
        database.outboxOperations,
      )..where((row) => row.id.equals(previous.id))).go();
    }
    final id = _uuid.v7();
    await database
        .into(database.outboxOperations)
        .insert(
          OutboxOperationsCompanion.insert(
            id: id,
            entityType: entityType,
            entityId: entityId,
            mutation: mutation,
            payload: jsonEncode(compacted),
            baseRevision: Value(baseRevision),
            createdAt: DateTime.now().toUtc(),
          ),
        );
  }

  // ---------------------------------------------------------------- projects

  Stream<List<ProjectRecord>> watchProjects({bool includeArchived = false}) {
    final query = database.select(database.projectRecords)
      ..where(
        (project) =>
            includeArchived ? const Constant(true) : project.archived.not(),
      )
      ..orderBy([
        (project) => OrderingTerm.asc(project.sortOrder),
        (project) => OrderingTerm.asc(project.createdAt),
      ]);
    return query.watch();
  }

  Stream<ProjectRecord?> watchProject(String id) => (database.select(
    database.projectRecords,
  )..where((project) => project.id.equals(id))).watchSingleOrNull();

  Future<int> activeProjectCount() async {
    final count = database.projectRecords.id.count();
    final query = database.selectOnly(database.projectRecords)
      ..addColumns([count])
      ..where(database.projectRecords.archived.equals(false));
    return (await query.getSingle()).read(count) ?? 0;
  }

  Future<String> createProject({
    required String title,
    int colorIndex = 0,
    int iconIndex = 0,
    bool premium = false,
  }) async {
    final cleanTitle = title.trim();
    if (cleanTitle.isEmpty) throw ArgumentError.value(title, 'title');
    if (cleanTitle.length > projectTitleMaxLength) {
      throw ArgumentError.value(title, 'title', 'Title is too long');
    }
    return database.transaction(() async {
      final count = await activeProjectCount();
      if (!premium && count >= freeProjectLimit) {
        throw FreeLimitException('project', freeProjectLimit, count);
      }
      final id = _uuid.v7();
      final now = DateTime.now().toUtc();
      await database
          .into(database.projectRecords)
          .insert(
            ProjectRecordsCompanion.insert(
              id: id,
              title: cleanTitle,
              colorIndex: Value(colorIndex),
              iconIndex: Value(iconIndex),
              sortOrder: Value(count),
              createdAt: now,
              updatedAt: now,
            ),
          );
      return id;
    });
  }

  Future<void> updateProject(
    String id, {
    String? title,
    int? colorIndex,
    int? iconIndex,
    bool? archived,
  }) async {
    final cleanTitle = title?.trim();
    if (cleanTitle != null && cleanTitle.isEmpty) {
      throw ArgumentError.value(title, 'title');
    }
    await (database.update(
      database.projectRecords,
    )..where((project) => project.id.equals(id))).write(
      ProjectRecordsCompanion(
        title: cleanTitle == null ? const Value.absent() : Value(cleanTitle),
        colorIndex: colorIndex == null
            ? const Value.absent()
            : Value(colorIndex),
        iconIndex: iconIndex == null ? const Value.absent() : Value(iconIndex),
        archived: archived == null ? const Value.absent() : Value(archived),
        updatedAt: Value(DateTime.now().toUtc()),
      ),
    );
  }

  /// Removes a project and detaches — never deletes — everything filed under it.
  Future<void> deleteProject(String id) async {
    await database.transaction(() async {
      await (database.update(database.taskRecords)
            ..where((task) => task.projectId.equals(id)))
          .write(const TaskRecordsCompanion(projectId: Value(null)));
      await (database.update(database.meetingRecords)
            ..where((meeting) => meeting.projectId.equals(id)))
          .write(const MeetingRecordsCompanion(projectId: Value(null)));
      await (database.delete(
        database.projectRecords,
      )..where((project) => project.id.equals(id))).go();
    });
  }

  Stream<Map<String, int>> watchProjectTaskCounts() {
    final query = database.select(database.taskRecords)
      ..where(
        (task) => task.status.equals('active') & task.projectId.isNotNull(),
      );
    return query.watch().map((tasks) {
      final counts = <String, int>{};
      for (final task in tasks) {
        final key = task.projectId;
        if (key != null) counts[key] = (counts[key] ?? 0) + 1;
      }
      return counts;
    });
  }

  // ------------------------------------------------------------ task details

  Stream<List<TaskRecord>> watchTasksForProject(String projectId) {
    final query = database.select(database.taskRecords)
      ..where(
        (task) =>
            task.status.equals('active') & task.projectId.equals(projectId),
      )
      ..orderBy([
        (task) => OrderingTerm.asc(task.dueLocalDate, nulls: NullsOrder.last),
        (task) => OrderingTerm.desc(task.priority),
        (task) => OrderingTerm.asc(task.createdAt),
      ]);
    return query.watch();
  }

  /// Active tasks whose due date is strictly before [today] — the backlog the
  /// Today screen surfaces first so nothing quietly rots.
  Stream<List<TaskRecord>> watchOverdue(DateTime today) {
    final key = localDateKey(today);
    final query = database.select(database.taskRecords)
      ..where(
        (task) =>
            task.status.equals('active') &
            task.dueLocalDate.isNotNull() &
            task.dueLocalDate.isSmallerThanValue(key),
      )
      ..orderBy([(task) => OrderingTerm.asc(task.dueLocalDate)]);
    return query.watch();
  }

  Stream<List<TaskRecord>> watchTasksBetween(DateTime from, DateTime to) {
    final fromKey = localDateKey(from);
    final toKey = localDateKey(to);
    final query = database.select(database.taskRecords)
      ..where(
        (task) =>
            task.status.equals('active') &
            task.dueLocalDate.isBiggerOrEqualValue(fromKey) &
            task.dueLocalDate.isSmallerOrEqualValue(toKey),
      )
      ..orderBy([
        (task) => OrderingTerm.asc(task.dueLocalDate),
        (task) => OrderingTerm(
          expression: task.dueMinutes,
          mode: OrderingMode.asc,
          nulls: NullsOrder.last,
        ),
      ]);
    return query.watch();
  }

  Stream<List<TaskRecord>> watchSearch(String term) {
    final needle = normalizePersian(term);
    if (needle.isEmpty) return Stream.value(const []);
    final query = database.select(database.taskRecords)
      ..where(
        (task) =>
            task.status.equals('trashed').not() &
            task.normalizedTitle.like('%$needle%'),
      )
      ..orderBy([(task) => OrderingTerm.desc(task.createdAt)])
      ..limit(50);
    return query.watch();
  }

  /// Applies every editable detail of a task in one revision bump. Only the
  /// fields the sync contract knows about are pushed to the outbox.
  Future<void> updateTaskDetails(
    String id, {
    String? title,
    Object? dueDate = _unset,
    Object? dueMinutes = _unset,
    Object? projectId = _unset,
    Object? notes = _unset,
    Object? durationMinutes = _unset,
    Object? reminderLead = _unset,
    Object? repeatRule = _unset,
    int? priority,
  }) async {
    final cleanTitle = title?.trim();
    if (cleanTitle != null) {
      if (cleanTitle.isEmpty) throw ArgumentError.value(title, 'title');
      if (cleanTitle.length > taskTitleMaxLength) {
        throw ArgumentError.value(title, 'title', 'Title is too long');
      }
    }
    await database.transaction(() async {
      final existing = await _task(id);
      final nextDate = dueDate == _unset
          ? (existing.dueLocalDate == null
                ? null
                : dateFromLocalKey(existing.dueLocalDate!))
          : dueDate as DateTime?;
      final nextMinutes = dueMinutes == _unset
          ? existing.dueMinutes
          : dueMinutes as int?;
      await (database.update(
        database.taskRecords,
      )..where((task) => task.id.equals(id))).write(
        TaskRecordsCompanion(
          title: cleanTitle == null ? const Value.absent() : Value(cleanTitle),
          normalizedTitle: cleanTitle == null
              ? const Value.absent()
              : Value(normalizePersian(cleanTitle)),
          dueLocalDate: dueDate == _unset
              ? const Value.absent()
              : Value(nextDate == null ? null : localDateKey(nextDate)),
          dueMinutes: dueMinutes == _unset
              ? const Value.absent()
              : Value(nextMinutes),
          projectId: projectId == _unset
              ? const Value.absent()
              : Value(projectId as String?),
          notes: notes == _unset ? const Value.absent() : Value(notes as String?),
          durationMinutes: durationMinutes == _unset
              ? const Value.absent()
              : Value(durationMinutes as int?),
          reminderLead: reminderLead == _unset
              ? const Value.absent()
              : Value(reminderLead as int?),
          repeatRule: repeatRule == _unset
              ? const Value.absent()
              : Value(repeatRule as String?),
          priority: priority == null ? const Value.absent() : Value(priority),
          updatedAt: Value(DateTime.now().toUtc()),
          localRevision: Value(existing.localRevision + 1),
          syncState: const Value('pending'),
        ),
      );
      final changed = <String>[
        if (cleanTitle != null) 'title',
        if (dueDate != _unset || dueMinutes != _unset) 'dueAt',
      ];
      if (changed.isEmpty) return;
      await _enqueue('task', id, 'upsert', {
        'changedFields': changed,
        'title': ?cleanTitle,
        if (dueDate != _unset || dueMinutes != _unset)
          'dueAt': _serverDueAt(nextDate, nextMinutes),
      }, baseRevision: existing.serverRevision);
    });
  }

  Future<void> setTaskSortOrder(String id, int sortOrder) async {
    await (database.update(
      database.taskRecords,
    )..where((task) => task.id.equals(id))).write(
      TaskRecordsCompanion(sortOrder: Value(sortOrder)),
    );
  }

  Future<void> purgeTrash() async {
    await database.transaction(() async {
      final trashed =
          await (database.select(
            database.taskRecords,
          )..where((task) => task.status.equals('trashed'))).get();
      for (final task in trashed) {
        await (database.delete(
          database.subtaskRecords,
        )..where((row) => row.taskId.equals(task.id))).go();
      }
      await (database.delete(
        database.taskRecords,
      )..where((task) => task.status.equals('trashed'))).go();
    });
  }

  // --------------------------------------------------------------- subtasks

  Stream<List<SubtaskRecord>> watchSubtasks(String taskId) {
    final query = database.select(database.subtaskRecords)
      ..where((row) => row.taskId.equals(taskId))
      ..orderBy([
        (row) => OrderingTerm.asc(row.sortOrder),
        (row) => OrderingTerm.asc(row.createdAt),
      ]);
    return query.watch();
  }

  Future<String> addSubtask(String taskId, String title) async {
    final cleanTitle = title.trim();
    if (cleanTitle.isEmpty) throw ArgumentError.value(title, 'title');
    final id = _uuid.v7();
    final existing = await (database.select(
      database.subtaskRecords,
    )..where((row) => row.taskId.equals(taskId))).get();
    await database
        .into(database.subtaskRecords)
        .insert(
          SubtaskRecordsCompanion.insert(
            id: id,
            taskId: taskId,
            title: cleanTitle,
            sortOrder: Value(existing.length),
            createdAt: DateTime.now().toUtc(),
          ),
        );
    return id;
  }

  Future<void> setSubtaskDone(String id, bool done) async {
    await (database.update(database.subtaskRecords)
          ..where((row) => row.id.equals(id)))
        .write(SubtaskRecordsCompanion(done: Value(done)));
  }

  Future<void> deleteSubtask(String id) async {
    await (database.delete(
      database.subtaskRecords,
    )..where((row) => row.id.equals(id))).go();
  }

  // --------------------------------------------------------------- meetings

  Stream<List<MeetingRecord>> watchMeetingsForDate(DateTime date) {
    final query = database.select(database.meetingRecords)
      ..where((row) => row.localDate.equals(localDateKey(date)))
      ..orderBy([(row) => OrderingTerm.asc(row.startMinutes)]);
    return query.watch();
  }

  Stream<List<MeetingRecord>> watchMeetingsBetween(DateTime from, DateTime to) {
    final fromKey = localDateKey(from);
    final toKey = localDateKey(to);
    final query = database.select(database.meetingRecords)
      ..where(
        (row) =>
            row.localDate.isBiggerOrEqualValue(fromKey) &
            row.localDate.isSmallerOrEqualValue(toKey),
      )
      ..orderBy([
        (row) => OrderingTerm.asc(row.localDate),
        (row) => OrderingTerm.asc(row.startMinutes),
      ]);
    return query.watch();
  }

  Stream<List<MeetingRecord>> watchUpcomingMeetings(DateTime from) {
    final fromKey = localDateKey(from);
    final query = database.select(database.meetingRecords)
      ..where(
        (row) =>
            row.localDate.isBiggerOrEqualValue(fromKey) &
            row.status.equals('cancelled').not(),
      )
      ..orderBy([
        (row) => OrderingTerm.asc(row.localDate),
        (row) => OrderingTerm.asc(row.startMinutes),
      ])
      ..limit(20);
    return query.watch();
  }

  Stream<MeetingRecord?> watchMeeting(String id) => (database.select(
    database.meetingRecords,
  )..where((row) => row.id.equals(id))).watchSingleOrNull();

  Future<String> createMeeting({
    required String title,
    required DateTime date,
    required int startMinutes,
    required int endMinutes,
    String? location,
    String attendees = '',
    String? notes,
    String? projectId,
    int? reminderLead,
  }) async {
    final cleanTitle = title.trim();
    if (cleanTitle.isEmpty) throw ArgumentError.value(title, 'title');
    if (endMinutes <= startMinutes) {
      throw ArgumentError.value(endMinutes, 'endMinutes', 'End precedes start');
    }
    final id = _uuid.v7();
    final now = DateTime.now().toUtc();
    await database
        .into(database.meetingRecords)
        .insert(
          MeetingRecordsCompanion.insert(
            id: id,
            title: cleanTitle,
            localDate: localDateKey(date),
            startMinutes: startMinutes,
            endMinutes: endMinutes,
            location: Value(location?.trim().isEmpty ?? true ? null : location),
            attendees: Value(attendees.trim()),
            notes: Value(notes?.trim().isEmpty ?? true ? null : notes),
            projectId: Value(projectId),
            reminderLead: Value(reminderLead),
            createdAt: now,
            updatedAt: now,
          ),
        );
    return id;
  }

  Future<void> updateMeeting(
    String id, {
    String? title,
    DateTime? date,
    int? startMinutes,
    int? endMinutes,
    Object? location = _unset,
    String? attendees,
    Object? notes = _unset,
    Object? projectId = _unset,
    String? status,
    Object? reminderLead = _unset,
  }) async {
    if (startMinutes != null && endMinutes != null && endMinutes <= startMinutes) {
      throw ArgumentError.value(endMinutes, 'endMinutes', 'End precedes start');
    }
    await (database.update(
      database.meetingRecords,
    )..where((row) => row.id.equals(id))).write(
      MeetingRecordsCompanion(
        title: title == null ? const Value.absent() : Value(title.trim()),
        localDate: date == null
            ? const Value.absent()
            : Value(localDateKey(date)),
        startMinutes: startMinutes == null
            ? const Value.absent()
            : Value(startMinutes),
        endMinutes: endMinutes == null ? const Value.absent() : Value(endMinutes),
        location: location == _unset
            ? const Value.absent()
            : Value(location as String?),
        attendees: attendees == null ? const Value.absent() : Value(attendees),
        notes: notes == _unset ? const Value.absent() : Value(notes as String?),
        projectId: projectId == _unset
            ? const Value.absent()
            : Value(projectId as String?),
        status: status == null ? const Value.absent() : Value(status),
        reminderLead: reminderLead == _unset
            ? const Value.absent()
            : Value(reminderLead as int?),
        updatedAt: Value(DateTime.now().toUtc()),
      ),
    );
  }

  Future<void> deleteMeeting(String id) async {
    await (database.delete(
      database.meetingRecords,
    )..where((row) => row.id.equals(id))).go();
  }

  // ------------------------------------------------------------------ focus

  Future<String> startFocusSession({
    required int plannedMinutes,
    String? taskId,
    String? label,
  }) async {
    final id = _uuid.v7();
    final now = DateTime.now();
    await database
        .into(database.focusSessionRecords)
        .insert(
          FocusSessionRecordsCompanion.insert(
            id: id,
            taskId: Value(taskId),
            label: Value(label),
            plannedMinutes: plannedMinutes,
            localDate: localDateKey(now),
            startedAt: now.toUtc(),
          ),
        );
    return id;
  }

  Future<void> finishFocusSession(String id, int elapsedSeconds) async {
    await (database.update(
      database.focusSessionRecords,
    )..where((row) => row.id.equals(id))).write(
      FocusSessionRecordsCompanion(
        elapsedSeconds: Value(elapsedSeconds),
        endedAt: Value(DateTime.now().toUtc()),
      ),
    );
  }

  Stream<List<FocusSessionRecord>> watchFocusSessions({int limit = 30}) {
    final query = database.select(database.focusSessionRecords)
      ..where((row) => row.endedAt.isNotNull())
      ..orderBy([(row) => OrderingTerm.desc(row.startedAt)])
      ..limit(limit);
    return query.watch();
  }

  Stream<int> watchFocusSecondsForDate(DateTime date) {
    final query = database.select(database.focusSessionRecords)
      ..where((row) => row.localDate.equals(localDateKey(date)));
    return query.watch().map(
      (rows) => rows.fold<int>(0, (sum, row) => sum + row.elapsedSeconds),
    );
  }

  // ------------------------------------------------------------------ habits

  Future<void> updateHabit(
    String id, {
    String? title,
    bool? paused,
    int? scheduleMask,
    Object? reminderMinutes = _unset,
    int? colorIndex,
  }) async {
    final cleanTitle = title?.trim();
    if (cleanTitle != null && cleanTitle.isEmpty) {
      throw ArgumentError.value(title, 'title');
    }
    await database.transaction(() async {
      final existing = await (database.select(
        database.habitRecords,
      )..where((habit) => habit.id.equals(id))).getSingle();
      await (database.update(
        database.habitRecords,
      )..where((habit) => habit.id.equals(id))).write(
        HabitRecordsCompanion(
          title: cleanTitle == null ? const Value.absent() : Value(cleanTitle),
          paused: paused == null ? const Value.absent() : Value(paused),
          scheduleMask: scheduleMask == null
              ? const Value.absent()
              : Value(scheduleMask),
          reminderMinutes: reminderMinutes == _unset
              ? const Value.absent()
              : Value(reminderMinutes as int?),
          colorIndex: colorIndex == null
              ? const Value.absent()
              : Value(colorIndex),
          updatedAt: Value(DateTime.now().toUtc()),
          localRevision: Value(existing.localRevision + 1),
          syncState: const Value('pending'),
        ),
      );
      if (cleanTitle == null && paused == null) return;
      await _enqueue('habit', id, 'upsert', {
        'changedFields': [
          if (cleanTitle != null) 'title',
          if (paused != null) 'paused',
        ],
        'title': ?cleanTitle,
        'paused': ?paused,
      }, baseRevision: existing.serverRevision);
    });
  }

  Future<void> deleteHabit(String id) async {
    await database.transaction(() async {
      final existing = await (database.select(
        database.habitRecords,
      )..where((habit) => habit.id.equals(id))).getSingleOrNull();
      await (database.delete(
        database.habitEntries,
      )..where((entry) => entry.habitId.equals(id))).go();
      await (database.delete(
        database.habitRecords,
      )..where((habit) => habit.id.equals(id))).go();
      if (existing == null) return;
      await _enqueue('habit', id, 'delete', {
        'changedFields': ['paused'],
      }, baseRevision: existing.serverRevision);
    });
  }

  Stream<List<HabitRecord>> watchAllHabits() {
    final query = database.select(database.habitRecords)
      ..orderBy([(habit) => OrderingTerm.asc(habit.createdAt)]);
    return query.watch();
  }

  Stream<Set<String>> watchHabitEntryDates(String habitId) {
    final query = database.select(database.habitEntries)
      ..where((entry) => entry.habitId.equals(habitId));
    return query.watch().map(
      (entries) => entries.map((entry) => entry.localDate).toSet(),
    );
  }

  Stream<List<HabitEntry>> watchHabitEntriesBetween(
    DateTime from,
    DateTime to,
  ) {
    final fromKey = localDateKey(from);
    final toKey = localDateKey(to);
    final query = database.select(database.habitEntries)
      ..where(
        (entry) =>
            entry.localDate.isBiggerOrEqualValue(fromKey) &
            entry.localDate.isSmallerOrEqualValue(toKey),
      );
    return query.watch();
  }

  // --------------------------------------------------------------- reminders

  /// Everything still holding a future reminder, so alarms can be rebuilt
  /// after a reboot or reinstall clears them.
  Future<List<TaskRecord>> tasksWithReminders(DateTime from) {
    final key = localDateKey(from);
    return (database.select(database.taskRecords)..where(
          (task) =>
              task.status.equals('active') &
              task.reminderLead.isNotNull() &
              task.dueLocalDate.isBiggerOrEqualValue(key),
        ))
        .get();
  }

  Future<List<MeetingRecord>> meetingsWithReminders(DateTime from) {
    final key = localDateKey(from);
    return (database.select(database.meetingRecords)..where(
          (meeting) =>
              meeting.status.equals('cancelled').not() &
              meeting.reminderLead.isNotNull() &
              meeting.localDate.isBiggerOrEqualValue(key),
        ))
        .get();
  }

  Future<List<HabitRecord>> habitsWithReminders() {
    return (database.select(database.habitRecords)..where(
          (habit) =>
              habit.paused.equals(false) & habit.reminderMinutes.isNotNull(),
        ))
        .get();
  }

  // ------------------------------------------------------------------ review

  /// Tasks completed on each day of the inclusive [from]–[to] range, keyed by
  /// local date, for the weekly review chart.
  Stream<Map<String, int>> watchCompletionsBetween(
    DateTime from,
    DateTime to,
  ) {
    final start = DateTime(from.year, from.month, from.day).toUtc();
    final end = DateTime(to.year, to.month, to.day + 1).toUtc();
    final query = database.select(database.taskRecords)
      ..where(
        (task) =>
            task.completedAt.isNotNull() &
            task.completedAt.isBiggerOrEqualValue(start) &
            task.completedAt.isSmallerThanValue(end),
      );
    return query.watch().map((tasks) {
      final counts = <String, int>{};
      for (final task in tasks) {
        final key = localDateKey(task.completedAt!.toLocal());
        counts[key] = (counts[key] ?? 0) + 1;
      }
      return counts;
    });
  }

  String? _serverDueAt(DateTime? date, int? minutes) {
    if (date == null) return null;
    final local = DateTime(
      date.year,
      date.month,
      date.day,
      (minutes ?? 0) ~/ 60,
      (minutes ?? 0) % 60,
    );
    return local.toUtc().toIso8601String();
  }
}
