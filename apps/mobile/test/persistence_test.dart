import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ravaal/data/app_database.dart';
import 'package:sqlite3/sqlite3.dart' as sqlite;

void main() {
  late AppDatabase database;
  late LocalRepository repository;

  setUp(() {
    database = AppDatabase(NativeDatabase.memory());
    repository = LocalRepository(database);
  });

  tearDown(() => database.close());

  test(
    'v4 preserves the v1 task flow and adds a real completed archive',
    () async {
      expect(database.schemaVersion, 4);
      final id = await repository.createTask(
        title: 'خرید کتاب',
        dueDate: DateTime(2026, 8, 27),
      );

      await repository.completeTask(id);
      expect(await repository.watchToday(DateTime(2026, 8, 27)).first, isEmpty);
      expect((await repository.watchCompleted().first).single.id, id);

      await repository.reopenTask(id);
      expect(await repository.watchCompleted().first, isEmpty);
      expect(
        (await repository.watchToday(DateTime(2026, 8, 27)).first).single.id,
        id,
      );
    },
  );

  test(
    'migrates v1 revision columns without losing existing settings',
    () async {
      await database.close();
      final raw = sqlite.sqlite3.openInMemory();
      raw.execute('''
      CREATE TABLE tasks (
        id TEXT NOT NULL PRIMARY KEY,
        title TEXT NOT NULL,
        normalized_title TEXT NOT NULL,
        due_local_date TEXT,
        due_minutes INTEGER,
        status TEXT NOT NULL DEFAULT 'active',
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL,
        completed_at INTEGER,
        deleted_at INTEGER,
        local_revision INTEGER NOT NULL DEFAULT 1,
        sync_state TEXT NOT NULL DEFAULT 'pending'
      );
      CREATE TABLE habits (
        id TEXT NOT NULL PRIMARY KEY,
        title TEXT NOT NULL,
        paused INTEGER NOT NULL DEFAULT 0,
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL,
        local_revision INTEGER NOT NULL DEFAULT 1,
        sync_state TEXT NOT NULL DEFAULT 'pending'
      );
      CREATE TABLE habit_entries (
        habit_id TEXT NOT NULL,
        local_date TEXT NOT NULL,
        status TEXT NOT NULL DEFAULT 'checked',
        updated_at INTEGER NOT NULL,
        PRIMARY KEY (habit_id, local_date)
      );
      CREATE TABLE settings (
        key TEXT NOT NULL PRIMARY KEY,
        value TEXT NOT NULL,
        updated_at INTEGER NOT NULL,
        local_revision INTEGER NOT NULL DEFAULT 1
      );
      INSERT INTO settings VALUES ('theme_mode', 'dark', 0, 1);
      PRAGMA user_version = 1;
    ''');
      database = AppDatabase(NativeDatabase.opened(raw));
      repository = LocalRepository(database);

      expect(await repository.getSetting('theme_mode'), 'dark');
      final columns = raw.select('PRAGMA table_info(settings)');
      expect(columns.map((row) => row['name']), contains('server_revision'));
    },
  );

  test('new tasks stop at the free limit without orphan outbox rows', () async {
    for (var index = 0; index < LocalRepository.freeTaskLimit; index++) {
      await repository.createTask(title: 'کار $index');
    }
    final before = await repository.outboxCount();

    await expectLater(
      repository.createTask(title: 'کار اضافه'),
      throwsA(isA<FreeLimitException>()),
    );

    expect(await repository.activeTaskCount(), LocalRepository.freeTaskLimit);
    expect(await repository.outboxCount(), before);
  });

  test(
    'existing completed and trashed tasks can return above free limit',
    () async {
      final ids = <String>[];
      for (var index = 0; index < LocalRepository.freeTaskLimit; index++) {
        ids.add(await repository.createTask(title: 'کار $index'));
      }

      await repository.completeTask(ids.first);
      await repository.createTask(title: 'جایگزین');
      await repository.reopenTask(ids.first);
      expect(
        await repository.activeTaskCount(),
        LocalRepository.freeTaskLimit + 1,
      );

      await repository.trashTask(ids[1]);
      await repository.recoverTask(ids[1]);
      expect(
        await repository.activeTaskCount(),
        LocalRepository.freeTaskLimit + 1,
      );
      await expectLater(
        repository.createTask(title: 'کار جدید'),
        throwsA(isA<FreeLimitException>()),
      );
    },
  );

  test(
    'outbox stores changed fields and the entity server base revision',
    () async {
      final id = await repository.createTask(title: 'نسخه اول');
      await (database.update(database.taskRecords)
            ..where((task) => task.id.equals(id)))
          .write(const TaskRecordsCompanion(serverRevision: Value(7)));

      await repository.updateTaskTitle(id, 'نسخه دوم');
      final operation =
          await (database.select(database.outboxOperations)..where(
                (row) =>
                    row.entityId.equals(id) &
                    row.mutation.equals('upsert') &
                    row.baseRevision.equals(7),
              ))
              .getSingle();
      final payload = jsonDecode(operation.payload) as Map<String, Object?>;

      expect(operation.baseRevision, 7);
      expect(payload['changedFields'], ['title']);
      expect(payload['title'], 'نسخه دوم');
    },
  );

  test('never-attempted edits compact without a self-conflict', () async {
    final id = await repository.createTask(
      title: 'نسخه اول',
      dueDate: DateTime(2026, 8, 27),
    );
    await repository.updateTaskTitle(id, 'نسخه نهایی');
    await repository.completeTask(id);

    final operations = await database.select(database.outboxOperations).get();
    final payload =
        jsonDecode(operations.single.payload) as Map<String, Object?>;
    expect(operations.single.baseRevision, 0);
    expect(operations.single.mutation, 'upsert');
    expect(payload['title'], 'نسخه نهایی');
    expect(payload['status'], 'completed');
    expect(payload['changedFields'], containsAll(['title', 'dueAt', 'status']));
  });

  test('draft and unsupported server preferences are not queued', () async {
    await repository.setLocalSetting('quick_add_draft', 'متن خصوصی');
    expect(await repository.outboxCount(), 0);

    await repository.setSetting('theme_mode', 'dark');
    await repository.setSetting('digit_style', 'latin');
    await repository.setSetting('reduced_motion', 'true');

    final recreated = LocalRepository(database);
    expect(await recreated.getSetting('quick_add_draft'), 'متن خصوصی');
    expect(await recreated.getSetting('theme_mode'), 'dark');
    expect(await recreated.getSetting('digit_style'), 'latin');
    expect(await recreated.getSetting('reduced_motion'), 'true');
    expect(await repository.outboxCount(), 0);
  });

  test('repository rejects overlong task and habit titles', () async {
    await expectLater(
      repository.createTask(
        title: List.filled(
          LocalRepository.taskTitleMaxLength + 1,
          'الف',
        ).join(),
      ),
      throwsArgumentError,
    );
    await expectLater(
      repository.createHabit(
        List.filled(LocalRepository.habitTitleMaxLength + 1, 'ب').join(),
      ),
      throwsArgumentError,
    );
  });

  test('two active habits can be checked in and a third is blocked', () async {
    final first = await repository.createHabit('مطالعه');
    await repository.createHabit('پیاده‌روی');

    await expectLater(
      repository.createHabit('آب'),
      throwsA(isA<FreeLimitException>()),
    );

    final date = DateTime(2026, 8, 27);
    await repository.setHabitChecked(first, date, true);
    expect(await repository.watchCheckedHabitIds(date).first, contains(first));
    expect(await repository.activeHabitCount(), 2);
  });
}
