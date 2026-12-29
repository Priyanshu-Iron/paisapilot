package io.github.priyanshuiron.paisapilot.ask

import android.app.KeyguardManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.RemoteInput
import android.content.Context
import android.content.Intent
import android.graphics.drawable.Icon
import android.net.Uri
import android.os.Build
import android.view.View
import android.widget.RemoteViews
import io.github.priyanshuiron.paisapilot.R
import io.github.priyanshuiron.paisapilot.capture.PreferenceStore
import io.github.priyanshuiron.paisapilot.open.Opening

/** Something to tap in a notification. [label] is in the person's language. */
class Choice(val code: String, val label: String)

/** One question about one entry, or the note that its answer is saved. */
class Question(
    val id: String,
    val title: String,
    val text: String,
    /** What a locked phone shows instead of the two above. */
    val private: String,
    val choices: List<Choice>,
    val actions: List<Choice>,
    /** Replaces what is showing without a sound. */
    val quiet: Boolean,
    /** Goes away by itself. */
    val brief: Boolean,
)

/** What the line above the questions does. */
internal enum class Header { NONE, STAYS, LEAVES }

/** [showing] has, for each entry, whether its notification goes away by itself. */
internal fun headerOver(showing: Map<String, Boolean>, without: Set<String> = emptySet()): Header {
    val left = (showing - without).values
    return if (left.isEmpty()) Header.NONE else if (left.all { it }) Header.LEAVES else Header.STAYS
}

/**
 * The notifications that ask what a payment was for. Android keeps what they show, and the ID of
 * the entry, in memory. Only the switch and a few general words are stored.
 */
class Asking private constructor(private val context: Context) {
    private val store = PreferenceStore(context.getSharedPreferences("ask", Context.MODE_PRIVATE))
    private val manager = context.getSystemService(NotificationManager::class.java)
    private var told = 0

    val on get() = store.read(ON) != null

    val allowed: Boolean
        get() = manager.areNotificationsEnabled() &&
            (Build.VERSION.SDK_INT < 26 ||
                manager.getNotificationChannel(CHANNEL)?.importance != NotificationManager.IMPORTANCE_NONE)

    private val locked get() = context.getSystemService(KeyguardManager::class.java).isDeviceLocked

    private val ours
        get() = manager.activeNotifications.filter { it.id == ONE && it.tag != null }.associate {
            it.tag!! to (Build.VERSION.SDK_INT >= 26 && it.notification.timeoutAfter > 0)
        }

    /** The entries that are being asked about. */
    val showing get() = (ours.keys - gone).toList()

    fun turnOn(words: Map<String, String>) {
        for ((name, text) in words) store.write(name, text)
        store.write(ON, "1")
        if (Build.VERSION.SDK_INT >= 26) {
            // Not a banner, which could cover the app that is showing the payment.
            val channel = NotificationChannel(CHANNEL, word("channel"), NotificationManager.IMPORTANCE_DEFAULT)
            channel.lockscreenVisibility = Notification.VISIBILITY_PRIVATE
            manager.createNotificationChannel(channel)
        }
        // The app may have been stopped before it could.
        tidy()
    }

    /** False if the switch couldn't be cleared. */
    fun forget(): Boolean {
        showing.forEach(::cancel)
        manager.cancel(HEADER)
        waiting(0)
        return store.clearAndCommit()
    }

    fun cancel(id: String) {
        manager.cancel(id, ONE)
        gone += id
        tidy()
    }

    /** Taken away, but Android may take a moment to forget them. */
    private val gone = mutableSetOf<String>()

    private fun tidy() {
        val showing = ours
        gone.retainAll(showing.keys)
        head(headerOver(showing, without = gone))
    }

    private fun post(id: String, builder: Notification.Builder, brief: Boolean = false) {
        manager.notify(id, ONE, builder.setGroup(GROUP).build())
        gone -= id
        head(headerOver(ours + (id to brief), without = gone))
    }

    /**
     * Android puts several questions under one line. Unless we make it, a tap there takes every
     * question away.
     */
    private fun head(header: Header) {
        if (header == Header.NONE) return manager.cancel(HEADER)
        val builder = builder()
            .setContentTitle(word("channel"))
            .setContentIntent(Opening("review").from(context))
            .setGroup(GROUP)
            .setGroupSummary(true)
            .setOnlyAlertOnce(true)
            .setAutoCancel(false)
        if (Build.VERSION.SDK_INT >= 26) {
            builder.setGroupAlertBehavior(Notification.GROUP_ALERT_CHILDREN)
            if (header == Header.LEAVES) builder.setTimeoutAfter(TWO_MINUTES)
        }
        manager.notify(HEADER, builder.build())
    }

