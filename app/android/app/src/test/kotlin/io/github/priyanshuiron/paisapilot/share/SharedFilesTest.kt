package io.github.priyanshuiron.paisapilot.share

import java.io.ByteArrayInputStream
import java.io.IOException
import java.io.InputStream
import org.junit.Assert.assertArrayEquals
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

private const val OWN = "io.github.priyanshuiron.paisapilot"

class SharedFilesTest {
    private fun item(
        scheme: String? = "content",
        authority: String? = "media",
        open: () -> InputStream? = { ByteArrayInputStream(byteArrayOf(1, 2, 3)) },
    ) = SharedItem(scheme, authority, { FileDetails("Screenshot_20261225-201500.png", 5L) }, open)

    @Test
    fun `takes images and PDFs that were shared, and nothing else`() {
        assertTrue(isShare("android.intent.action.SEND", "image/png"))
        assertTrue(isShare("android.intent.action.SEND_MULTIPLE", "image/*"))
        assertTrue(isShare("android.intent.action.SEND", "application/pdf"))
        for ((action, type) in listOf(
            "android.intent.action.SEND" to "text/plain",
            "android.intent.action.SEND" to null,
            "android.intent.action.VIEW" to "image/png",
            "android.intent.action.MAIN" to null,
            null to "image/png",
        )) assertTrue("$action $type", !isShare(action, type))
    }

    @Test
    fun `takes the statements that banks export as CSV and Excel`() {
        for (type in TABLE_TYPES) {
            assertTrue(type, isShare("android.intent.action.SEND", type))
            assertTrue(type, isShare("android.intent.action.SEND_MULTIPLE", type))
        }
        assertTrue("text/csv" in TABLE_TYPES)
        assertTrue("application/vnd.openxmlformats-officedocument.spreadsheetml.sheet" in TABLE_TYPES)
    }

    @Test
    fun `the file list offers PDFs, statements and files Android can't name`() {
        assertEquals(
            listOf("application/pdf") + TABLE_TYPES + listOf("text/plain", "application/octet-stream"),
            CHOOSABLE_TYPES.toList(),
        )
    }

    @Test
    fun `passes on the bytes, the name and the date`() {
        val row = readShared(listOf(item()), OWN).single()
        assertArrayEquals(byteArrayOf(1, 2, 3), row["bytes"] as ByteArray)
        assertEquals("Screenshot_20261225-201500.png", row["name"])
        assertEquals(5L, row["modified"])
    }

    @Test
    fun `another app can't make this one read its own files`() {
        for (bad in listOf(
            item(scheme = "file", authority = null),
            item(scheme = null, authority = null),
            item(authority = "$OWN.flutter.image_provider"),
            item(authority = "10@$OWN.files"),
            item(authority = OWN),
        )) assertNull(readShared(listOf(bad), OWN).single()["bytes"])
    }

    @Test
    fun `a file that is too big or can't be opened comes back without bytes`() {
        val most = ByteArray(MAX_FILE_BYTES)
        assertEquals(
            MAX_FILE_BYTES,
            (readShared(listOf(item { ByteArrayInputStream(most) }), OWN).single()["bytes"] as ByteArray).size,
        )
        val big = readShared(listOf(item { ByteArrayInputStream(ByteArray(MAX_FILE_BYTES + 1)) }), OWN).single()
        assertNull(big["bytes"])
        assertEquals(true, big["tooBig"])
        assertNull(readShared(listOf(item { null }), OWN).single()["bytes"])
        assertNull(readShared(listOf(item { throw IOException("private name") }), OWN).single()["bytes"])
        assertNull(readShared(listOf(item { throw SecurityException("private name") }), OWN).single()["bytes"])
    }

    @Test
    fun `reads at most ten and says how many there were`() {
        var opened = 0
        val rows = readShared(List(12) { item { opened++; ByteArrayInputStream(byteArrayOf(1)) } }, OWN)
        assertEquals(12, rows.size)
        assertEquals(10, opened)
        assertEquals(10, rows.count { it["bytes"] != null })
    }

    @Test
    fun `finds the date under any of the names Android uses`() {
        assertEquals(1_766_700_000_000L, dateIn(mapOf("datetaken" to 1_766_700_000_000L, "date_modified" to 5L)))
        assertEquals(1_766_700_000_000L, dateIn(mapOf("last_modified" to 1_766_700_000_000L)))
        assertEquals(1_766_700_000_000L, dateIn(mapOf("datetaken" to 0L, "date_modified" to 1_766_700_000L)))
        assertNull(dateIn(emptyMap()))
        assertNull(dateIn(mapOf("last_modified" to 0L)))
    }

    @Test
    fun `takes the words of one shared message, and only so many`() {
        val send = "android.intent.action.SEND"
        assertEquals("Rs 80 debited", messageIn(send, "text/plain") { "Rs 80 debited" })
        assertEquals(MAX_MESSAGE, messageIn(send, "text/plain") { "x".repeat(100_000) }!!.length)
        assertEquals("nothing to read is said, not ignored", "", messageIn(send, "text/plain") { null })
        assertEquals("", messageIn(send, "text/plain") { throw ClassCastException("not text") })
        for ((action, type) in listOf(
            "android.intent.action.SEND_MULTIPLE" to "text/plain",
            "android.intent.action.MAIN" to null,
            "android.intent.action.VIEW" to "text/plain",
            send to "text/csv",
            send to "text/html",
            send to null,
        )) assertNull("$action $type", messageIn(action, type) { error("read") })
    }
}
