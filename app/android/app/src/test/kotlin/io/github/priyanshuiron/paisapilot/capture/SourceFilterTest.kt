package io.github.priyanshuiron.paisapilot.capture

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

const val PHONEPE = "com.phonepe.app"
const val PAYTM = "net.one97.paytm"
const val KOTAK811 = "com.kotak811mobilebankingapp.instantsavingsupiscanandpayrecharge"

class MapStore : Store {
    var writable = true
    override fun clearAndCommit(): Boolean {
        if (writable) values.clear()
        return writable
    }

    val values = mutableMapOf<String, String>()

    override fun read(name: String) = values[name]

    override fun write(name: String, value: String?) {
        if (value == null) values.remove(name) else values[name] = value
    }

    override fun names() = values.keys.toSet()
}

/** A made-up notification that fails the test if its content is read when it shouldn't be. */
class FakePosted(
    override val source: String = PHONEPE,
    override val postedAtMs: Long = 2_000,
    override val key: String = "0|$PHONEPE|1|null|10001",
    private val summary: Boolean = false,
    private val title: String = "Payment",
    private val body: String = "₹120 paid to SRI PRINT POINT.",
    private val expanded: String = "",
    private val mayBeRead: Boolean = true,
) : Posted {
    override val isGroupSummary: Boolean
        get() {
            check(mayBeRead) { "looked inside too early" }
            return summary
        }

    override fun title() = content(title)

    override fun expanded() = content(expanded)

    override fun body() = content(body)

    private fun content(text: String): String {
        check(mayBeRead && !summary) { "text was read" }
        return text
    }
}

class SourceFilterTest {
    private val store = MapStore()
    private var access = true
    private val filter = SourceFilter(store) { access }
    private val reader = AlertReader(filter, NotificationIds(store))

    private fun choosePhonePe() {
        filter.connected(now = 500)
        filter.choose(PHONEPE, on = true, now = 1_000)
    }

    @Test
    fun `reads a chosen app`() {
        choosePhonePe()
        val alert = reader.read(FakePosted())!!
        assertEquals(PHONEPE, alert.source)
        assertEquals("Payment", alert.title)
        assertEquals("₹120 paid to SRI PRINT POINT.", alert.body)
        assertEquals(2_000L, alert.postedAtMs)
    }

    @Test
    fun `nothing is chosen at first`() {
        filter.connected(now = 500)
        assertEquals(emptySet<String>(), filter.chosen)
        assertNull(reader.read(FakePosted(mayBeRead = false)))
    }

    @Test
    fun `unselected app is dropped before its content is read`() {
        choosePhonePe()
        assertNull(reader.read(FakePosted(source = PAYTM, mayBeRead = false)))
        assertNull(reader.read(FakePosted(source = "com.example.chat", mayBeRead = false)))
        filter.choose(PHONEPE, on = false, now = 1_500)
        assertNull(reader.read(FakePosted(mayBeRead = false)))
    }

    @Test
    fun `only the listed payment and bank apps can ever be chosen`() {
        assertEquals(
            setOf(
                "com.phonepe.app",
                "com.google.android.apps.nbu.paisa.user",
                "net.one97.paytm",
                "in.org.npci.upiapp",
                KOTAK811,
                "com.msf.kbank.mobile",
                "com.sbi.lotusintouch",
                "com.hdfcbank.android.now",
                "com.csam.icici.bank.imobile",
                "com.axis.mobile",
            ),
            supportedSources,
        )
        filter.connected(now = 500)
        for (other in listOf("com.android.shell", "com.google.android.apps.messaging",
            "com.google.android.gm", "COM.PHONEPE.APP")) {
            filter.choose(other, on = true, now = 1_000)
            assertNull(reader.read(FakePosted(source = other, mayBeRead = false)))
        }
        assertEquals(emptySet<String>(), filter.chosen)
    }

    @Test
    fun `a bank app is read only after that one app is chosen`() {
        choosePhonePe()
        val debit = FakePosted(
            source = KOTAK811,
            title = "₹73.00 paid to MIRA FERN",
            body = "Amount debited from XX1234. Check out details.",
        )
        assertNull(reader.read(FakePosted(source = KOTAK811, mayBeRead = false)))
        filter.choose(KOTAK811, on = true, now = 1_000)
        val alert = reader.read(debit)!!
        assertEquals(KOTAK811, alert.source)
        assertEquals("₹73.00 paid to MIRA FERN", alert.title)
        assertEquals("Amount debited from XX1234. Check out details.", alert.body)
        assertEquals(setOf(PHONEPE, KOTAK811), filter.chosen)
        assertNull(reader.read(FakePosted(source = "com.sbi.lotusintouch", mayBeRead = false)))
        assertFalse(store.values.values.any { it.contains("MIRA") || it.contains("1234") })
    }

    @Test
    fun `an update that supports more apps turns none of them on`() {
        // What an earlier version left behind.
        store.write("since:$PHONEPE", "1000")
        val updated = SourceFilter(store) { true }
        updated.connected(now = 1_500)
        assertEquals(setOf(PHONEPE), updated.chosen)
        val fresh = AlertReader(updated, NotificationIds(store))
        assertNull(fresh.read(FakePosted(source = KOTAK811, mayBeRead = false)))
        assertEquals(PHONEPE, fresh.read(FakePosted())!!.source)
    }

