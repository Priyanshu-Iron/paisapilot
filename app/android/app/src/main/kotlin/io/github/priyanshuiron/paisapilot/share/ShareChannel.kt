package io.github.priyanshuiron.paisapilot.share

import android.app.Activity
import android.content.ActivityNotFoundException
import android.content.Intent
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.StandardMethodCodec
import java.util.concurrent.atomic.AtomicReference

/**
 * Hands files that were shared with PaisaPilot, or chosen for it, to Dart, and takes the password
 * off a statement. `SharedIntake` is the other end.
 *
 * Each file is handed over once. No file or password is stored, logged or sent anywhere here.
 */
class ShareChannel(private val activity: Activity, messenger: BinaryMessenger) {
    private val app = activity.applicationContext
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
            when (call.method) {
                "take" -> result.success(readShared(waiting.getAndSet(emptyList()), app.packageName))
                "choose" -> {
                    activity.runOnUiThread(::openFileList)
                    result.success(null)
                }
                "unlock" -> try {
                    result.success(unlock(call.argument("bytes")!!, call.argument("password")!!))
                } catch (_: CannotUnlock) {
                    result.error("cannot_unlock", null, null)
                }
                else -> result.notImplemented()
            }
        }
    }

    /** Needs no permission: the app only gets the files that the person picks. */
    private fun openFileList() {
        val list = Intent(Intent.ACTION_OPEN_DOCUMENT)
            .addCategory(Intent.CATEGORY_OPENABLE)
            .setType("*/*")
            .putExtra(Intent.EXTRA_MIME_TYPES, CHOOSABLE_TYPES)
            .putExtra(Intent.EXTRA_ALLOW_MULTIPLE, true)
        try {
            activity.startActivityForResult(list, CHOOSE_FILES)
        } catch (_: ActivityNotFoundException) {
            // A phone without a file list. Sharing still works.
        }
    }

    /** Main thread only. Does nothing for any other way of opening the app. */
    fun offer(intent: Intent) = offer(itemsIn(intent, app.contentResolver))

    /** Main thread only. Does nothing if the person went back without choosing. */
    fun offerChosen(data: Intent?) {
        if (data != null) offer(chosenIn(data, app.contentResolver))
    }

    private fun offer(items: List<SharedItem>) {
        if (items.isEmpty()) return
        waiting.updateAndGet { it + items }
        channel.invokeMethod("arrived", null)
    }

    fun close() = channel.setMethodCallHandler(null)

    companion object {
        /** Tells this result apart from the ones that plugins ask for. */
        const val CHOOSE_FILES = 0x7a15
    }
}
