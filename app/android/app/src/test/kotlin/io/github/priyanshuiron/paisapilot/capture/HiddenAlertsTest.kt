package io.github.priyanshuiron.paisapilot.capture

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

private const val HIDDEN = "Sensitive notification content hidden"
private const val PAID = "Rs 640.00 debited from A/c XX1234 to MIRA ENTERPRISES."

/** Android 15 can hide an alert's text for a moment, until it knows there is no one-time code in it. */
class HiddenAlertsTest {
    private class Shown(override val key: String, private val text: String) : Posted {
        override val source = KOTAK811
        override val postedAtMs = 1_000L
        override val isGroupSummary = false
        override fun title() = "Kotak811"
        override fun body() = text
    }

    private val store = MapStore()
    private val tasks = mutableListOf<() -> Unit>()
    private val read = mutableListOf<String>()
    private var placeholder: String? = HIDDEN
    private var changes = 0
    private fun create() = HiddenAlerts(
        store = store,
        placeholder = placeholder,
        schedule = { _, run -> tasks += run },
        read = { read += it.body() },
        changed = { changes++ },
    )
    private val hidden by lazy(::create)

    private fun next() = tasks.removeAt(0)()

    @Test
    fun `an alert whose text can be read is left alone`() {
        assertFalse(hidden.offer(Shown("a", PAID)) { error("not needed") })
        placeholder = null
        assertFalse(create().offer(Shown("a", HIDDEN)) { error("an older Android") })
        assertTrue(tasks.isEmpty())
    }

    @Test
    fun `reads it once Android shows it, and counts nothing`() {
        var text = HIDDEN
        assertTrue(hidden.offer(Shown("a", HIDDEN)) { Shown("a", text) })
        next()
        assertTrue(read.isEmpty())
        text = PAID
        next()
        assertEquals(listOf(PAID), read)
        assertTrue(tasks.isEmpty())
        assertEquals(0, hidden.count)
    }

    @Test
    fun `counts it if Android goes on hiding it, or it was cleared first`() {
        hidden.offer(Shown("a", HIDDEN)) { Shown("a", HIDDEN) }
        while (tasks.isNotEmpty()) next()
        assertEquals(1, hidden.count)
        hidden.offer(Shown("b", HIDDEN)) { null }
        next()
        assertEquals(2, hidden.count)
        assertTrue(tasks.isEmpty())
        assertTrue(read.isEmpty())
        assertEquals(2, changes)
        // The number outlives the app.
        assertEquals(2, create().count)
        hidden.forgetCount()
        assertEquals(0, hidden.count)
        assertNull(store.read("hidden"))
    }

    @Test
    fun `an update of the same alert isn't waited for twice`() {
        hidden.offer(Shown("a", HIDDEN)) { Shown("a", HIDDEN) }
        assertTrue(hidden.offer(Shown("a", HIDDEN)) { Shown("a", HIDDEN) })
        while (tasks.isNotEmpty()) next()
        assertEquals(1, hidden.count)
    }

    @Test
    fun `nothing is read after a pause or lost access, and what was waiting is counted`() {
        hidden.offer(Shown("a", HIDDEN)) { Shown("a", PAID) }
        hidden.stop()
        assertEquals(1, hidden.count)
        while (tasks.isNotEmpty()) next()
        assertTrue(read.isEmpty())
        assertEquals(1, hidden.count)
    }

    @Test
    fun `turning one app off leaves the alerts of the others`() {
        hidden.offer(Shown("a", HIDDEN)) { Shown("a", PAID) }
        hidden.stop(source = "another.app")
        while (tasks.isNotEmpty()) next()
        assertEquals(listOf(PAID), read)
        hidden.offer(Shown("b", HIDDEN)) { Shown("b", PAID) }
        hidden.stop(source = KOTAK811)
        while (tasks.isNotEmpty()) next()
        assertEquals(1, read.size)
        // The person turned it off, so this is no loss.
        assertEquals(0, hidden.count)
    }

    @Test
    fun `nothing is read or counted after erasing`() {
        hidden.offer(Shown("a", HIDDEN)) { Shown("a", PAID) }
        hidden.forget()
        while (tasks.isNotEmpty()) next()
        assertTrue(read.isEmpty())
        assertEquals(0, hidden.count)
    }
}
