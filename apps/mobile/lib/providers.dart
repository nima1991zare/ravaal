import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:ravaal/core/persian.dart';
import 'package:ravaal/data/app_database.dart';
import 'package:ravaal/network/account_repository.dart';
import 'package:ravaal/network/analytics.dart';
import 'package:ravaal/network/api_config.dart';
import 'package:ravaal/network/auth_repository.dart';
import 'package:ravaal/network/entitlement.dart';
import 'package:ravaal/network/reminder_repository.dart';
import 'package:ravaal/network/reminder_service.dart';
import 'package:ravaal/network/sync_repository.dart';
import 'package:ravaal/network/transport.dart';

final appDatabaseProvider = Provider<AppDatabase>((ref) {
  final database = AppDatabase();
  ref.onDispose(database.close);
  return database;
});

final localRepositoryProvider = Provider<LocalRepository>(
  (ref) => LocalRepository(ref.watch(appDatabaseProvider)),
);

final apiConfigProvider = Provider<ApiConfig?>(
  (ref) => ApiConfig.fromCompileTime(),
);

final analyticsProvider = Provider<Analytics>((ref) => const NoOpAnalytics());

final httpTransportProvider = Provider<HttpTransport>(
  (ref) => IoHttpTransport(),
);

final credentialStoreProvider = Provider<CredentialStore>(
  (ref) => SecureCredentialStore(),
);

final authRepositoryProvider = Provider<AuthRepository?>((ref) {
  final config = ref.watch(apiConfigProvider);
  if (config == null) return null;
  final repository = AuthRepository(
    ref.watch(credentialStoreProvider),
    config: config,
    transport: ref.watch(httpTransportProvider),
    analytics: ref.watch(analyticsProvider),
  );
  ref.onDispose(repository.dispose);
  return repository;
});

final accountRepositoryProvider = Provider<AccountRepository?>((ref) {
  final auth = ref.watch(authRepositoryProvider);
  return auth == null
      ? null
      : AccountRepository(auth, analytics: ref.watch(analyticsProvider));
});

final syncRepositoryProvider = Provider<SyncRepository?>((ref) {
  final auth = ref.watch(authRepositoryProvider);
  if (auth == null) return null;
  final repository = SyncRepository(
    database: ref.watch(appDatabaseProvider),
    auth: auth,
    analytics: ref.watch(analyticsProvider),
  );
  unawaited(repository.initialize());
  ref.onDispose(repository.dispose);
  return repository;
});

final authSessionProvider = StreamProvider<AuthSession?>((ref) async* {
  final repository = ref.watch(authRepositoryProvider);
  if (repository == null) {
    yield null;
    return;
  }
  yield await repository.initialize();
  yield* repository.changes;
});

final syncSnapshotProvider = StreamProvider<SyncSnapshot>((ref) async* {
  final repository = ref.watch(syncRepositoryProvider);
  if (repository == null) {
    yield const SyncSnapshot(phase: SyncPhase.idle);
    return;
  }
  yield repository.snapshot;
  yield* repository.changes;
});

final pendingSyncCountProvider = StreamProvider<int>((ref) {
  return ref.watch(localRepositoryProvider).watchPendingSyncCount();
});

final conflictsProvider = StreamProvider.autoDispose<List<ConflictRecord>>((
  ref,
) {
  final repository = ref.watch(syncRepositoryProvider);
  return repository?.watchConflicts() ?? const Stream.empty();
});

final conflictProvider = StreamProvider.autoDispose
    .family<ConflictRecord?, String>((ref, id) {
      final repository = ref.watch(syncRepositoryProvider);
      return repository?.watchConflict(id) ?? const Stream.empty();
    });

Duration durationUntilNextLocalDay(DateTime now) {
  final next = DateTime(now.year, now.month, now.day + 1);
  return next.difference(now);
}

Stream<String> localDayKeys() {
  Timer? timer;
  late final StreamController<String> controller;
  void emitAndSchedule() {
    final now = DateTime.now();
    controller.add(localDateKey(now));
    timer = Timer(durationUntilNextLocalDay(now), emitAndSchedule);
  }

  controller = StreamController<String>(
    onListen: emitAndSchedule,
    onCancel: () => timer?.cancel(),
  );
  return controller.stream;
}

final currentDayKeyProvider = StreamProvider<String>((ref) => localDayKeys());

