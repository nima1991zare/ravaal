# Reminder Architecture

## Time model

- User intent is stored as local date, local time, IANA timezone and resolution policy.
- Computed trigger is stored in UTC with the timezone database version used.
- `Asia/Tehran` uses device/platform tzdata; no future DST rule is hardcoded.
- Recurrence expands by local calendar rule first and converts each occurrence to UTC afterward.

## Scheduling

```text
Drift reminder transaction
  -> schedule generation increment
  -> Android channel request
  -> Kotlin Scheduler
       exact AlarmManager when user selected exact and OS permits
       inexact allow-while-idle fallback with disclosed limitation
  -> BroadcastReceiver validates reminder + generation
  -> posts notification with deterministic ID
  -> records fired receipt and suppresses duplicates
```

- Exact alarm is requested only after contextual rationale and only for user-created time-critical reminders.
- Denial never prevents saving; settings show precision state and Android settings action.
- Focus timer uses a foreground service and monotonic elapsed time, not a chain of alarms.
- Notification content can be hidden by privacy setting; lock screen defaults to title-hidden summary.

## Recovery triggers

Receivers handle `BOOT_COMPLETED`, package replacement, timezone changed, time/date changed and locale where labels require refresh. Each enqueues bounded rescheduling from Drift; it does not trust stale extras as source of truth.

## Idempotency

Alarm/notification identity derives from reminder UUID plus schedule generation. Completion, deletion, recurrence edit and sibling action cancellation increment generation and cancel prior identities. Receiver atomically checks current generation and fired state before posting.

## Channels and actions

- Channels: tasks, habits/routines, focus timer and service notices; user controls sound/vibration.
- Actions: complete, snooze, open, reschedule.
- Each action is an idempotent native command persisted locally before UI launch and queued for sync.
- Snooze offers accessible fixed choices and custom time; it never mutates the original recurrence rule.

## Diagnostics

Settings report notification permission, exact-alarm capability, battery optimization, channel disabled state, next scheduled reminder and last schedule check. Diagnostic export uses IDs/hashes and timestamps only, never titles or notes.

## Verification matrix

Reboot, app update, force stop behavior explanation, process kill, Doze, battery saver, timezone/time manual change, Tehran boundaries, locale digits, DST historical dates, duplicate intents, completion race and device without GMS are physical-device gates.
