import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ravaal/core/persian.dart';
import 'package:ravaal/data/app_database.dart';
import 'package:ravaal/features/habits/routines_screen.dart';
import 'package:ravaal/network/reminder_repository.dart';
import 'package:ravaal/network/reminder_service.dart';

void main() {
  late AppDatabase database;
  late LocalRepository repository;

  setUp(() {
    database = AppDatabase(NativeDatabase.memory());
    repository = LocalRepository(database);
  });

  tearDown(() => database.close());

  group('projects', () {
    test('the free plan allows a single project beside Inbox', () async {
      await repository.createProject(title: 'کار');
      expect(
        () => repository.createProject(title: 'خانه'),
        throwsA(isA<FreeLimitException>()),
      );
      expect(await repository.activeProjectCount(), 1);
    });

    test('premium lifts the project limit', () async {
      await repository.createProject(title: 'کار');
      await repository.createProject(title: 'خانه', premium: true);
      expect(await repository.activeProjectCount(), 2);
    });

    test('deleting a project detaches its tasks instead of losing them',
        () async {
      final projectId = await repository.createProject(title: 'کار');
      final taskId = await repository.createTask(
        title: 'گزارش',
        projectId: projectId,
      );
      final meetingId = await repository.createMeeting(
        title: 'هماهنگی',
        date: DateTime(2026, 9, 2),
        startMinutes: 600,
        endMinutes: 660,
        projectId: projectId,
      );

      await repository.deleteProject(projectId);

      expect((await repository.watchTask(taskId).first)!.projectId, isNull);
      expect(
        (await repository.watchMeeting(meetingId).first)!.projectId,
        isNull,
      );
      expect(await repository.watchProjects().first, isEmpty);
    });

    test('project task counts only include active tasks', () async {
      final projectId = await repository.createProject(title: 'کار');
      final first = await repository.createTask(
        title: 'یک',
        projectId: projectId,
      );
      await repository.createTask(title: 'دو', projectId: projectId);
      await repository.completeTask(first);
      expect(await repository.watchProjectTaskCounts().first, {projectId: 1});
    });
  });

  group('task details', () {
    test('details are stored and only known fields reach the outbox', () async {
      final id = await repository.createTask(title: 'تماس');
      await database.delete(database.outboxOperations).go();

      await repository.updateTaskDetails(
        id,
        notes: 'شماره دفتر',
        priority: 2,
        durationMinutes: 45,
        reminderLead: 30,
        dueDate: DateTime(2026, 9, 2),
        dueMinutes: 9 * 60,
      );

      final task = (await repository.watchTask(id).first)!;
      expect(task.notes, 'شماره دفتر');
      expect(task.priority, 2);
      expect(task.durationMinutes, 45);
      expect(task.reminderLead, 30);
      expect(task.dueLocalDate, '2026-09-02');

      final rows = await database.select(database.outboxOperations).get();
      final payload = (jsonDecode(rows.single.payload) as Map)
          .cast<String, Object?>();
      expect(payload['changedFields'], ['dueAt']);
      expect(payload.containsKey('priority'), isFalse);
      expect(payload.containsKey('notes'), isFalse);
    });

    test('an unchanged detail edit queues nothing', () async {
      final id = await repository.createTask(title: 'تماس');
      await database.delete(database.outboxOperations).go();
      await repository.updateTaskDetails(id, priority: 1);
      expect(await repository.outboxCount(), 0);
    });

    test('clearing a due date is distinct from leaving it alone', () async {
      final id = await repository.createTask(
        title: 'تماس',
        dueDate: DateTime(2026, 9, 2),
      );
      await repository.updateTaskDetails(id, priority: 1);
      expect((await repository.watchTask(id).first)!.dueLocalDate, '2026-09-02');

      await repository.updateTaskDetails(id, dueDate: null);
      expect((await repository.watchTask(id).first)!.dueLocalDate, isNull);
    });

    test('overdue tasks are the active ones due before today', () async {
      await repository.createTask(
        title: 'دیروز',
        dueDate: DateTime(2026, 9, 1),
      );
      await repository.createTask(
        title: 'امروز',
        dueDate: DateTime(2026, 9, 2),
      );
      final overdue = await repository.watchOverdue(DateTime(2026, 9, 2)).first;
      expect(overdue.single.title, 'دیروز');
    });

    test('search normalises Arabic letters and Persian digits', () async {
      await repository.createTask(title: 'خرید کتاب ۲');
      expect(
        (await repository.watchSearch('كتاب 2').first).single.title,
        'خرید کتاب ۲',
      );
      expect(await repository.watchSearch('  ').first, isEmpty);
    });
  });

  group('recurrence', () {
    test('completing a repeating task files the next occurrence', () async {
      final id = await repository.createTask(
        title: 'ورزش',
        dueDate: DateTime(2026, 9, 2),
        dueMinutes: 7 * 60,
        priority: 1,
        repeatRule: 'daily',
      );

      final nextId = await repository.completeTask(id);

      expect(nextId, isNotNull);
      final next = (await repository.watchTask(nextId!).first)!;
      expect(next.dueLocalDate, '2026-09-03');
      expect(next.dueMinutes, 7 * 60);
      expect(next.priority, 1);
      expect(next.repeatRule, 'daily');
      expect(await repository.activeTaskCount(), 1);
    });

    test('a one-off task simply completes', () async {
      final id = await repository.createTask(
        title: 'ورزش',
        dueDate: DateTime(2026, 9, 2),
      );
      expect(await repository.completeTask(id), isNull);
    });

    test('recurrence keeps working at the free task limit', () async {
      for (var index = 0; index < LocalRepository.freeTaskLimit - 1; index++) {
        await repository.createTask(title: 'کار $index');
      }
      final id = await repository.createTask(
        title: 'ورزش',
        dueDate: DateTime(2026, 9, 2),
        repeatRule: 'daily',
      );
      expect(await repository.activeTaskCount(), LocalRepository.freeTaskLimit);

      expect(await repository.completeTask(id), isNotNull);
      expect(await repository.activeTaskCount(), LocalRepository.freeTaskLimit);
    });
  });

  group('meetings', () {
    test('a meeting must end after it starts', () async {
      expect(
        () => repository.createMeeting(
          title: 'جلسه',
          date: DateTime(2026, 9, 2),
          startMinutes: 600,
          endMinutes: 600,
        ),
        throwsA(isA<ArgumentError>()),
      );
    });

    test('meetings are listed by day and then by start time', () async {
      await repository.createMeeting(
        title: 'دوم',
        date: DateTime(2026, 9, 2),
        startMinutes: 660,
        endMinutes: 720,
      );
      await repository.createMeeting(
        title: 'اول',
        date: DateTime(2026, 9, 2),
        startMinutes: 540,
        endMinutes: 600,
      );
      final day = await repository
          .watchMeetingsForDate(DateTime(2026, 9, 2))
          .first;
      expect(day.map((meeting) => meeting.title), ['اول', 'دوم']);
    });

    test('cancelling keeps the record and drops it from upcoming', () async {
      final id = await repository.createMeeting(
        title: 'جلسه',
        date: DateTime(2026, 9, 3),
        startMinutes: 540,
        endMinutes: 600,
      );
      await repository.updateMeeting(id, status: 'cancelled');
      expect(await repository.watchMeeting(id).first, isNotNull);
      expect(
        await repository.watchUpcomingMeetings(DateTime(2026, 9, 2)).first,
        isEmpty,
      );
    });

    test('meetings are never synced to the server', () async {
      await repository.createMeeting(
        title: 'جلسه',
        date: DateTime(2026, 9, 2),
        startMinutes: 540,
        endMinutes: 600,
      );
      expect(await repository.outboxCount(), 0);
    });
  });

  group('subtasks', () {
    test('subtasks keep their order and toggle independently', () async {
      final taskId = await repository.createTask(title: 'خرید');
      final first = await repository.addSubtask(taskId, 'نان');
      await repository.addSubtask(taskId, 'شیر');

      await repository.setSubtaskDone(first, true);
      final subtasks = await repository.watchSubtasks(taskId).first;
      expect(subtasks.map((item) => item.title), ['نان', 'شیر']);
      expect(subtasks.first.done, isTrue);

      await repository.deleteSubtask(first);
      expect((await repository.watchSubtasks(taskId).first).single.title, 'شیر');
    });

    test('emptying the trash removes the subtasks with it', () async {
      final taskId = await repository.createTask(title: 'خرید');
      await repository.addSubtask(taskId, 'نان');
      await repository.trashTask(taskId);

      await repository.purgeTrash();

      expect(await repository.watchTrash().first, isEmpty);
      expect(await repository.watchSubtasks(taskId).first, isEmpty);
    });
  });

  group('focus and review', () {
    test('a finished focus session counts towards the day', () async {
      final id = await repository.startFocusSession(plannedMinutes: 25);
      await repository.finishFocusSession(id, 1500);
      expect(
        await repository.watchFocusSecondsForDate(DateTime.now()).first,
        1500,
      );
      expect((await repository.watchFocusSessions().first).single.id, id);
    });

    test('completions are grouped by the local day they happened on', () async {
      final id = await repository.createTask(title: 'گزارش');
      await repository.completeTask(id);
      final today = DateTime.now();
      final counts = await repository
          .watchCompletionsBetween(today, today)
          .first;
      expect(counts[localDateKey(today)], 1);
    });
  });

  group('habits', () {
    test('schedule, colour and reminder survive an edit', () async {
      final id = await repository.createHabit('مطالعه');
      await repository.updateHabit(
        id,
        scheduleMask: 1 | 4,
        colorIndex: 3,
        reminderMinutes: 8 * 60,
      );
      final habit = (await repository.watchHabit(id).first)!;
      expect(habit.scheduleMask, 5);
      expect(habit.colorIndex, 3);
      expect(habit.reminderMinutes, 480);
    });

    test('deleting a habit removes its entries', () async {
      final id = await repository.createHabit('مطالعه');
      await repository.setHabitChecked(id, DateTime(2026, 9, 2), true);
      await repository.deleteHabit(id);
      expect(await repository.watchHabit(id).first, isNull);
      expect(await repository.watchHabitEntryDates(id).first, isEmpty);
    });

    test('reminders are restored only for habits that still want them',
        () async {
      final withReminder = await repository.createHabit('مطالعه');
      final withoutReminder = await repository.createHabit('پیاده‌روی');
      await repository.updateHabit(withReminder, reminderMinutes: 8 * 60);
      final pending = await repository.habitsWithReminders();
      expect(pending.map((habit) => habit.id), [withReminder]);
      expect(pending.map((habit) => habit.id), isNot(contains(withoutReminder)));
    });
  });

  group('habit streaks', () {
    final today = DateTime(2026, 9, 2);

    test('an unticked today does not break the streak', () {
      final dates = {
        localDateKey(today.subtract(const Duration(days: 1))),
        localDateKey(today.subtract(const Duration(days: 2))),
      };
      expect(habitStreak(dates, 127, today), 2);
    });

    test('a missed scheduled day ends the streak', () {
      final dates = {
        localDateKey(today),
        localDateKey(today.subtract(const Duration(days: 2))),
      };
      expect(habitStreak(dates, 127, today), 1);
    });

    test('days the habit is not scheduled on are skipped', () {
      // Saturdays only: 1405-06-06 and the Saturday before it.
      final saturday = DateTime(2026, 8, 29);
      final dates = {
        localDateKey(saturday),
        localDateKey(saturday.subtract(const Duration(days: 7))),
      };
      expect(habitStreak(dates, 1, saturday.add(const Duration(days: 3))), 2);
    });

    test('the schedule label stays readable', () {
      expect(habitScheduleLabel(127), 'هر روز');
      expect(habitScheduleLabel(0), 'بدون برنامه');
      expect(habitScheduleLabel(1 | 2), 'شنبه، یک‌شنبه');
      expect(habitScheduleLabel(31), '۵ روز در هفته');
    });
  });

  group('reminder scheduling', () {
    test('a task reminder fires its lead time before the due moment',
        () async {
      final id = await repository.createTask(
        title: 'تماس',
        dueDate: DateTime(2026, 9, 2),
        dueMinutes: 10 * 60,
        reminderLead: 30,
      );
      final task = (await repository.watchTask(id).first)!;
      expect(
        ReminderService.taskTriggerAt(task, now: DateTime(2026, 9, 1)),
        DateTime(2026, 9, 2, 9, 30),
      );
    });

    test('a task with no reminder or a past one is never scheduled', () async {
      final plain = await repository.createTask(
        title: 'بدون یادآور',
        dueDate: DateTime(2026, 9, 2),
      );
      expect(
        ReminderService.taskTriggerAt(
          (await repository.watchTask(plain).first)!,
          now: DateTime(2026, 9, 1),
        ),
        isNull,
      );

      final past = await repository.createTask(
        title: 'گذشته',
        dueDate: DateTime(2026, 9, 2),
        dueMinutes: 10 * 60,
        reminderLead: 30,
      );
      expect(
        ReminderService.taskTriggerAt(
          (await repository.watchTask(past).first)!,
          now: DateTime(2026, 9, 3),
        ),
        isNull,
      );
    });

    test('a dateless task falls back to no reminder at all', () async {
      final id = await repository.createTask(title: 'بدون تاریخ', reminderLead: 30);
      expect(
        ReminderService.taskTriggerAt((await repository.watchTask(id).first)!),
        isNull,
      );
    });

    test('a meeting reminder counts back from its start', () async {
      final id = await repository.createMeeting(
        title: 'جلسه',
        date: DateTime(2026, 9, 2),
        startMinutes: 14 * 60,
        endMinutes: 15 * 60,
        reminderLead: 60,
      );
      final meeting = (await repository.watchMeeting(id).first)!;
      expect(
        ReminderService.meetingTriggerAt(meeting, now: DateTime(2026, 9, 1)),
        DateTime(2026, 9, 2, 13),
      );
    });

    test('scheduling survives a missing platform channel', () async {
      final service = ReminderService(_FailingReminders());
      final id = await repository.createTask(
        title: 'تماس',
        dueDate: DateTime(2100),
        dueMinutes: 600,
        reminderLead: 30,
      );
      final task = (await repository.watchTask(id).first)!;

      await expectLater(service.syncTask(task), completes);
      await expectLater(service.cancel(task.id), completes);
      await expectLater(service.restorePendingReminders(repository), completes);
      expect(await service.hasNotificationPermission(), isFalse);
    });
  });
}

/// Stands in for a device where the reminder channel is unavailable.
class _FailingReminders implements ReminderChannel {
  @override
  Future<void> cancel(String id) => throw StateError('no channel');

  @override
  Future<bool> hasExactAlarmPermission() => throw StateError('no channel');

  @override
  Future<bool> hasNotificationPermission() => throw StateError('no channel');

  @override
  Future<void> requestExactAlarmPermission() => throw StateError('no channel');

  @override
  Future<void> requestNotificationPermission() =>
      throw StateError('no channel');

  @override
  Future<void> rescheduleAll() => throw StateError('no channel');

  @override
  Future<void> schedule({
    required String id,
    required int generation,
    required DateTime triggerUtc,
    required String title,
    String? body,
    required String channelId,
  }) => throw StateError('no channel');
}
