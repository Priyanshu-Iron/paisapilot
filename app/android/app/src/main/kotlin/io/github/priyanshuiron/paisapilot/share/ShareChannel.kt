package io.github.priyanshuiron.paisapilot.share

import android.app.Activity
import android.content.ActivityNotFoundException
import android.content.Intent
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.StandardMethodCodec
import java.util.concurrent.atomic.AtomicReference

/** What was shared and that Dart hasn't asked for yet. Only in memory. */
internal class Inbox {
    private val files = AtomicReference<List<SharedItem>>(emptyList())
    private val message = AtomicReference<String?>()

    fun put(items: List<SharedItem>) {
        files.updateAndGet { it + items }
    }

    fun put(words: String) = message.set(words)

    fun takeFiles(): List<SharedItem> = files.getAndSet(emptyList())

    fun takeMessage(): String? = message.getAndSet(null)

    fun clear() {
        takeFiles()
        takeMessage()
    }
}

/**
 * Hands files and messages that were shared with PaisaPilot, or files chosen for it, to Dart, and takes the password
 * off a statement. `SharedIntake` is the other end.
 *
 * Each is handed over once. No file, message or password is stored, logged or sent anywhere here.
 */
class ShareChannel(private val activity: Activity, messenger: BinaryMessenger) {
    private val app = activity.applicationContext
    private val inbox = Inbox()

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
                "take" -> result.success(readShared(inbox.takeFiles(), app.packageName))
                "takeMessage" -> result.success(inbox.takeMessage())
                // The ledger is being erased, and this goes with it.
                "discard" -> {
                    inbox.clear()
                    result.success(null)
                }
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

    /**
     * Main thread only. Does nothing for any other way of opening the app. True if [intent] held a
     * message, which should then be let go of.
     */
    fun offer(intent: Intent): Boolean {
        val words = messageIn(intent.action, intent.type) { intent.getCharSequenceExtra(Intent.EXTRA_TEXT) }
        if (words == null) {
            offer(itemsIn(intent, app.contentResolver))
            return false
        }
        inbox.put(words)
        channel.invokeMethod("arrived", null)
        return true
    }

    /** Main thread only. Does nothing if the person went back without choosing. */
    fun offerChosen(data: Intent?) {
        if (data != null) offer(chosenIn(data, app.contentResolver))
    }

    private fun offer(items: List<SharedItem>) {
        if (items.isEmpty()) return
        inbox.put(items)
        channel.invokeMethod("arrived", null)
    }

    fun close() {
        channel.setMethodCallHandler(null)
        inbox.clear()
    }

    companion object {
        /** Tells this result apart from the ones that plugins ask for. */
        const val CHOOSE_FILES = 0x7a15
    }
}
