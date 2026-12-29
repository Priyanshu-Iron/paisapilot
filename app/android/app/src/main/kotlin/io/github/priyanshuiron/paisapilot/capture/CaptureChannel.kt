package io.github.priyanshuiron.paisapilot.capture

import android.app.Activity
import android.content.ActivityNotFoundException
import android.content.Intent
import android.provider.Settings
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/** Connects one screen's Flutter engine to [Capture]. `DeviceCapture` in Dart is the other end. */
class CaptureChannel(private val activity: Activity, messenger: BinaryMessenger) : AlertReceiver {
    private val capture = Capture.of(activity)
    private val channel = MethodChannel(messenger, "paisapilot/capture")

    init {
        channel.setMethodCallHandler { call, result ->
            try {
                answer(call, result)
            } catch (_: RuntimeException) {
                result.error("capture_unavailable", null, null)
            }
        }
    }

    /** Access or the connection changed, so the status on screen is out of date. */
    fun changed() = channel.invokeMethod("changed", null)

    fun close() {
        capture.close(this)
        channel.setMethodCallHandler(null)
    }

    override fun take(alert: Alert, attempt: Long, done: (Delivery) -> Unit) =
        channel.deliver(alert, attempt, done)

    private fun answer(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "ready" -> {
                capture.open(this)
                result.success(null)
                return
            }
            "openAccessSettings" -> {
                result.success(openAccessSettings())
                return
            }
            "status" -> Unit
            "setSource" ->
                capture.choose(call.argument<String>("source")!!, call.argument<Boolean>("on")!!)
            "setPaused" -> capture.setPaused(call.arguments as Boolean)
            "forgetMissed" -> capture.forgetMissed()
            "valid" -> {
                result.success(capture.valid(this, (call.arguments as Number).toLong()))
                return
            }
            "forget" -> {
                result.success(capture.forget())
                return
            }
            else -> {
                result.notImplemented()
                return
            }
        }
        result.success(capture.status())
    }

    /** Only shows Android's own list. The person turns access on or off there. */
    private fun openAccessSettings(): Boolean = try {
        activity.startActivity(Intent(Settings.ACTION_NOTIFICATION_LISTENER_SETTINGS))
        true
    } catch (missing: ActivityNotFoundException) {
        false
    }
}

internal fun MethodChannel.deliver(alert: Alert, attempt: Long, done: (Delivery) -> Unit) = invokeMethod(
    "alert",
    mapOf(
        "id" to alert.id,
        "attempt" to attempt,
        "expanded" to alert.expanded,
        "source" to alert.source,
        "title" to alert.title,
        "body" to alert.body,
        "postedAtMs" to alert.postedAtMs,
    ),
    object : MethodChannel.Result {
        override fun success(result: Any?) = done(Delivery.SAVED)

        override fun error(errorCode: String, errorMessage: String?, errorDetails: Any?) =
            done(if (errorCode == "rejected") Delivery.REJECTED else Delivery.UNSAVED)

        override fun notImplemented() = done(Delivery.UNSAVED)
    },
)
