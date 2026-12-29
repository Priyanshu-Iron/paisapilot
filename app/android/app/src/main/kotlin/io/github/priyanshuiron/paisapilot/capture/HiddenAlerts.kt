package io.github.priyanshuiron.paisapilot.capture

/**
 * From version 15, Android gives apps like this one a [placeholder] for an alert that may have a
 * one-time code in it. A bank's debit can be taken for one, mostly the first after a restart, until
 * Android has had a closer look. It doesn't send the alert again after that, so this looks at the
 * same one a few times. What Android goes on hiding stays hidden, and only its number is kept.
 *
 * Main thread only.
 */
class HiddenAlerts(
    private val store: Store,
    /** In the phone's language. Null on a version that hides nothing. */
    private val placeholder: String?,
    private val schedule: (Long, () -> Unit) -> Unit,
    private val read: (Posted) -> Unit,
    private val changed: () -> Unit,
) {
    private class Look(val source: String)

    /** By notification. */
    private val waiting = mutableMapOf<String, Look>()

    /** Alerts that stayed hidden. They may be payments, or real one-time codes. */
    var count = store.read(HIDDEN)?.toIntOrNull() ?: 0
        private set

    /** True if [posted] is hidden, and so dealt with here. [again] finds it as Android shows it now. */
    fun offer(posted: Posted, again: () -> Posted?): Boolean {
        if (!isHidden(posted)) return false
        if (posted.key !in waiting) {
            val look = Look(posted.source)
            waiting[posted.key] = look
            look(look, posted.key, 0, again)
        }
        return true
    }

    private fun isHidden(posted: Posted) = placeholder != null && posted.body() == placeholder

    private fun look(look: Look, key: String, tries: Int, again: () -> Posted?) {
        schedule(DELAYS[tries]) {
            if (waiting[key] !== look) return@schedule
            val now = again()
            if (now != null && isHidden(now) && tries < DELAYS.lastIndex) {
                return@schedule look(look, key, tries + 1, again)
            }
            waiting.remove(key)
            if (now != null && !isHidden(now)) return@schedule read(now)
            lost(1)
            changed()
        }
    }

    private fun lost(more: Int) {
        if (more == 0) return
        count += more
        store.write(HIDDEN, count.toString())
    }

    /** Reading isn't allowed any more, so nobody will know what those that wait were. */
    fun stop() {
        lost(waiting.size)
        waiting.clear()
    }

    /** The person turned off [source]. */
    fun stop(source: String) {
        waiting.values.removeAll { it.source == source }
    }

    /** Part of erasing everything. */
    fun forget() {
        waiting.clear()
        forgetCount()
    }

    /** The person has checked. */
    fun forgetCount() {
        count = 0
        store.write(HIDDEN, null)
    }

    private companion object {
        const val HIDDEN = "hidden"
        val DELAYS = longArrayOf(1_000, 4_000, 15_000)
    }
}
