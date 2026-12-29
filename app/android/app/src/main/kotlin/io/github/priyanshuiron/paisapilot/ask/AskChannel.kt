package io.github.priyanshuiron.paisapilot.ask

import android.app.KeyguardManager
import android.app.RemoteInput
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.Handler
import android.os.Looper
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import io.github.priyanshuiron.paisapilot.open.LONGEST

/** Lets the open ledger ask, and takes answers to it. `AskWhatFor` in Dart is the other end. */
class AskChannel(context: Context, messenger: BinaryMessenger) {
    private val asking = Asking.of(context)
    private val channel = MethodChannel(messenger, "paisapilot/ask")

    init {
        channel.setMethodCallHandler { call, result ->
            try {
                answer(call, result)
            } catch (_: RuntimeException) {
                result.error("ask_unavailable", null, null)
            }
        }
        live = this
    }

    private fun answer(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "status" -> return result.success(
                mapOf("on" to asking.on, "allowed" to asking.allowed, "showing" to asking.showing),
            )
            "turnOn" -> asking.turnOn(call.arguments<Map<String, String>>()!!)
            "turnOff" -> check(asking.forget())
            "show" -> asking.show(
                Question(
                    id = call.argument("id")!!,
                    title = call.argument("title")!!,
                    text = call.argument("text")!!,
                    private = call.argument("private")!!,
                    choices = choices(call, "choices"),
                    actions = choices(call, "actions"),
                    quiet = call.argument("quiet")!!,
                    brief = call.argument("brief")!!,
                ),
            )
            "cancel" -> asking.cancel(call.arguments<String>()!!)
            else -> return result.notImplemented()
        }
        result.success(null)
    }

    private fun choices(call: MethodCall, name: String) =
        call.argument<List<Map<String, String>>>(name)!!.map { Choice(it["code"]!!, it["label"]!!) }

    fun close() {
        channel.setMethodCallHandler(null)
        if (live === this) live = null
    }

    companion object {
        /** Null while no screen, and so no ledger, is open. */
        private var live: AskChannel? = null

        /** [done] gets true once the ledger has dealt with it, and false if it hasn't in time. */
        internal fun pass(id: String, code: String, value: String?, done: (Boolean) -> Unit) {
            val channel = live?.channel ?: return done(false)
            var over = false
            fun finish(saved: Boolean) {
                if (over) return
                over = true
                done(saved)
            }
            Handler(Looper.getMainLooper()).postDelayed({ finish(false) }, TIMEOUT)
            channel.invokeMethod(
                "answer",
                mapOf("id" to id, "code" to code, "value" to value),
                object : MethodChannel.Result {
                    override fun success(result: Any?) = finish(true)

                    override fun error(code: String, message: String?, details: Any?) = finish(false)

                    override fun notImplemented() = finish(false)
                },
            )
        }

        // Android gives a receiver ten seconds.
        private const val TIMEOUT = 8_000L
    }
}

/** Gets a tap on one of our own notifications. No other app can send to it. */
class AskReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val id = intent.getStringExtra("id") ?: return
        val code = intent.getStringExtra("code") ?: return
        val asking = Asking.of(context)
        if (code == Asking.LATER) return asking.cancel(id)
        // A phone that shows everything while locked could be in anyone's hands.
        if (context.getSystemService(KeyguardManager::class.java).isDeviceLocked) return
        val value = if (code == Asking.TYPED) {
            RemoteInput.getResultsFromIntent(intent)?.getCharSequence(Asking.TYPED)?.take(LONGEST)?.toString()
        } else {
            intent.getStringExtra("value")
        }
        val pending = goAsync()
        AskChannel.pass(id, code, value) { saved ->
            if (!saved) asking.unsaved(id, code, value)
            pending.finish()
        }
    }
}
