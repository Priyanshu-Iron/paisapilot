package io.github.priyanshuiron.paisapilot.capture

/**
 * The only apps whose alerts can ever be read: four UPI apps, then six bank apps. Each bank app's
 * ID is from the bank's own Google Play page, checked on 26 December 2026. None is on until the
 * person chooses it.
 *
 * `AlertParser.sources` in Dart has the same list, and so does the manifest. A Dart test compares
 * all three.
 */
val supportedSources = setOf(
    "com.phonepe.app",
    "com.google.android.apps.nbu.paisa.user",
    "net.one97.paytm",
    "in.org.npci.upiapp",
    "com.kotak811mobilebankingapp.instantsavingsupiscanandpayrecharge",
    "com.msf.kbank.mobile",
    "com.sbi.lotusintouch",
    "com.hdfcbank.android.now",
    "com.csam.icici.bank.imobile",
    "com.axis.mobile",
)

/** Small values kept between runs: preferences on a phone, a map in tests. Never alert text. */
interface Store {
    fun read(name: String): String?

    /** A null [value] removes it. */
    fun write(name: String, value: String?)

    fun names(): Set<String>

    fun clearAndCommit(): Boolean
}

/**
 * Decides which notifications may be read, from their app and post time alone.
 *
 * Each chosen app has a moment from which its alerts count. Choosing the app, getting access and
 * ending a pause set it to now, so nothing from before then is read.
 */
class SourceFilter(private val store: Store, private val hasAccess: () -> Boolean) {
    // Permission continuity can never be inferred from disk.
    private var connectedAt: Long? = null
    var eraseFailed = false
        private set

    fun forget(): Boolean {
        // A failed SharedPreferences commit may already have changed its in-memory view.
        eraseFailed = true
        eraseFailed = !store.clearAndCommit()
        return !eraseFailed
    }

    val chosen: Set<String>
        get() = supportedSources.filter { store.read(since(it)) != null }.toSet()

    val paused: Boolean
        get() = store.read(PAUSED) != null

    fun choose(source: String, on: Boolean, now: Long) {
        if (source !in supportedSources || on == (source in chosen)) return
        store.write(since(source), if (on) now.toString() else null)
    }

    fun setPaused(on: Boolean, now: Long) {
        if (on == paused) return
        store.write(PAUSED, if (on) "yes" else null)
        if (!on) startFrom(now)
    }

    fun connected(now: Long): Boolean {
        connectedAt = if (hasAccess()) now else null
        return connectedAt != null
    }

    fun accessLost() {
        connectedAt = null
    }

    fun accepts(source: String, postedAtMs: Long): Boolean {
        if (eraseFailed) return false
        if (!hasAccess()) {
            accessLost()
            return false
        }
        val start = connectedAt ?: return false
        if (paused || source !in supportedSources) return false
        val from = store.read(since(source))?.toLongOrNull() ?: return false
        return postedAtMs > start && postedAtMs >= from
    }

    private fun startFrom(now: Long) = chosen.forEach { store.write(since(it), now.toString()) }

    private fun since(source: String) = "since:$source"

    private companion object {
        const val PAUSED = "paused"
    }
}