    fun show(question: Question) {
        if (!on) return
        val id = question.id
        val builder = builder()
            .setContentTitle(question.title)
            .setContentText(question.text)
            .setContentIntent(Opening("entry", id).from(context))
            .setOnlyAlertOnce(question.quiet)
            .setPublicVersion(builder().setContentTitle(question.private).build())
        if (question.brief && Build.VERSION.SDK_INT >= 26) builder.setTimeoutAfter(TWO_MINUTES)
        if (question.choices.isEmpty()) {
            builder.setStyle(Notification.BigTextStyle().bigText(question.text))
        } else {
            builder.setStyle(Notification.DecoratedCustomViewStyle())
                .setCustomBigContentView(choices(question))
        }
        for (action in question.actions) builder.addAction(action(id, action))
        post(id, builder, question.brief)
    }

    private fun choices(question: Question): RemoteViews {
        val views = RemoteViews(context.packageName, R.layout.ask)
        views.setTextViewText(R.id.ask_title, question.title)
        views.setTextViewText(R.id.ask_text, question.text)
        for ((i, button) in buttons.withIndex()) {
            val choice = question.choices.getOrNull(i)
            views.setViewVisibility(button, if (choice == null) View.INVISIBLE else View.VISIBLE)
            if (choice == null) continue
            views.setTextViewText(button, choice.label)
            views.setOnClickPendingIntent(button, answer(question.id, "choose", choice.code))
        }
        return views
    }

    private fun action(id: String, choice: Choice): Notification.Action {
        val typed = choice.code == "typed"
        val builder = Notification.Action.Builder(
            null as Icon?,
            choice.label,
            answer(id, choice.code, null, changeable = typed),
        )
        if (typed) builder.addRemoteInput(RemoteInput.Builder(TYPED).setLabel(choice.label).build())
        // Putting it off changes nothing. On an unlocked phone this would only close the shade.
        if (Build.VERSION.SDK_INT >= 31 && locked) builder.setAuthenticationRequired(choice.code != LATER)
        return builder.build()
    }

    /** Only [AskReceiver] gets it. Android has to be able to add typed words to it. */
    private fun answer(id: String, code: String, value: String?, changeable: Boolean = false) =
        PendingIntent.getBroadcast(
            context,
            0,
            Intent(context, AskReceiver::class.java)
                .setData(
                    Uri.Builder().scheme("paisapilot").authority(code)
                        .appendPath(id).appendPath(value.orEmpty()).build(),
                )
                .putExtra("id", id)
                .putExtra("code", code)
                .putExtra("value", value),
            PendingIntent.FLAG_UPDATE_CURRENT or when {
                !changeable -> PendingIntent.FLAG_IMMUTABLE
                Build.VERSION.SDK_INT >= 31 -> PendingIntent.FLAG_MUTABLE
                else -> 0
            },
        )

    /** No ledger was open to save the answer in. A tap opens the app, which then saves it. */
    fun unsaved(id: String, code: String, value: String?) {
        if (!on) return cancel(id)
        post(
            id,
            builder()
                .setContentTitle(word("notSaved"))
                .setContentText(value.takeIf { code == "typed" })
                .setContentIntent(Opening("answer", id, code, value).from(context))
                .setOnlyAlertOnce(true)
                .setPublicVersion(builder().setContentTitle(word("private")).build()),
        )
    }

    /**
     * Alerts are waiting for the app, which is closed, so nothing can tell yet what they are.
     * [count] is 0 once it is open or they are gone.
     */
    fun waiting(count: Int) {
        val more = count > told
        told = count
        if (count == 0) return manager.cancel(WAITING)
        if (!on) return
        manager.notify(
            WAITING,
            builder()
                .setContentTitle(word("waiting"))
                .setContentText(word("waitingBody"))
                .setNumber(count)
                .setContentIntent(Opening("review").from(context))
                .setOnlyAlertOnce(!more)
                .setVisibility(Notification.VISIBILITY_PUBLIC)
                .build(),
        )
    }

    private fun word(name: String) = store.read(name).orEmpty()

    @Suppress("DEPRECATION")
    private fun builder(): Notification.Builder =
        (if (Build.VERSION.SDK_INT >= 26) Notification.Builder(context, CHANNEL) else Notification.Builder(context))
            .setSmallIcon(R.drawable.ic_notice)
            .setColor(context.getColor(R.color.teal))
            .setCategory(Notification.CATEGORY_REMINDER)
            .setVisibility(Notification.VISIBILITY_PRIVATE)
            .setAutoCancel(true)

    companion object {
        const val TYPED = "typed"
        const val LATER = "later"
        private const val ON = "on"
        private const val CHANNEL = "ask"
        private const val ONE = 2
        private const val WAITING = 3
        private const val HEADER = 4
        private const val GROUP = "ask"
        private const val TWO_MINUTES = 120_000L
        private val buttons = intArrayOf(
            R.id.ask_1, R.id.ask_2, R.id.ask_3, R.id.ask_4, R.id.ask_5, R.id.ask_6,
        )
        private var shared: Asking? = null

        fun of(context: Context): Asking =
            shared ?: Asking(context.applicationContext).also { shared = it }
    }
}
