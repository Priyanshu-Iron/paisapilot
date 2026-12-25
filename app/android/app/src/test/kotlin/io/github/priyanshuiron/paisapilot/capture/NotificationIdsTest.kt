package io.github.priyanshuiron.paisapilot.capture

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotEquals
import org.junit.Test

class NotificationIdsTest {
    private val store = MapStore()
    private val ids = NotificationIds(store)

    @Test
    fun `an update keeps its ID whenever it is posted`() {
        val filter = SourceFilter(store) { true }
        filter.connected(now = 0)
        filter.choose(PHONEPE, on = true, now = 0)
        val reader = AlertReader(filter, ids)
        val pending = reader.read(FakePosted(postedAtMs = 1_000, body = "₹120 payment is pending."))!!
        val paid = reader.read(FakePosted(postedAtMs = 9_000))!!
        assertEquals(pending.id, paid.id)
        assertNotEquals(paid.id, reader.read(FakePosted(key = "another"))!!.id)
    }

    @Test
    fun `a key used again after its notification was cleared gets a new ID`() {
        val first = ids.idFor("key")
        ids.cleared("key")
        assertNotEquals(first, ids.idFor("key"))
    }

    @Test
    fun `an ID survives a restart while its notification is showing`() {
        val before = ids.idFor("key")
        val restarted = NotificationIds(store)
        restarted.keepOnly(listOf("key", "other"))
        assertEquals(before, restarted.idFor("key"))
    }

    @Test
    fun `an ID is forgotten if its notification was cleared while the app was closed`() {
        val before = ids.idFor("key")
        store.write("paused", "yes")
        val restarted = NotificationIds(store)
        restarted.keepOnly(emptyList())
        assertEquals("other settings stay", setOf("paused"), store.names())
        assertNotEquals(before, restarted.idFor("key"))
    }

    @Test
    fun `neither the ID nor the store gives away the key`() {
        val key = "0|$PHONEPE|1|txn-512345678901|10001"
        val id = ids.idFor(key)
        for (kept in store.values.keys + store.values.values + id) {
            assertFalse(kept.contains("512345678901") || kept.contains(PHONEPE))
        }
    }
}