    @Test
    fun `paused drops everything before its content is read`() {
        choosePhonePe()
        filter.setPaused(true, now = 1_500)
        assertTrue(filter.paused)
        assertNull(reader.read(FakePosted(mayBeRead = false)))
    }

    @Test
    fun `an alert from before the pause ended is never read`() {
        choosePhonePe()
        filter.setPaused(true, now = 1_500)
        filter.setPaused(false, now = 3_000)
        assertFalse(filter.paused)
        assertNull(reader.read(FakePosted(postedAtMs = 2_000, mayBeRead = false)))
        assertEquals(3_000L, reader.read(FakePosted(postedAtMs = 3_000))!!.postedAtMs)
    }

    @Test
    fun `an alert from before the app was chosen is never read`() {
        choosePhonePe()
        assertNull(reader.read(FakePosted(postedAtMs = 999, mayBeRead = false)))
        filter.choose(PHONEPE, on = true, now = 5_000)
        assertEquals("choosing it again changes nothing", 2_000L, reader.read(FakePosted())!!.postedAtMs)
    }

    @Test
    fun `an alert from before access was given is never read`() {
        filter.choose(PHONEPE, on = true, now = 1_000)
        filter.connected(now = 2_500)
        assertNull(reader.read(FakePosted(postedAtMs = 2_000, mayBeRead = false)))
        assertEquals(2_600L, reader.read(FakePosted(postedAtMs = 2_600))!!.postedAtMs)
    }

    @Test
    fun `process death and unobserved revoke and regrant never expose gap content`() {
        choosePhonePe()
        store.write("had_access", "yes")
        val restarted = SourceFilter(store) { true }
        val fresh = AlertReader(restarted, NotificationIds(store))
        assertNull(fresh.read(FakePosted(mayBeRead = false)))
        restarted.connected(now = 9_000)
        assertNull(fresh.read(FakePosted(mayBeRead = false)))
        assertNull(fresh.read(FakePosted(postedAtMs = 9_000, mayBeRead = false)))
        assertEquals(9_001L, fresh.read(FakePosted(postedAtMs = 9_001))!!.postedAtMs)
    }

    @Test
    fun `loss of live access closes session before a disconnect arrives`() {
        choosePhonePe()
        access = false
        assertNull(reader.read(FakePosted(mayBeRead = false)))
        access = true
        assertNull(reader.read(FakePosted(mayBeRead = false)))
        filter.connected(3_000)
        assertNull(reader.read(FakePosted(mayBeRead = false)))
    }

    @Test
    fun `failed erase disables reads and a successful retry forgets every preference`() {
        choosePhonePe()
        reader.read(FakePosted())
        store.writable = false
        assertFalse(filter.forget())
        assertNull(reader.read(FakePosted(mayBeRead = false)))
        store.writable = true
        assertTrue(filter.forget())
        assertTrue(store.names().isEmpty())
        assertNull(reader.read(FakePosted(mayBeRead = false)))
    }

    @Test
    fun `both representations are checked and identical or unrelated text is discarded`() {
        choosePhonePe()
        assertNull(reader.read(FakePosted(expanded = "verification code 123456")))
        assertNull(reader.read(FakePosted(body = "message")))
        assertNull(reader.read(FakePosted(expanded = "x".repeat(601))))
        val alert = reader.read(FakePosted(body = "Failed", expanded = "₹20 paid"))!!
        assertEquals("Failed", alert.body)
        assertEquals("₹20 paid", alert.expanded)
        assertEquals("", reader.read(FakePosted(body = "₹20", expanded = "₹20"))!!.expanded)
    }

    @Test
    fun `same slot retains distinct opposite posts and expanded line boundaries`() {
        choosePhonePe()
        val incoming = "You received ₹73 from Mira Fern. UTR: 720000000001"
        val outgoing = "You sent ₹73 back to Mira Fern. UPI Ref No. 720000000002"
        val pair = "$incoming\n$outgoing"
        val first = reader.read(FakePosted(body = incoming))!!
        val next = reader.read(FakePosted(body = outgoing, expanded = pair))!!
        assertEquals(first.id, next.id)
        assertEquals(outgoing, next.body)
        assertEquals(pair, next.expanded)
        assertNull(reader.read(FakePosted(summary = true, expanded = pair)))
        assertNull(reader.read(FakePosted(title = "OTP", expanded = pair)))
        assertFalse(store.values.values.any { it.contains("Mira") || it.contains("720000") })
    }

    @Test
    fun `group summary is dropped before its text is read`() {
        choosePhonePe()
        assertNull(reader.read(FakePosted(summary = true)))
    }

    @Test
    fun `one-time passwords and empty alerts are dropped`() {
        choosePhonePe()
        assertNull(reader.read(FakePosted(body = "482913 is your OTP to pay ₹120.")))
        assertNull(reader.read(FakePosted(title = "One-time password", body = "482913 for ₹120")))
        assertNull(reader.read(FakePosted(body = "₹120 के लिए ओटीपी 482913")))
        assertNull(reader.read(FakePosted(title = "", body = " ")))
        assertEquals("none of them got an ID", 0, store.names().count { it.startsWith("id:") })
    }

    @Test
    fun `an alert can not be printed by accident`() {
        choosePhonePe()
        assertFalse(reader.read(FakePosted()).toString().contains("PRINT"))
    }
}
