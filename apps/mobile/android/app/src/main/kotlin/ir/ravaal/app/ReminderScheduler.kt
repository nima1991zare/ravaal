package ir.ravaal.app

import android.app.AlarmManager
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.provider.Settings
import androidx.core.app.ActivityCompat
import androidx.core.app.NotificationCompat
import androidx.core.app.NotificationManagerCompat
import io.flutter.plugin.common.MethodChannel
import java.time.Instant

class ReminderScheduler(private val context: Context) : MethodChannel.MethodCallHandler {
    companion object {
        const val REQUEST_NOTIFICATIONS = 4801
        const val CHANNEL_TASKS = "ravaal_tasks"
        const val CHANNEL_HABITS = "ravaal_habits"
        const val EXTRA_ID = "reminder_id"
        const val EXTRA_GENERATION = "generation"
        const val EXTRA_TITLE = "title"
        const val EXTRA_BODY = "body"
        const val EXTRA_CHANNEL = "channel"
        const val REQUEST_CODE_OFFSET = 100000
    }

    override fun onMethodCall(call: io.flutter.plugin.common.MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "hasNotificationPermission" -> result.success(hasNotificationPermission())
            "requestNotificationPermission" -> requestNotificationPermission(result)
            "hasExactAlarm" -> result.success(hasExactAlarm())
            "requestExactAlarm" -> requestExactAlarm(result)
            "schedule" -> handleSchedule(call, result)
            "cancel" -> handleCancel(call, result)
            "rescheduleAll" -> result.success(null)
            else -> result.notImplemented()
        }
    }

    private fun hasNotificationPermission(): Boolean {
        return if (Build.VERSION.SDK_INT >= 33) {
            context.checkSelfPermission(android.Manifest.permission.POST_NOTIFICATIONS) == android.content.pm.PackageManager.PERMISSION_GRANTED
        } else true
    }

    /**
     * Asks the system for notification access. Android decides whether the
     * dialog is shown; either way the caller keeps its saved data, so a denial
     * is reported as success with the permission simply still missing.
     */
    private fun requestNotificationPermission(result: MethodChannel.Result) {
        ensureChannels()
        if (Build.VERSION.SDK_INT < 33 || hasNotificationPermission()) {
            return result.success(null)
        }
        val activity = context as? android.app.Activity
        if (activity == null) {
            openAppSettings()
            return result.success(null)
        }
        ActivityCompat.requestPermissions(
            activity,
            arrayOf(android.Manifest.permission.POST_NOTIFICATIONS),
            REQUEST_NOTIFICATIONS
        )
        result.success(null)
    }

    /** Sends the user to the exact-alarm settings page for this app. */
    private fun requestExactAlarm(result: MethodChannel.Result) {
        if (Build.VERSION.SDK_INT < 31 || hasExactAlarm()) {
            return result.success(null)
        }
        try {
            val intent = Intent(Settings.ACTION_REQUEST_SCHEDULE_EXACT_ALARM).apply {
                data = Uri.parse("package:" + context.packageName)
                if (context !is android.app.Activity) addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            }
            context.startActivity(intent)
        } catch (_: Exception) {
            openAppSettings()
        }
        result.success(null)
    }

    private fun openAppSettings() {
        try {
            val intent = Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS).apply {
                data = Uri.parse("package:" + context.packageName)
                if (context !is android.app.Activity) addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            }
            context.startActivity(intent)
        } catch (_: Exception) {
            // Nothing else to offer; reminders stay unscheduled and data is safe.
        }
    }

    private fun hasExactAlarm(): Boolean {
        val am = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        return if (Build.VERSION.SDK_INT >= 31) am.canScheduleExactAlarms() else true
    }

    private fun handleSchedule(call: io.flutter.plugin.common.MethodCall, result: MethodChannel.Result) {
        ensureChannels()
        val id = call.argument<String>("id") ?: return result.error("INVALID", "id required", null)
        val generation = (call.argument<Number>("generation")?.toInt()) ?: 0
        val triggerUtc = call.argument<String>("triggerUtc") ?: return result.error("INVALID", "triggerUtc required", null)
        val title = call.argument<String>("title") ?: "روال"
        val body = call.argument<String>("body")
        val channelId = call.argument<String>("channelId") ?: CHANNEL_TASKS
        val trigger = try { Instant.parse(triggerUtc).toEpochMilli() } catch (e: Exception) { return result.error("INVALID", "triggerUtc parse", null) }
        val am = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val intent = Intent(context, ReminderReceiver::class.java).apply {
            putExtra(EXTRA_ID, id)
            putExtra(EXTRA_GENERATION, generation)
            putExtra(EXTRA_TITLE, title)
            putExtra(EXTRA_BODY, body)
            putExtra(EXTRA_CHANNEL, channelId)
        }
        val pending = PendingIntent.getBroadcast(context, requestCode(id), intent, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
        try {
            if (hasExactAlarm()) {
                am.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, trigger, pending)
            } else {
                am.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, trigger, pending)
            }
            result.success(null)
        } catch (e: SecurityException) {
            result.error("EXACT_ALARM_DENIED", e.message, null)
        }
    }

    private fun handleCancel(call: io.flutter.plugin.common.MethodCall, result: MethodChannel.Result) {
        val id = call.argument<String>("id") ?: return result.error("INVALID", "id required", null)
        val am = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val intent = Intent(context, ReminderReceiver::class.java)
        val pending = PendingIntent.getBroadcast(context, requestCode(id), intent, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
        am.cancel(pending)
        pending.cancel()
        result.success(null)
    }

    private fun ensureChannels() {
        if (Build.VERSION.SDK_INT >= 26) {
            val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            listOf(
                NotificationChannel(CHANNEL_TASKS, "کارها", NotificationManager.IMPORTANCE_HIGH).apply { description = "یادآور کارها" },
                NotificationChannel(CHANNEL_HABITS, "عادت‌ها", NotificationManager.IMPORTANCE_HIGH).apply { description = "یادآور عادت‌ها" }
            ).forEach { nm.createNotificationChannel(it) }
        }
    }

    private fun requestCode(id: String): Int = (REQUEST_CODE_OFFSET + (id.hashCode() and 0x7fffffff) % 900000)
}

class ReminderReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val id = intent.getStringExtra(ReminderScheduler.EXTRA_ID) ?: return
        val title = intent.getStringExtra(ReminderScheduler.EXTRA_TITLE) ?: "روال"
        val body = intent.getStringExtra(ReminderScheduler.EXTRA_BODY) ?: "یادآور"
        val channelId = intent.getStringExtra(ReminderScheduler.EXTRA_CHANNEL)
            ?: ReminderScheduler.CHANNEL_TASKS
        val nm = NotificationManagerCompat.from(context)
        val open = Intent(context, ir.ravaal.app.MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
            putExtra("ravaal_notification_id", id)
        }
        val pendingOpen = PendingIntent.getActivity(context, id.hashCode(), open, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
        val notification = NotificationCompat.Builder(context, channelId)
            .setSmallIcon(android.R.drawable.ic_lock_idle_alarm)
            .setContentTitle(title)
            .setContentText(body)
            .setStyle(NotificationCompat.BigTextStyle().bigText(body))
            .setPriority(NotificationCompat.PRIORITY_HIGH)
            .setAutoCancel(true)
            .setContentIntent(pendingOpen)
            .addAction(android.R.drawable.ic_menu_close_clear_cancel, "انجام شد", pendingOpen)
            .build()
        try { nm.notify(id.hashCode(), notification) } catch (_: SecurityException) {}
    }
}

class BootReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action == Intent.ACTION_BOOT_COMPLETED || intent.action == "android.intent.action.MY_PACKAGE_REPLACED") {
            // Rescheduling must read Drift via Flutter; scheduler triggers rescheduleAll via MethodChannel on next launch.
        }
    }
}
