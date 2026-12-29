package io.github.priyanshuiron.paisapilot.share

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

class InboxTest {
    private val inbox = Inbox()
    private val item = SharedItem("content", "x", { FileDetails(null, null) }, { null })

    @Test
    fun `hands each thing over once`() {
        inbox.put("Rs 80 debited")
        inbox.put(listOf(item))
        inbox.put(listOf(item))
        assertEquals("Rs 80 debited", inbox.takeMessage())
        assertNull(inbox.takeMessage())
        assertEquals(2, inbox.takeFiles().size)
        assertEquals(0, inbox.takeFiles().size)
    }

    @Test
    fun `keeps nothing once it is cleared`() {
        inbox.put("Rs 80 debited")
        inbox.put(listOf(item))
        inbox.clear()
        assertNull(inbox.takeMessage())
        assertEquals(0, inbox.takeFiles().size)
    }

    @Test
    fun `holds only the newest message that nobody has asked for`() {
        inbox.put("one")
        inbox.put("two")
        assertEquals("two", inbox.takeMessage())
        assertNull(inbox.takeMessage())
    }
}
