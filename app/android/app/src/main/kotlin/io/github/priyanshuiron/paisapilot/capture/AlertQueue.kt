package io.github.priyanshuiron.paisapilot.capture

enum class Delivery { SAVED, REJECTED, UNSAVED }

interface AlertReceiver {
    fun take(alert: Alert, attempt: Long, done: (Delivery) -> Unit)
}

/**
 * Main thread only. The timer and acknowledgement closures never capture an alert.
 *
 * Alerts live in memory, for up to a day, and are never written to storage. [store] gets one number, so a loss still shows after Android has stopped
 * the app: how many were missed, counting those that were waiting at the time.
 */
class AlertQueue(
    private val now: () -> Long,
    private val schedule: (Long, () -> Unit) -> Unit,
    private val allowed: (Alert) -> Boolean,
    private val changed: () -> Unit,
    private val store: Store,
    private val limit: Int = 50,
) {
    private class Item(val alert: Alert, val expires: Long) {
        var tries = 0
        var retryAt = 0L
    }

    init {
        require(limit > 0)
    }

    private val waiting = mutableListOf<Item>()
    private var receiver: AlertReceiver? = null
    private var sending: Item? = null
    private var attempt = 0L

    var missed = store.read(MISSED)?.toIntOrNull() ?: 0
        private set
    val unsaved get() = waiting.any { it.retryAt > 0 }
    var stalled = false
        private set

    fun add(alert: Alert) {
        expire()
        if (waiting.size == limit) {
            val index = waiting.indexOfFirst { it !== sending }
            if (index >= 0) waiting.removeAt(index)
            missed++
            changed()
            if (index < 0) return
        }
        waiting.add(Item(alert, now() + LIFETIME))
        remember()
        schedule(LIFETIME, ::sendNext)
        sendNext()
    }

    private fun remember() {
        val count = missed + waiting.size
        store.write(MISSED, if (count == 0) null else count.toString())
    }

    fun connect(to: AlertReceiver) {
        if (receiver !== to) disconnect()
        receiver = to
        sendNext()
    }

    fun disconnect() {
        receiver = null
        val item = sending ?: return
        sending = null
        if (item.tries >= MAX_TRIES) {
            waiting.remove(item)
            missed++
            stalled = true
            remember()
        }
    }

    fun dropFrom(source: String) {
        if (sending?.alert?.source == source) sending = null
        waiting.removeAll { it.alert.source == source }
        remember()
        sendNext()
    }

    fun clear(erase: Boolean = false) {
        sending = null
        missed = if (erase) 0 else missed + waiting.size
        stalled = false
        waiting.clear()
        remember()
    }

    fun valid(to: AlertReceiver, token: Long): Boolean {
        val current = sending ?: return false
        return to === receiver && token == attempt && current.expires > now() && allowed(current.alert)
    }

    private fun expire() {
        val time = now()
        val before = waiting.size
        waiting.removeAll { it.expires <= time }
        if (waiting.size != before) {
            if (sending !in waiting) sending = null
            missed += before - waiting.size
            remember()
            changed()
        }
    }

    private fun sendNext() {
        expire()
        val to = receiver ?: return
        if (sending != null) return
        val next = waiting.firstOrNull { it.retryAt <= now() } ?: return
        if (!allowed(next.alert)) {
            clear()
            changed()
            return
        }
        sending = next
        next.tries++
        val token = ++attempt
        schedule(TIMEOUT) { finish(token, Delivery.UNSAVED) }
        try {
            to.take(next.alert, token) { finish(token, it) }
        } catch (_: RuntimeException) {
            finish(token, Delivery.UNSAVED)
        }
    }

    private fun finish(token: Long, result: Delivery) {
        if (token != attempt) return
        val item = sending ?: return
        sending = null
        waiting.remove(item)
        val wasStalled = stalled
        when {
            result == Delivery.SAVED -> stalled = false
            result == Delivery.UNSAVED && item.tries < MAX_TRIES -> {
                // Give other alerts a turn. A temporary storage failure can recover on its own.
                val delay = 1000L * item.tries
                item.retryAt = now() + delay
                waiting.add(item)
                schedule(delay, ::sendNext)
            }
            else -> {
                missed++
                if (result == Delivery.UNSAVED) stalled = true
            }
        }
        remember()
        if (result != Delivery.SAVED || item.tries > 1 || wasStalled) changed()
        sendNext()
    }

    private companion object {
        // Long enough for someone who opens the app once a day.
        const val LIFETIME = 24 * 3_600_000L
        const val TIMEOUT = 5_000L
        const val MAX_TRIES = 3
        const val MISSED = "missed"
    }
}
