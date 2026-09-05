import 'package:flutter/services.dart';

/// What the reminder layer needs from the platform. Split out from the
/// [MethodChannel] implementation so callers can be exercised on a host that
/// has no channel at all.
abstract interface class ReminderChannel {
  Future<bool> hasExactAlarmPermission();

  Future<void> requestExactAlarmPermission();

  Future<bool> hasNotificationPermission();

  Future<void> requestNotificationPermission();

  Future<void> schedule({
    required String id,
    required int generation,
    required DateTime triggerUtc,
    required String title,
    String? body,
    required String channelId,
  });

  Future<void> cancel(String id);

  Future<void> rescheduleAll();
}

class ReminderRepository implements ReminderChannel {
  ReminderRepository({MethodChannel? channel})
    : _channel = channel ?? const MethodChannel('ir.ravaal.app/reminders');

  final MethodChannel _channel;

  @override
  Future<bool> hasExactAlarmPermission() async {
    try {
      final result = await _channel.invokeMethod<bool>('hasExactAlarm');
      return result ?? false;
    } on Object {
      return false;
    }
  }

  @override
  Future<void> requestExactAlarmPermission() async {
    await _channel.invokeMethod<void>('requestExactAlarm');
  }

  @override
  Future<bool> hasNotificationPermission() async {
    try {
      final result = await _channel.invokeMethod<bool>(
        'hasNotificationPermission',
      );
      return result ?? false;
    } on Object {
      return false;
    }
  }

  @override
  Future<void> requestNotificationPermission() async {
    await _channel.invokeMethod<void>('requestNotificationPermission');
  }

  @override
  Future<void> schedule({
    required String id,
    required int generation,
    required DateTime triggerUtc,
    required String title,
    String? body,
    required String channelId,
  }) async {
    await _channel.invokeMethod<void>('schedule', {
      'id': id,
      'generation': generation,
      'triggerUtc': triggerUtc.toUtc().toIso8601String(),
      'title': title,
      'body': body,
      'channelId': channelId,
    });
  }

  @override
  Future<void> cancel(String id) async {
    await _channel.invokeMethod<void>('cancel', {'id': id});
  }

  @override
  Future<void> rescheduleAll() async {
    await _channel.invokeMethod<void>('rescheduleAll');
  }
}
