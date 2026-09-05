package ir.ravaal.app

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private val billing = BillingHandler(this)
    private val reminders = ReminderScheduler(this)

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "ir.ravaal.app/billing").setMethodCallHandler(billing)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "ir.ravaal.app/reminders").setMethodCallHandler(reminders)
    }

    override fun onDestroy() {
        billing.unbind()
        super.onDestroy()
    }
}