final todayTasksProvider = StreamProvider.autoDispose<List<TaskRecord>>((ref) {
  final day =
      ref.watch(currentDayKeyProvider).value ?? localDateKey(DateTime.now());
  return ref.watch(localRepositoryProvider).watchToday(dateFromLocalKey(day));
});

final inboxTasksProvider = StreamProvider.autoDispose<List<TaskRecord>>(
  (ref) => ref.watch(localRepositoryProvider).watchInbox(),
);

final activeTaskCountProvider = StreamProvider.autoDispose<int>(
  (ref) => ref.watch(localRepositoryProvider).watchActiveTaskCount(),
);

final trashTasksProvider = StreamProvider.autoDispose<List<TaskRecord>>(
  (ref) => ref.watch(localRepositoryProvider).watchTrash(),
);

final completedTasksProvider = StreamProvider.autoDispose<List<TaskRecord>>(
  (ref) => ref.watch(localRepositoryProvider).watchCompleted(),
);

final dateTasksProvider = StreamProvider.autoDispose
    .family<List<TaskRecord>, String>(
      (ref, date) => ref
          .watch(localRepositoryProvider)
          .watchTasksForDate(dateFromLocalKey(date)),
    );

final taskProvider = StreamProvider.autoDispose.family<TaskRecord?, String>(
  (ref, id) => ref.watch(localRepositoryProvider).watchTask(id),
);

final habitsProvider = StreamProvider.autoDispose<List<HabitRecord>>(
  (ref) => ref.watch(localRepositoryProvider).watchHabits(),
);

final habitProvider = StreamProvider.autoDispose.family<HabitRecord?, String>(
  (ref, id) => ref.watch(localRepositoryProvider).watchHabit(id),
);

final checkedHabitsProvider = StreamProvider.autoDispose<Set<String>>((ref) {
  final day =
      ref.watch(currentDayKeyProvider).value ?? localDateKey(DateTime.now());
  return ref
      .watch(localRepositoryProvider)
      .watchCheckedHabitIds(dateFromLocalKey(day));
});

final themeModeProvider = StreamProvider<ThemeMode>((ref) {
  return ref
      .watch(localRepositoryProvider)
      .watchSetting('theme_mode')
      .map(
        (value) => switch (value) {
          'light' => ThemeMode.light,
          'dark' => ThemeMode.dark,
          _ => ThemeMode.system,
        },
      );
});

final digitStyleProvider = StreamProvider<DigitStyle>((ref) {
  return ref
      .watch(localRepositoryProvider)
      .watchSetting('digit_style')
      .map((value) => value == 'latin' ? DigitStyle.latin : DigitStyle.persian);
});

/// Whether the first-run helper on Today has been dismissed.
final firstRunDoneProvider = StreamProvider<bool>((ref) {
  return ref
      .watch(localRepositoryProvider)
      .watchSetting('first_run_done')
      .map((value) => value == 'true');
});

final reducedMotionProvider = StreamProvider<bool>((ref) {
  return ref
      .watch(localRepositoryProvider)
      .watchSetting('reduced_motion')
      .map((value) => value == 'true');
});

// ---------------------------------------------------------------- selection

/// The day the planner and Today screen are pointed at. Defaults to today and
/// is reset whenever the local day rolls over.
final selectedDateProvider = StateProvider<DateTime?>((ref) => null);

DateTime selectedOrToday(WidgetRef ref) {
  final today = dateFromLocalKey(
    ref.watch(currentDayKeyProvider).value ?? localDateKey(DateTime.now()),
  );
  return ref.watch(selectedDateProvider) ?? today;
}

// ----------------------------------------------------------------- projects

final projectsProvider = StreamProvider.autoDispose<List<ProjectRecord>>(
  (ref) => ref.watch(localRepositoryProvider).watchProjects(),
);

final allProjectsProvider = StreamProvider.autoDispose<List<ProjectRecord>>(
  (ref) =>
      ref.watch(localRepositoryProvider).watchProjects(includeArchived: true),
);

final projectProvider = StreamProvider.autoDispose
    .family<ProjectRecord?, String>(
      (ref, id) => ref.watch(localRepositoryProvider).watchProject(id),
    );

final projectTaskCountsProvider =
    StreamProvider.autoDispose<Map<String, int>>(
      (ref) => ref.watch(localRepositoryProvider).watchProjectTaskCounts(),
    );

final projectTasksProvider = StreamProvider.autoDispose
    .family<List<TaskRecord>, String>(
      (ref, projectId) =>
          ref.watch(localRepositoryProvider).watchTasksForProject(projectId),
    );

