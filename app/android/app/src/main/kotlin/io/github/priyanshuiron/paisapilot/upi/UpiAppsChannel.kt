package io.github.priyanshuiron.paisapilot.upi

import android.content.Context
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.StandardMethodCodec

/**
 * Tells one screen's Flutter engine which apps can open a UPI link or have readable alerts. `UpiDiscovery` in Dart is the
 * other end.
 *
 * Android is asked only when Dart asks. Nothing is kept, logged or sent anywhere.
 */
class UpiAppsChannel(context: Context, messenger: BinaryMessenger) {
    private val packages = context.applicationContext.packageManager

    // Reading names opens other apps' resources, which is too slow for the main thread.
    private val channel = MethodChannel(
        messenger,
        "paisapilot/upi_apps",
        StandardMethodCodec.INSTANCE,
        messenger.makeBackgroundTaskQueue(),
    )

    init {
        channel.setMethodCallHandler { call, result ->
            answer(call, result) { upiHandlers(packages) + supportedApps(packages) }
        }
    }

    fun close() = channel.setMethodCallHandler(null)
}

/** The only thing to ask for is the list. There is no way to open an app or start a payment. */
internal fun answer(
    call: MethodCall,
    result: MethodChannel.Result,
    handlers: () -> List<UpiHandler>,
) {
    if (call.method != "installed") {
        result.notImplemented()
        return
    }
    val apps = try {
        upiApps(handlers())
    } catch (_: RuntimeException) {
        // The message could name an app, so only the fact that it failed is passed on.
        result.error("discovery_unavailable", null, null)
        return
    }
    result.success(apps)
}
