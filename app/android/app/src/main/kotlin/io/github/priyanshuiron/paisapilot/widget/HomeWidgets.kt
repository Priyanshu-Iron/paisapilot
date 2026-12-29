package io.github.priyanshuiron.paisapilot.widget

import android.app.AlarmManager
import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.os.Build
import android.os.Bundle
import android.view.View
import android.widget.RemoteViews
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import io.github.priyanshuiron.paisapilot.R
import io.github.priyanshuiron.paisapilot.capture.PreferenceStore
import io.github.priyanshuiron.paisapilot.open.Opening

private const val NEW_DAY = "io.github.priyanshuiron.paisapilot.NEW_DAY"

/** The shortest window Android keeps to without a permission for exact alarms. */
private const val TEN_MINUTES = 600_000L

/** Under this height, in dp, there is only room for the main line. */
private const val ROOMY = 100

/** Draws the widgets from [Lines]. It never opens the ledger. */
class HomeWidgets private constructor(private val context: Context) {
    val lines = Lines(PreferenceStore(context.getSharedPreferences("widgets", Context.MODE_PRIVATE)))
    private val manager: AppWidgetManager = AppWidgetManager.getInstance(context)

    private val placed: Set<String>
        get() = kinds.filterValues { ids(it).isNotEmpty() }.keys

    private fun ids(kind: Class<*>): IntArray = manager.getAppWidgetIds(ComponentName(context, kind))

    fun save(sent: Map<String, Any?>) {
        lines.save(sent, placed)
        drawAll()
    }

    /** One was added or taken away. The ones that are gone need no lines. */
    fun changed() {
        lines.keepOnly(placed)
        WidgetsChannel.live?.placed()
    }

    fun forget(): Boolean {
        val cleared = lines.erase()
        drawAll()
        return cleared
    }

    fun drawAll() = kinds.forEach { (name, kind) -> draw(name, ids(kind)) }

    fun draw(name: String, ids: IntArray) {
        if (ids.isEmpty()) return
        val now = System.currentTimeMillis()
        val today = indianDay(now)
        for (id in ids) {
            val height = manager.getAppWidgetOptions(id)
                .getInt(AppWidgetManager.OPTION_APPWIDGET_MAX_HEIGHT, 0)
            manager.updateAppWidget(id, views(name, today, roomy = height == 0 || height >= ROOMY))
        }
        // The amount for today ends with the day, whether or not anyone opens the app.
        // Without a window, Android could be an hour late.
        context.getSystemService(AlarmManager::class.java).setWindow(
            AlarmManager.RTC,
            nextIndianDay(now) + 1_000,
            TEN_MINUTES,
            PendingIntent.getBroadcast(
                context,
                0,
                Intent(context, TodayWidget::class.java).setAction(NEW_DAY),
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
            ),
        )
    }

    private fun views(name: String, today: String, roomy: Boolean): RemoteViews {
        fun RemoteViews.line(view: Int, part: String, show: Boolean = true, otherwise: String? = null) {
            val text = lines.text(name, part, today) ?: otherwise
            setTextViewText(view, text)
            setViewVisibility(view, if (show && text != null) View.VISIBLE else View.GONE)
        }
        val empty = context.getString(R.string.widget_empty)
        return RemoteViews(context.packageName, layouts.getValue(name)).apply {
            when (name) {
                "today" -> {
                    line(R.id.widget_title, "title", otherwise = context.getString(R.string.widget_today))
                    line(R.id.widget_main, "main", otherwise = "–")
                    line(R.id.widget_detail, "detail", roomy, empty)
                    setOnClickPendingIntent(R.id.widget_root, Opening("today").from(context))
                }
                "savings" -> {
                    val percent = lines.number(name, "percent")
                    line(R.id.widget_title, "title", otherwise = context.getString(R.string.widget_savings))
                    line(R.id.widget_main, "main", otherwise = empty)
                    line(R.id.widget_detail, "detail", roomy)
                    line(R.id.widget_plan, "plan", roomy)
                    setViewVisibility(R.id.widget_progress, if (percent == null) View.GONE else View.VISIBLE)
                    if (percent != null) {
                        setProgressBar(R.id.widget_progress, 100, percent, false)
                        setContentDescription(R.id.widget_progress, "$percent%")
                    }
                    setOnClickPendingIntent(R.id.widget_root, Opening("save").from(context))
                }
                "quick" -> {
                    line(R.id.widget_add, "add", otherwise = context.getString(R.string.widget_add))
                    line(R.id.widget_review, "review", otherwise = empty)
                    val some = (lines.number(name, "count") ?: 0) > 0
                    setInt(
                        R.id.widget_review,
                        "setBackgroundResource",
                        if (some) R.drawable.widget_waiting else R.drawable.widget_plain,
                    )
                    setOnClickPendingIntent(R.id.widget_add, Opening("add").from(context))
                    setOnClickPendingIntent(R.id.widget_review, Opening("review").from(context))
                }
            }
        }
    }