// -------------------------------------------------------------------- tasks

final overdueTasksProvider = StreamProvider.autoDispose<List<TaskRecord>>((
  ref,
) {
  final day =
      ref.watch(currentDayKeyProvider).value ?? localDateKey(DateTime.now());
  return ref.watch(localRepositoryProvider).watchOverdue(dateFromLocalKey(day));
});

/// Tasks for the seven days starting at the local date key [start].
final weekTasksProvider = StreamProvider.autoDispose
    .family<List<TaskRecord>, String>((ref, start) {
      final from = dateFromLocalKey(start);
      return ref
          .watch(localRepositoryProvider)
          .watchTasksBetween(from, from.add(const Duration(days: 6)));
    });

/// Tasks for the 42-cell month grid starting at the local date key [start].
final monthTasksProvider = StreamProvider.autoDispose
    .family<List<TaskRecord>, String>((ref, start) {
      final from = dateFromLocalKey(start);
      return ref
          .watch(localRepositoryProvider)
          .watchTasksBetween(from, from.add(const Duration(days: 41)));
    });

final searchResultsProvider = StreamProvider.autoDispose
    .family<List<TaskRecord>, String>(
      (ref, term) => ref.watch(localRepositoryProvider).watchSearch(term),
    );

final subtasksProvider = StreamProvider.autoDispose
    .family<List<SubtaskRecord>, String>(
      (ref, taskId) => ref.watch(localRepositoryProvider).watchSubtasks(taskId),
    );

// ----------------------------------------------------------------- meetings

final meetingsForDateProvider = StreamProvider.autoDispose
    .family<List<MeetingRecord>, String>(
      (ref, date) => ref
          .watch(localRepositoryProvider)
          .watchMeetingsForDate(dateFromLocalKey(date)),
    );

final weekMeetingsProvider = StreamProvider.autoDispose
    .family<List<MeetingRecord>, String>((ref, start) {
      final from = dateFromLocalKey(start);
      return ref
          .watch(localRepositoryProvider)
          .watchMeetingsBetween(from, from.add(const Duration(days: 6)));
    });

final upcomingMeetingsProvider =
    StreamProvider.autoDispose<List<MeetingRecord>>((ref) {
      final day =
          ref.watch(currentDayKeyProvider).value ??
          localDateKey(DateTime.now());
      return ref
          .watch(localRepositoryProvider)
          .watchUpcomingMeetings(dateFromLocalKey(day));
    });

final meetingProvider = StreamProvider.autoDispose
    .family<MeetingRecord?, String>(
      (ref, id) => ref.watch(localRepositoryProvider).watchMeeting(id),
    );

// -------------------------------------------------------------------- focus

final focusSessionsProvider =
    StreamProvider.autoDispose<List<FocusSessionRecord>>(
      (ref) => ref.watch(localRepositoryProvider).watchFocusSessions(),
    );

final focusSecondsTodayProvider = StreamProvider.autoDispose<int>((ref) {
  final day =
      ref.watch(currentDayKeyProvider).value ?? localDateKey(DateTime.now());
  return ref
      .watch(localRepositoryProvider)
      .watchFocusSecondsForDate(dateFromLocalKey(day));
});

// ------------------------------------------------------------------- review

/// Completions per local date for the seven days starting at [start].
final weekCompletionsProvider = StreamProvider.autoDispose
    .family<Map<String, int>, String>((ref, start) {
      final from = dateFromLocalKey(start);
      return ref
          .watch(localRepositoryProvider)
          .watchCompletionsBetween(from, from.add(const Duration(days: 6)));
    });

final allHabitsProvider = StreamProvider.autoDispose<List<HabitRecord>>(
  (ref) => ref.watch(localRepositoryProvider).watchAllHabits(),
);

final habitEntryDatesProvider = StreamProvider.autoDispose
    .family<Set<String>, String>(
      (ref, habitId) =>
          ref.watch(localRepositoryProvider).watchHabitEntryDates(habitId),
    );

// ---------------------------------------------------------------- reminders

final reminderRepositoryProvider = Provider<ReminderRepository>(
  (ref) => ReminderRepository(),
);

final reminderServiceProvider = Provider<ReminderService>(
  (ref) => ReminderService(ref.watch(reminderRepositoryProvider)),
);

/// True when the signed-in account has an active premium entitlement.
final premiumProvider = Provider<bool>((ref) {
  return ref.watch(entitlementProvider).value?.isActive ?? false;
});
