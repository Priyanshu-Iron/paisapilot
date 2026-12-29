package io.github.priyanshuiron.paisapilot.capture

import android.app.Notification
import android.service.notification.NotificationListenerService
import android.service.notification.StatusBarNotification

/**
 * Android runs this only while the person has notification access turned on.
 *
 * Android passes on notifications from every app. [Capture] drops the ones it may not read before
 * looking inside them. Nothing is logged or sent anywhere.
 */
class AlertListener : NotificationListenerService() {
    private val capture by lazy { Capture.of(this) }

    override fun onListenerConnected() = capture.onConnected {
        activeNotifications?.filter { it.packageName in supportedSources }?.map { it.key }
    }

    override fun onListenerDisconnected() = capture.onDisconnected()

    override fun onNotificationPosted(sbn: StatusBarNotification) = capture.onPosted(Shown(sbn)) {
        // Null once it was cleared or access was taken away.
        runCatching { getActiveNotifications(arrayOf(sbn.key)) }.getOrNull()?.firstOrNull()?.let(::Shown)
    }

    override fun onNotificationRemoved(sbn: StatusBarNotification) =
        capture.onCleared(sbn.packageName, sbn.key)
}

private class Shown(private val sbn: StatusBarNotification) : Posted {
    override val source: String get() = sbn.packageName
    override val postedAtMs: Long get() = sbn.postTime
    override val key: String get() = sbn.key
    override val isGroupSummary: Boolean
        get() = (sbn.notification.flags and Notification.FLAG_GROUP_SUMMARY) != 0

    override fun title() = text(Notification.EXTRA_TITLE).orEmpty()

    override fun body() = text(Notification.EXTRA_TEXT).orEmpty()

    override fun expanded() = text(Notification.EXTRA_BIG_TEXT).orEmpty()

    // One extra character signals overflow. Never parse a truncated prefix as a payment.
    private fun text(name: String) = sbn.notification.extras.getCharSequence(name)
        ?.take(601)?.toString()
}
