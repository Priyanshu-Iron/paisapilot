package io.github.priyanshuiron.paisapilot.capture

import android.app.NotificationManager
import android.content.ComponentName
import android.content.Context
import android.content.SharedPreferences
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.SystemClock
import android.provider.Settings
import android.service.notification.NotificationListenerService

/**
 * What the notification listener and the screen share. Both run in one process, on its main thread.
 *
 * The ledger belongs to the screen's Flutter engine. The listener never starts an engine of its
 * own, because two copies of the ledger would overwrite each other. While no screen is open,
 * alerts wait in [queue].
 */
class Capture private constructor(private val context: Context) {
    private val store =
        PreferenceStore(context.getSharedPreferences("capture", Context.MODE_PRIVATE))
    private val filter = SourceFilter(store, ::checkAccess)
    private val ids = NotificationIds(store)
    private val reader = AlertReader(filter, ids)
    private val handler = Handler(Looper.getMainLooper())
    private val queue = AlertQueue(
        now = SystemClock::elapsedRealtime,
        schedule = { delay, work -> handler.postDelayed({ work() }, delay) },
        allowed = { filter.accepts(it.source, it.postedAtMs) },
        changed = { screen?.changed() },
        store = store,
    )
    private val listener = ComponentName(context, AlertListener::class.java)
    private var isConnected = false
    private var screen: CaptureChannel? = null

    fun onConnected(activeKeys: () -> List<String>?) {
        // Never import active notifications. Only prune stale opaque IDs.
        queue.clear()
        isConnected = filter.connected(now())
        if (isConnected) runCatching { activeKeys() }.getOrNull()?.let(ids::keepOnly)
        screen?.changed()
    }

    fun onDisconnected() {
        invalidate()
        screen?.changed()
    }

    private fun invalidate() {
        isConnected = false
        filter.accessLost()
        queue.clear()
    }

    private fun checkAccess(): Boolean {
        val access = runCatching { hasAccess() }.getOrDefault(false)
        if (!access) {
            val notify = isConnected
            invalidate()
            if (notify) screen?.changed()
        }
        return access
    }

    fun valid(screen: CaptureChannel, attempt: Long) = queue.valid(screen, attempt)

    fun onPosted(posted: Posted) {
        reader.read(posted)?.let(queue::add)
    }

    fun onCleared(source: String, key: String) {
        if (source in supportedSources) ids.cleared(key)
    }

    fun open(screen: CaptureChannel) {
        this.screen = screen
        queue.connect(screen)
        // Android can leave the listener unbound after an update, with access still given.
        if (checkAccess() && !isConnected) {
            runCatching { NotificationListenerService.requestRebind(listener) }
        }
    }

    /** Does nothing if another screen has taken over. */
    fun close(screen: CaptureChannel) {
        if (this.screen !== screen) return
        this.screen = null
        queue.disconnect()
    }

    fun choose(source: String, on: Boolean) {
        check(!filter.eraseFailed)
        filter.choose(source, on, now())
        if (!on) queue.dropFrom(source)
    }

    fun setPaused(on: Boolean) {
        check(!filter.eraseFailed)
        filter.setPaused(on, now())
        if (on) queue.clear()
    }

    fun forget(): Boolean {
        queue.clear(erase = true)
        return filter.forget()
    }

    fun status(): Map<String, Any> {
        check(!filter.eraseFailed)
        val access = checkAccess()
        return mapOf(
            "access" to access,
            "connected" to (access && isConnected),
            "paused" to filter.paused,
            "chosen" to filter.chosen.toList(),
            "installed" to supportedSources.filter {
                context.packageManager.getLaunchIntentForPackage(it) != null
            },
            "missed" to queue.missed,
            "unsaved" to queue.unsaved,
            "stalled" to queue.stalled,
        )
    }

    private fun hasAccess(): Boolean =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O_MR1) {
            context.getSystemService(NotificationManager::class.java)
                .isNotificationListenerAccessGranted(listener)
        } else {
            Settings.Secure.getString(context.contentResolver, "enabled_notification_listeners")
                .orEmpty()
                .split(':')
                .any { ComponentName.unflattenFromString(it) == listener }
        }

    private fun now() = System.currentTimeMillis()

    companion object {
        private var shared: Capture? = null

        fun of(context: Context): Capture =
            shared ?: Capture(context.applicationContext).also { shared = it }
    }
}

/** Android backup and device transfer leave these out, like the rest of the app's data. */
private class PreferenceStore(private val preferences: SharedPreferences) : Store {
    override fun read(name: String): String? = preferences.getString(name, null)

    override fun write(name: String, value: String?) =
        preferences.edit().putString(name, value).apply()

    override fun clearAndCommit() = preferences.edit().clear().commit()

    override fun names(): Set<String> = preferences.all.keys.toSet()
}
