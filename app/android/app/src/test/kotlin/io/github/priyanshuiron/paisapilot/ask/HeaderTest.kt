package io.github.priyanshuiron.paisapilot.ask

import org.junit.Assert.assertEquals
import org.junit.Test

/** The line above several questions, which Android would otherwise make up and clear them all with. */
class HeaderTest {
    private val showing = mapOf("a" to false, "b" to true)

    @Test
    fun `stays as long as a question is waiting`() {
        assertEquals(Header.STAYS, headerOver(showing))
        assertEquals(Header.STAYS, headerOver(showing, without = setOf("b")))
    }

    @Test
    fun `leaves by itself once only saved answers are left, as those do`() {
        assertEquals(Header.LEAVES, headerOver(showing, without = setOf("a")))
    }

    @Test
    fun `is gone with the last one`() {
        assertEquals(Header.NONE, headerOver(emptyMap()))
        assertEquals(Header.NONE, headerOver(mapOf("a" to false), without = setOf("a")))
    }

    @Test
    fun `is gone when several are answered at once`() {
        assertEquals(Header.NONE, headerOver(showing, without = setOf("a", "b")))
    }
}
