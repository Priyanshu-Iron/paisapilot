package io.github.priyanshuiron.paisapilot.widget

import io.github.priyanshuiron.paisapilot.capture.Store
import java.io.File
import java.time.Instant
import javax.xml.parsers.DocumentBuilderFactory
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test
import org.w3c.dom.Element

class LinesTest {
    private class Memory : Store {
        val all = mutableMapOf<String, String>()
        override fun read(name: String) = all[name]
        override fun write(name: String, value: String?) {
            if (value == null) all.remove(name) else all[name] = value
        }
        override fun clearAndCommit() = true.also { all.clear() }
        override fun names() = all.keys.toSet()
    }

    private val store = Memory()
    private val lines = Lines(store)
    private val sent = mapOf(
        "today" to mapOf(
            "title" to "Today",
            "main" to mapOf("text" to "₹412", "until" to "2026-12-30", "then" to "₹0"),
        ),
        "savings" to mapOf("percent" to 35, "main" to mapOf("text" to "35%")),
        "quick" to mapOf("add" to "Add expense", "count" to 2),
    )

    @Test
    fun `a new day starts from nothing without opening the app`() {
        lines.save(sent, setOf("today"))
        assertEquals("₹412", lines.text("today", "main", "2026-12-29"))
        assertEquals("₹0", lines.text("today", "main", "2026-12-30"))
        assertEquals("₹0", lines.text("today", "main", "2027-01-02"))
        assertEquals("Today", lines.text("today", "title", "2027-01-02"))
    }

    @Test
    fun `keeps lines only for widgets that are on the home screen`() {
        lines.save(sent, setOf("savings"))
        assertNull(lines.text("today", "main", "2026-12-29"))
        assertEquals(35, lines.number("savings", "percent"))
        assertFalse("₹" in store.all.values.joinToString())
        lines.save(sent, emptySet())
        assertTrue(store.all.isEmpty())
    }

    @Test
    fun `taking one widget away drops its lines and leaves the others`() {
        lines.amounts = true
        lines.save(sent, setOf("today", "quick"))
        lines.keepOnly(setOf("quick"))
        assertNull(lines.text("today", "main", "2026-12-29"))
        assertEquals(2, lines.number("quick", "count"))
        assertTrue(lines.amounts)
    }

    @Test
    fun `a line that is gone doesn't stay behind`() {
        lines.save(sent, setOf("today", "savings"))
        lines.save(mapOf("savings" to mapOf("main" to mapOf("text" to "Set a goal"))), setOf("today", "savings"))
        assertNull(lines.number("savings", "percent"))
        assertNull(lines.text("today", "main", "2026-12-29"))
    }

    @Test
    fun `turning amounts off drops what was stored, and keeps the choice apart from the lines`() {
        lines.amounts = true
        lines.save(sent, setOf("today"))
        assertTrue(lines.amounts)
        lines.amounts = false
        assertTrue(store.all.isEmpty())
    }

    @Test
    fun `a day is a day in India, whatever the phone is set to`() {
        val late = Instant.parse("2026-12-29T18:29:59Z").toEpochMilli()
        assertEquals("2026-12-29", indianDay(late))
        assertEquals("2026-12-30", indianDay(late + 1000))
        assertEquals(late + 1000, nextIndianDay(late))
        assertEquals(late + 1000 + 86_400_000, nextIndianDay(late + 1000))
    }

    @Test
    fun `other apps can't reach the widgets or the answers`() {
        val found = DocumentBuilderFactory.newInstance().newDocumentBuilder()
            .parse(File("src/main/AndroidManifest.xml")).getElementsByTagName("receiver")
        val receivers = (0 until found.length).map { found.item(it) as Element }
        assertEquals(
            setOf(".ask.AskReceiver", ".widget.TodayWidget", ".widget.SavingsWidget", ".widget.QuickAddWidget"),
            receivers.map { it.getAttribute("android:name") }.toSet(),
        )
        assertTrue(receivers.all { it.getAttribute("android:exported") == "false" })
    }
}
