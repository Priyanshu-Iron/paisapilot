package io.github.priyanshuiron.paisapilot.open

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

class OpeningTest {
    private fun read(action: String?, vararg extras: Pair<String, String>) =
        openingOf(action, extras.toMap()::get)

    @Test
    fun `reads what a widget or a question asks for`() {
        assertEquals(Opening("add"), read(OPEN_AT, "to" to "add"))
        assertEquals(Opening("entry", "a1"), read(OPEN_AT, "to" to "entry", "id" to "a1"))
        assertEquals(
            Opening("answer", "a1", "choose", "food"),
            read(OPEN_AT, "to" to "answer", "id" to "a1", "code" to "choose", "value" to "food"),
        )
    }

    @Test
    fun `any other way of opening the app, or a made-up place, is ignored`() {
        assertNull(read("android.intent.action.MAIN", "to" to "add"))
        assertNull(read(null))
        assertNull(read(OPEN_AT))
        assertNull(read(OPEN_AT, "to" to "erase"))
        assertNull(read(OPEN_AT, "to" to "entry"))
        assertNull(read(OPEN_AT, "to" to "answer", "id" to "a1"))
        assertNull(read(OPEN_AT, "to" to "entry", "id" to "x".repeat(201)))
    }

    @Test
    fun `what another app put in is never unpacked`() {
        assertNull(openingOf("android.intent.action.SEND") { error("can't be read") })
    }

    @Test
    fun `typed words are cut to a short length`() {
        val long = read(OPEN_AT, "to" to "answer", "id" to "a", "code" to "typed", "value" to "y".repeat(999))
        assertEquals(LONGEST, long!!.value!!.length)
    }
}
