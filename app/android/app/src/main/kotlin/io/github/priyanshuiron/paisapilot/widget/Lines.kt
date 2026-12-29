package io.github.priyanshuiron.paisapilot.widget

import io.github.priyanshuiron.paisapilot.capture.Store
import java.time.Instant
import java.time.LocalDate
import java.time.ZoneOffset

private val india = ZoneOffset.ofHoursMinutes(5, 30)

private fun day(ms: Long): LocalDate = Instant.ofEpochMilli(ms).atOffset(india).toLocalDate()

internal fun indianDay(ms: Long): String = day(ms).toString()

internal fun nextIndianDay(ms: Long): Long =
    day(ms).plusDays(1).atStartOfDay().toInstant(india).toEpochMilli()

/**
 * The finished lines that widgets show. They lie outside the encrypted ledger, so there are only
 * lines for widgets that exist, and no amounts unless [amounts] is on. Dart never sends a name, a
 * shop or an ID.
 */
class Lines(private val store: Store) {
    /** The person's choice to show amounts. Turning it off drops what was stored with them. */
    var amounts: Boolean
        get() = store.read(AMOUNTS) != null
        set(on) {
            clear()
            store.write(AMOUNTS, if (on) "1" else null)
        }

    /** Replaces everything with what [sent] has for the widgets in [placed]. */
    fun save(sent: Map<String, Any?>, placed: Set<String>) {
        clear()
        for ((widget, parts) in sent) {
            if (widget in placed) (parts as Map<*, *>).forEach { (part, value) -> put("$widget.$part", value) }
        }
    }

    private fun put(name: String, value: Any?) {
        when (value) {
            null -> Unit
            is Map<*, *> -> value.forEach { (part, inner) -> put("$name.$part", inner) }
            else -> store.write(name, value.toString())
        }
    }

    fun clear() = store.names().filter { it != AMOUNTS }.forEach { store.write(it, null) }

    /** Drops the lines of every widget that isn't in [placed]. */
    fun keepOnly(placed: Set<String>) = store.names()
        .filter { it != AMOUNTS && it.substringBefore('.') !in placed }
        .forEach { store.write(it, null) }

    /** False if it couldn't be cleared. */
    fun erase(): Boolean = store.clearAndCommit()

    /** What a line says on [today]. Null if there is no such line. */
    fun text(widget: String, part: String, today: String): String? {
        val name = "$widget.$part"
        store.read(name)?.let { return it }
        val until = store.read("$name.until")
        return store.read(if (until != null && today >= until) "$name.then" else "$name.text")
    }

    fun number(widget: String, part: String): Int? = store.read("$widget.$part")?.toIntOrNull()

    private companion object {
        const val AMOUNTS = "amounts"
    }
}