    val canAdd get() = Build.VERSION.SDK_INT >= 26 && manager.isRequestPinAppWidgetSupported

    /** Has the launcher show its own dialog. The person decides there. */
    fun add(name: String): Boolean = Build.VERSION.SDK_INT >= 26 && canAdd &&
        manager.requestPinAppWidget(ComponentName(context, kinds.getValue(name)), null, null)

    companion object {
        private val kinds = mapOf(
            "today" to TodayWidget::class.java,
            "savings" to SavingsWidget::class.java,
            "quick" to QuickAddWidget::class.java,
        )
        private val layouts = mapOf(
            "today" to R.layout.widget_today,
            "savings" to R.layout.widget_savings,
            "quick" to R.layout.widget_quick,
        )
        private var shared: HomeWidgets? = null

        fun of(context: Context): HomeWidgets =
            shared ?: HomeWidgets(context.applicationContext).also { shared = it }
    }
}

abstract class HomeWidget(private val name: String) : AppWidgetProvider() {
    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action == NEW_DAY) HomeWidgets.of(context).drawAll() else super.onReceive(context, intent)
    }

    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) =
        HomeWidgets.of(context).draw(name, ids)

    override fun onAppWidgetOptionsChanged(context: Context, manager: AppWidgetManager, id: Int, options: Bundle) =
        HomeWidgets.of(context).draw(name, intArrayOf(id))

    override fun onEnabled(context: Context) = HomeWidgets.of(context).changed()

    override fun onDisabled(context: Context) = HomeWidgets.of(context).changed()
}

/** What was spent today. */
class TodayWidget : HomeWidget("today")

/** The savings goal, what was put aside this week, and the one-week plan. */
class SavingsWidget : HomeWidget("savings")

/** Opens the form for an expense, and Review. */
class QuickAddWidget : HomeWidget("quick")

/** Takes new lines from the open ledger. `HomeWidgets` in Dart is the other end. */
class WidgetsChannel(context: Context, messenger: BinaryMessenger) {
    private val widgets = HomeWidgets.of(context)
    private val channel = MethodChannel(messenger, "paisapilot/widgets")

    init {
        channel.setMethodCallHandler { call, result ->
            try {
                when (call.method) {
                    "status" -> result.success(
                        mapOf("amounts" to widgets.lines.amounts, "canAdd" to widgets.canAdd),
                    )
                    "setAmounts" -> {
                        widgets.lines.amounts = call.arguments as Boolean
                        widgets.drawAll()
                        result.success(null)
                    }
                    "update" -> {
                        widgets.save(call.arguments<Map<String, Any?>>()!!)
                        result.success(null)
                    }
                    "add" -> result.success(widgets.add(call.arguments as String))
                    else -> result.notImplemented()
                }
            } catch (_: RuntimeException) {
                result.error("widgets_unavailable", null, null)
            }
        }
        live = this
    }

    /** A widget was added, so it needs its first lines. */
    fun placed() = channel.invokeMethod("placed", null)

    fun close() {
        channel.setMethodCallHandler(null)
        if (live === this) live = null
    }

    companion object {
        /** Null while the ledger isn't open. */
        internal var live: WidgetsChannel? = null
    }
}
