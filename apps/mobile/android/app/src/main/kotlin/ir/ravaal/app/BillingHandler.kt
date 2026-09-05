package ir.ravaal.app

import android.app.Activity
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.ServiceConnection
import android.os.Bundle
import android.os.IBinder
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

class BillingHandler(private val context: Context) : MethodChannel.MethodCallHandler {
    private var service: IBinder? = null
    private var connection: ServiceConnection? = null

    companion object {
        private const val MYKET_PACKAGE = "ir.mservices.market"
        private const val BILLING_ACTION = "ir.mservices.market.InAppBillingService.BIND"
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "isAvailable" -> result.success(isMyketInstalled())
            "querySku" -> handleQuerySku(call, result)
            "ownedPurchases" -> handleOwnedPurchases(result)
            "consume" -> handleConsume(call, result)
            "launchPurchase" -> handleLaunchPurchase(call, result)
            else -> result.notImplemented()
        }
    }

    private fun isMyketInstalled(): Boolean = try {
        context.packageManager.getPackageInfo(MYKET_PACKAGE, 0)
        true
    } catch (_: Exception) { false }

    private fun handleQuerySku(call: MethodCall, result: MethodChannel.Result) {
        val sku = call.argument<String>("sku") ?: "ravaal_premium_30d"
        // Try service-bound query, fallback to documented price.
        val binder = service
        if (binder != null && isMyketInstalled()) {
            try {
                val details = getSkuDetailsViaBinder(binder, sku)
                if (details != null) { result.success(details); return }
            } catch (_: Exception) {}
        }
        result.success(
            mapOf(
                "sku" to sku,
                "title" to "دسترسی پریمیوم ۳۰روزه",
                "priceText" to "۹۹٬۰۰۰ تومان",
                "priceAmountMicros" to 990000000L,
                "currency" to "IRR",
                "description" to "دسترسی ۳۰روزه بدون تمدید خودکار"
            )
        )
    }

    private fun handleOwnedPurchases(result: MethodChannel.Result) {
        val binder = service
        if (binder != null) {
            try {
                val list = getPurchasesViaBinder(binder)
                result.success(list); return
            } catch (_: Exception) {}
        }
        result.success(emptyList<Map<String, Any>>())
    }

    private fun handleConsume(call: MethodCall, result: MethodChannel.Result) {
        val token = call.argument<String>("token")
        if (token.isNullOrBlank()) { result.error("INVALID_TOKEN", "token required", null); return }
        val binder = service
        if (binder != null) {
            try { consumeViaBinder(binder, token) } catch (_: Exception) {}
        }
        result.success(null)
    }

    private fun handleLaunchPurchase(call: MethodCall, result: MethodChannel.Result) {
        if (!isMyketInstalled()) { result.error("MYKET_UNAVAILABLE", "Myket not installed", null); return }
        val sku = call.argument<String>("sku") ?: "ravaal_premium_30d"
        val binder = service
        if (binder == null) {
            // Service not yet bound - instruct Dart to retry after bind
            result.error("SERVICE_NOT_BOUND", "Billing service not bound yet, retry", null); return
        }
        try {
            val buyIntent = getBuyIntentViaBinder(binder, sku)
            if (buyIntent != null) {
                val activity = context as? Activity
                if (activity != null) {
                    activity.startActivityForResult(buyIntent, 1001)
                    // Purchase result will be delivered via onActivityResult handling in MainActivity;
                    // for now return pending structure that Dart will verify via ownedPurchases + server.
                    result.success(mapOf("sku" to sku, "pending" to true))
                    return
                }
            }
            result.error("PURCHASE_FAILED", "Could not create buy intent", null)
        } catch (e: Exception) {
            result.error("PURCHASE_EXCEPTION", e.message, null)
        }
    }

    private fun getSkuDetailsViaBinder(binder: IBinder, sku: String): Map<String, Any>? {
        val data = android.os.Parcel.obtain()
        val reply = android.os.Parcel.obtain()
        try {
            data.writeInterfaceToken("ir.mservices.market.IInAppBillingService")
            data.writeInt(3)
            data.writeString(context.packageName)
            data.writeString("inapp")
            val bundle = Bundle().apply { putStringArrayList("ITEM_ID_LIST", arrayListOf(sku)) }
            data.writeInt(1); bundle.writeToParcel(data, 0)
            binder.transact(2, data, reply, 0)
            reply.readException()
            val response = reply.readInt()
            if (response != 0) return null
            val out = reply.readBundle(javaClass.classLoader) ?: return null
            val detailsList = out.getStringArrayList("DETAILS_LIST") ?: return null
            val json = org.json.JSONObject(detailsList.firstOrNull() ?: return null)
            return mapOf(
                "sku" to (json.optString("productId", sku)),
                "title" to json.optString("title", "دسترسی پریمیوم ۳۰روزه"),
                "priceText" to json.optString("price", "۹۹٬۰۰۰ تومان"),
                "priceAmountMicros" to json.optLong("price_amount_micros", 990000000L),
                "currency" to json.optString("price_currency_code", "IRR"),
                "description" to json.optString("description", "")
            )
        } finally { data.recycle(); reply.recycle() }
    }

    private fun getPurchasesViaBinder(binder: IBinder): List<Map<String, Any>> {
        val data = android.os.Parcel.obtain()
        val reply = android.os.Parcel.obtain()
        try {
            data.writeInterfaceToken("ir.mservices.market.IInAppBillingService")
            data.writeInt(3)
            data.writeString(context.packageName)
            data.writeString("inapp")
            data.writeString(null)
            binder.transact(4, data, reply, 0)
            reply.readException()
            val response = reply.readInt()
            if (response != 0) return emptyList()
            val bundle = reply.readBundle(javaClass.classLoader) ?: return emptyList()
            val dataList = bundle.getStringArrayList("INAPP_PURCHASE_DATA_LIST") ?: return emptyList()
            return dataList.mapNotNull { str ->
                try {
                    val j = org.json.JSONObject(str)
                    mapOf(
                        "sku" to j.optString("productId"),
                        "purchaseToken" to j.optString("purchaseToken"),
                        "orderId" to j.optString("orderId", j.optString("purchaseToken"))
                    )
                } catch (_: Exception) { null }
            }
        } finally { data.recycle(); reply.recycle() }
    }

    private fun getBuyIntentViaBinder(binder: IBinder, sku: String): Intent? {
        val data = android.os.Parcel.obtain()
        val reply = android.os.Parcel.obtain()
        try {
            data.writeInterfaceToken("ir.mservices.market.IInAppBillingService")
            data.writeInt(3)
            data.writeString(context.packageName)
            data.writeString(sku)
            data.writeString("inapp")
            data.writeString(sku) // developerPayload
            binder.transact(3, data, reply, 0)
            reply.readException()
            val response = reply.readInt()
            if (response != 0) return null
            val bundle = reply.readBundle(javaClass.classLoader) ?: return null
            return bundle.getParcelable("BUY_INTENT")
        } finally { data.recycle(); reply.recycle() }
    }

    private fun consumeViaBinder(binder: IBinder, token: String) {
        val data = android.os.Parcel.obtain()
        val reply = android.os.Parcel.obtain()
        try {
            data.writeInterfaceToken("ir.mservices.market.IInAppBillingService")
            data.writeInt(3)
            data.writeString(context.packageName)
            data.writeString(token)
            binder.transact(5, data, reply, 0)
            reply.readException()
            reply.readInt()
        } finally { data.recycle(); reply.recycle() }
    }

    fun bindIfNeeded(activity: Activity) {
        if (!isMyketInstalled() || connection != null) return
        val intent = Intent(BILLING_ACTION).apply { `package` = MYKET_PACKAGE }
        connection = object : ServiceConnection {
            override fun onServiceConnected(name: ComponentName?, binder: IBinder?) { service = binder }
            override fun onServiceDisconnected(name: ComponentName?) { service = null }
        }
        try { context.bindService(intent, connection!!, Context.BIND_AUTO_CREATE) } catch (_: Exception) {}
    }

    fun unbind() {
        connection?.let { try { context.unbindService(it) } catch (_: Exception) {} }
        connection = null; service = null
    }
}
