package io.github.priyanshuiron.paisapilot.capture

enum class Delivery { SAVED, REJECTED, UNSAVED }

interface AlertReceiver {
    fun take(alert: Alert, attempt: Long, done: (Delivery) -> Unit)
}

/**
 * Main thread only. The timer and acknowledgement closures never capture an alert.
 *
 * Alerts live in memory, for up to a day, and are never written to storage. [store] gets one number, so a loss still shows after Android has stopped
 * the app: how many that [mayBePayment] were lost, counting those that were waiting at the time.
 * Losing an advert loses nothing, so it is never counted.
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
        val counts = mayBePayment("${alert.title} ${alert.body} ${alert.expanded}")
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

    var missed = store.read(LOST)?.toIntOrNull() ?: 0
        private set

    /** Up to v0.5.0 one number counted adverts too. It is kept apart, as nobody can split it now. */
    var earlierMissed = store.read(EARLIER)?.toIntOrNull() ?: 0
        private set
    /** How many payments may be waiting. An update of an alert is no other payment. */
    val payments: Int get() = waiting.filter { it.counts }.distinctBy { it.alert.id }.size
    val unsaved get() = waiting.any { it.retryAt > 0 }
    var stalled = false
        private set

    fun add(alert: Alert) {
        expire()
        val item = Item(alert, now() + LIFETIME)
        if (waiting.size == limit) {
            val others = waiting.filter { it !== sending }
            // Make room by dropping an advert if there is one, and never drop a payment for one.
            val drop = others.firstOrNull { !it.counts } ?: others.firstOrNull().takeIf { item.counts }
            waiting.remove(drop)
            if ((drop ?: item).counts) missed++
            changed()
            if (drop == null) return remember()
        }
        waiting.add(item)
        remember()
        schedule(LIFETIME, ::sendNext)
        sendNext()
    }

    private fun remember() {
        val count = missed + waiting.count { it.counts }
        store.write(LOST, if (count == 0) null else count.toString())
    }

    /** The person has seen the counts. Alerts still waiting count again if they are lost. */
    fun forgetMissed() {
        missed = 0
        earlierMissed = 0
        store.write(EARLIER, null)
        remember()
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
            if (item.counts) missed++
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
        missed += waiting.count { it.counts }
        stalled = false
        waiting.clear()
        if (erase) forgetMissed() else remember()
    }

    fun valid(to: AlertReceiver, token: Long): Boolean {
        val current = sending ?: return false
        return to === receiver && token == attempt && current.expires > now() && allowed(current.alert)
    }

    private fun expire() {
        val time = now()
        val expired = waiting.filter { it.expires <= time }
        if (expired.isNotEmpty()) {
            waiting.removeAll(expired)
            if (sending !in waiting) sending = null
            missed += expired.count { it.counts }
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
                if (item.counts) missed++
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
        const val LOST = "lost"
        const val EARLIER = "missed"
    }
}
