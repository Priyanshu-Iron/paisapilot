package io.github.priyanshuiron.paisapilot.open

import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.net.Uri
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import io.github.priyanshuiron.paisapilot.MainActivity

internal const val OPEN_AT = "io.github.priyanshuiron.paisapilot.OPEN_AT"

/** Nobody needs more to say what a payment was for. */
internal const val LONGEST = 100
private const val LONGEST_ID = 200

/** The places a tap outside the app can lead to. The last two are about one entry. */
private val places = setOf("today", "save", "review", "add", "entry", "answer")

/** Where the app should open, and for an answer, what the person said. */
internal data class Opening(
    val to: String,
    val id: String? = null,
    val code: String? = null,
    val value: String? = null,
) {
    /** Android keeps this for as long as the notification or widget shows it, and not on disk. */
    fun from(context: Context): PendingIntent {
        val intent = Intent(context, MainActivity::class.java)
            .setAction(OPEN_AT)
            // Two PendingIntents that differ only in their extras would be one.
            .setData(Uri.Builder().scheme("paisapilot").authority(to).appendPath(id.orEmpty()).build())
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            .putExtra("to", to)
            .putExtra("id", id)
            .putExtra("code", code)
            .putExtra("value", value)
        return PendingIntent.getActivity(
            context,
            0,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
    }
}

/**
 * Null for any other way of opening the app. Another app can send this too, but it can only show a
 * screen: an answer needs the random ID of an entry that is still waiting for one.
 */
internal fun openingOf(action: String?, extra: (String) -> String?): Opening? {
    if (action != OPEN_AT) return null
    val to = extra("to")
    if (to !in places) return null
    val id = extra("id")?.takeIf { it.isNotEmpty() && it.length <= LONGEST_ID }
    val code = extra("code")
    if (to == "entry" && id == null || to == "answer" && (id == null || code == null)) return null
    return Opening(to!!, id, code, extra("value")?.take(LONGEST))
}

/** Keeps a tap until the ledger is open. `AppOpenings` in Dart is the other end. */
class OpenChannel(messenger: BinaryMessenger) {
    private var waiting: Opening? = null
    private val channel = MethodChannel(messenger, "paisapilot/open")

    init {
        channel.setMethodCallHandler { call, result ->
            if (call.method != "take") return@setMethodCallHandler result.notImplemented()
            val next = waiting
            waiting = null
            result.success(
                next?.let { mapOf("to" to it.to, "id" to it.id, "code" to it.code, "value" to it.value) },
            )
        }
    }

    /** Main thread only. True if [intent] was such a tap. */
    fun offer(intent: Intent): Boolean {
        // Another app can put something in that can't even be unpacked.
        val next = runCatching { openingOf(intent.action, intent::getStringExtra) }.getOrNull() ?: return false
        waiting = next
        channel.invokeMethod("opened", null)
        return true
    }

    fun close() = channel.setMethodCallHandler(null)
}
