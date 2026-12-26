package io.github.priyanshuiron.paisapilot.share

import android.content.Context
import android.content.Intent
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.StandardMethodCodec
import java.util.concurrent.atomic.AtomicReference

/**
 * Hands images and PDFs that were shared with PaisaPilot to Dart. `SharedIntake` is the other end.
 *
 * Each share is handed over once. Nothing is copied to a file, logged or sent anywhere here.
 */
class ShareChannel(context: Context, messenger: BinaryMessenger) {
    private val app = context.applicationContext
    private val waiting = AtomicReference<List<SharedItem>>(emptyList())

    // Reading files is too slow for the main thread.
    private val channel = MethodChannel(
        messenger,
        "paisapilot/shared",
        StandardMethodCodec.INSTANCE,
        messenger.makeBackgroundTaskQueue(),
    )

    init {
        channel.setMethodCallHandler { call, result ->
            if (call.method == "take") {
                result.success(readShared(waiting.getAndSet(emptyList()), app.packageName))
            } else {
                result.notImplemented()
            }
        }
    }

    /** Main thread only. Does nothing for any other way of opening the app. */
    fun offer(intent: Intent) {
        val items = itemsIn(intent, app.contentResolver)
        if (items.isEmpty()) return
        waiting.updateAndGet { it + items }
        channel.invokeMethod("arrived", null)
    }

    fun close() = channel.setMethodCallHandler(null)
}
