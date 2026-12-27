package io.github.priyanshuiron.paisapilot.share

import java.io.File
import org.junit.Assert.assertArrayEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertThrows
import org.junit.Test

/** Gradle runs this in `app/android/app`. The files are made up, and another program locked them. */
class UnlockTest {
    private fun fixture(name: String) = File("../../test/fixtures/$name").readBytes()
    private val locked = fixture("statement_locked.xlsx")

    @Test
    fun `the right password gives back the whole file`() {
        assertArrayEquals(fixture("statement.xlsx"), unlockExcel(locked, "FERN0112"))
    }

    @Test
    fun `a wrong password gives nothing`() {
        for (wrong in listOf("", "fern0112", "FERN0112 ")) assertNull(wrong, unlockExcel(locked, wrong))
    }

    @Test
    fun `a file that isn't locked this way is refused, and never hangs`() {
        val signs = locked.copyOf(8)
        for (bad in listOf(
            byteArrayOf(),
            signs,
            signs + ByteArray(600),
            signs + ByteArray(4096) { 1 },
            locked.copyOf(2048),
            fixture("statement.xlsx"),
        )) assertThrows(CannotUnlock::class.java) { unlockExcel(bad, "FERN0112") }
    }

    @Test
    fun `a damaged file never gives back a wrong one without saying so`() {
        // Every sector in turn, because each holds something else.
        for (at in 0 until locked.size step 512) {
            val damaged = locked.copyOf()
            for (i in at until minOf(at + 512, damaged.size)) damaged[i] = -2
            try {
                unlockExcel(damaged, "FERN0112")
            } catch (_: CannotUnlock) {
                // Nothing else may be thrown.
            }
        }
    }
}
