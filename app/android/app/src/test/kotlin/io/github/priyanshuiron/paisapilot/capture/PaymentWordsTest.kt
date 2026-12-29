package io.github.priyanshuiron.paisapilot.capture

import java.io.File
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test

/** Gradle runs this in `app/android/app`. */
class PaymentWordsTest {
    @Test
    fun `agrees with Dart about which lost alerts could be payments`() {
        val rows = File("../../../shared/golden/alert_kinds.tsv").readLines()
            .filter { !it.startsWith("#") }
            .map { it.split("\t") }
        assertTrue(rows.size > 30)
        for ((kind, text) in rows) {
            assertEquals(text, kind, if (mayBePayment(text)) "payment" else "other")
        }
    }
}
