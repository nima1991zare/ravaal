import 'package:ravaal/core/persian.dart';
import 'package:ravaal/data/app_database.dart';
import 'package:ravaal/network/reminder_repository.dart';

/// Turns saved records into platform alarms.
///
/// Every method is safe to call when the platform channel is unavailable — on
/// a host test run, or before the notification permission is granted — because
/// a reminder that cannot be scheduled must never cost the user their data.
class ReminderService {
  ReminderService(this._reminders);

  static const taskChannel = 'ravaal_tasks';
  static const habitChannel = 'ravaal_habits';
  static const meetingChannel = 'ravaal_tasks';

  /// The hour a dateless reminder falls back to, in minutes past midnight.
  static const defaultReminderMinutes = 9 * 60;

  final ReminderChannel _reminders;

  Future<bool> hasNotificationPermission() =>
      _guard(_reminders.hasNotificationPermission, fallback: false);

  Future<bool> hasExactAlarmPermission() =>
      _guard(_reminders.hasExactAlarmPermission, fallback: false);

  Future<void> requestNotificationPermission() =>
      _guardVoid(_reminders.requestNotificationPermission);

  Future<void> requestExactAlarmPermission() =>
      _guardVoid(_reminders.requestExactAlarmPermission);

  /// Schedules — or clears — the single reminder a task is allowed to hold.
  Future<void> syncTask(TaskRecord task) async {
    final trigger = taskTriggerAt(task);
    if (trigger == null || task.status != 'active') {
      await cancel(task.id);
      return;
    }
    await _schedule(
      id: task.id,
      generation: task.localRevision,
      triggerUtc: trigger.toUtc(),
      title: task.title,
      body: _taskBody(task),
      channelId: taskChannel,
    );
  }

  Future<void> syncMeeting(MeetingRecord meeting) async {
    final trigger = meetingTriggerAt(meeting);
    if (trigger == null || meeting.status == 'cancelled') {
      await cancel(meeting.id);
      return;
    }
    await _schedule(
      id: meeting.id,
      generation: meeting.updatedAt.millisecondsSinceEpoch ~/ 1000,
      triggerUtc: trigger.toUtc(),
      title: meeting.title,
      body: _meetingBody(meeting),
      channelId: meetingChannel,
    );
  }

  Future<void> syncHabit(HabitRecord habit, DateTime day) async {
    final minutes = habit.reminderMinutes;
    if (habit.paused || minutes == null) {
      await cancel(habit.id);
      return;
    }
    final trigger = DateTime(
      day.year,
      day.month,
      day.day,
      minutes ~/ 60,
      minutes % 60,
    );
    if (!trigger.isAfter(DateTime.now())) {
      await cancel(habit.id);
      return;
    }
    await _schedule(
      id: habit.id,
      generation: habit.localRevision,
      triggerUtc: trigger.toUtc(),
      title: habit.title,
      body: 'وقت ثبت عادت امروز است.',
      channelId: habitChannel,
    );
  }

  Future<void> cancel(String id) => _guardVoid(() => _reminders.cancel(id));

  Future<void> rescheduleAll() => _guardVoid(_reminders.rescheduleAll);

  /// Rebuilds every pending alarm from what is stored on the device.
  ///
  /// A reboot, a reinstall, or a revoked-then-granted notification permission
  /// all drop the platform alarms while the records survive, so this runs at
  /// launch to put the two back in step.
  Future<void> restorePendingReminders(LocalRepository repository) async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    try {
      for (final task in await repository.tasksWithReminders(today)) {
        await syncTask(task);
      }
      for (final meeting in await repository.meetingsWithReminders(today)) {
        await syncMeeting(meeting);
      }
      for (final habit in await repository.habitsWithReminders()) {
        final minutes = habit.reminderMinutes!;
        final todayTrigger = DateTime(
          today.year,
          today.month,
          today.day,
          minutes ~/ 60,
          minutes % 60,
        );
        await syncHabit(
          habit,
          todayTrigger.isAfter(now)
              ? today
              : today.add(const Duration(days: 1)),
        );
      }
    } on Object {
      // Restoring is best-effort; the records themselves are already safe.
    }
  }

  /// The local instant a task's reminder should fire, or `null` when the task
  /// carries no reminder or the moment has already passed.
  static DateTime? taskTriggerAt(TaskRecord task, {DateTime? now}) {
    final lead = task.reminderLead;
    final date = task.dueLocalDate;
    if (lead == null || date == null) return null;
    final dueMinutes = task.dueMinutes ?? defaultReminderMinutes;
    final day = dateFromLocalKey(date);
    final due = DateTime(
      day.year,
      day.month,
      day.day,
      dueMinutes ~/ 60,
      dueMinutes % 60,
    );
    final trigger = due.subtract(Duration(minutes: lead));
    return trigger.isAfter(now ?? DateTime.now()) ? trigger : null;
  }

  static DateTime? meetingTriggerAt(MeetingRecord meeting, {DateTime? now}) {
    final lead = meeting.reminderLead;
    if (lead == null) return null;
    final day = dateFromLocalKey(meeting.localDate);
    final start = DateTime(
      day.year,
      day.month,
      day.day,
      meeting.startMinutes ~/ 60,
      meeting.startMinutes % 60,
    );
    final trigger = start.subtract(Duration(minutes: lead));
    return trigger.isAfter(now ?? DateTime.now()) ? trigger : null;
  }

  static String _taskBody(TaskRecord task) {
    final minutes = task.dueMinutes;
    if (minutes == null) return 'یادآور کار امروز';
    return 'سررسید ساعت ${formatMinutes(minutes)}';
  }

  static String _meetingBody(MeetingRecord meeting) {
    final time = formatMinutesRange(meeting.startMinutes, meeting.endMinutes);
    final place = meeting.location;
    return place == null || place.isEmpty ? time : '$time — $place';
  }

  Future<void> _schedule({
    required String id,
    required int generation,
    required DateTime triggerUtc,
    required String title,
    required String body,
    required String channelId,
  }) {
    return _guardVoid(
      () => _reminders.schedule(
        id: id,
        generation: generation,
        triggerUtc: triggerUtc,
        title: title,
        body: body,
        channelId: channelId,
      ),
    );
  }

  Future<T> _guard<T>(Future<T> Function() action, {required T fallback}) async {
    try {
      return await action();
    } on Object {
      return fallback;
    }
  }

  Future<void> _guardVoid(Future<void> Function() action) async {
    try {
      await action();
    } on Object {
      // A missing channel or denied permission must not surface as a crash;
      // the record itself is already saved.
    }
  }
}

/// The reminder lead times offered in the editors, in minutes before the due
/// moment. `null` means "no reminder".
const reminderLeadChoices = <int?>[null, 0, 10, 30, 60, 24 * 60];

String reminderLeadLabel(int? lead) => switch (lead) {
  null => 'بدون یادآور',
  0 => 'سر وقت',
  10 => '۱۰ دقیقه قبل',
  30 => '۳۰ دقیقه قبل',
  60 => '۱ ساعت قبل',
  1440 => '۱ روز قبل',
  _ => '${toPersianDigits(lead)} دقیقه قبل',
};
