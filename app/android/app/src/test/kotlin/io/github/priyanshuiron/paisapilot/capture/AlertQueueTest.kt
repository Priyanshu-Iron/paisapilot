package io.github.priyanshuiron.paisapilot.capture

import org.junit.Assert.assertEquals
import org.junit.Test

private const val DAY = 86_400_000L

class AlertQueueTest {
    private var time = 0L
    private var allowed = true
    private val store = MapStore()
    private val tasks = mutableListOf<Pair<Long, () -> Unit>>()
    private fun createQueue(limit: Int = 50) = AlertQueue(
        now = { time },
        schedule = { delay, run -> tasks.add(time + delay to run) },
        allowed = { allowed },
        changed = {},
        store = store,
        limit = limit,
    )
    private val queue = createQueue(3)

    private fun advance(ms: Long) {
        time += ms
        for (task in tasks.filter { it.first <= time }) {
            tasks.remove(task)
            task.second()
        }
    }

    /** Stands in for a screen. Replies only when told to. */
    private class Screen : AlertReceiver {
        val seen = mutableListOf<String>()
        val replies = mutableListOf<(Delivery) -> Unit>()

        val tokens = mutableListOf<Long>()
        override fun take(alert: Alert, attempt: Long, done: (Delivery) -> Unit) {
            tokens += attempt
            seen += alert.id
            replies += done
        }
    }

    private fun add(vararg names: String, source: String = PHONEPE) =
        names.forEach { queue.add(Alert(it, source, "Payment", "₹120 paid to TEA STALL.", 1_000)) }

    private fun addAdvert(vararg names: String) = names.forEach {
        queue.add(Alert(it, KOTAK811, "Loan", "Get ₹5,00,000 credited to your account in minutes.", 1_000))
    }

    @Test
    fun `holds alerts until a screen is ready, then sends them one at a time in order`() {
        add("a", "b")
        val screen = Screen()
        queue.connect(screen)
        assertEquals(listOf("a"), screen.seen)
        screen.replies[0](Delivery.SAVED)
        screen.replies[1](Delivery.SAVED)
        add("c")
        assertEquals(listOf("a", "b", "c"), screen.seen)
    }

    @Test
    fun `says how many payments wait, without adverts or updates of the same alert`() {
        add("a", "a")
        assertEquals(1, queue.payments)
        addAdvert("loan")
        assertEquals(1, queue.payments)
        add("b")
        val screen = Screen()
        queue.connect(screen)
        screen.replies[0](Delivery.SAVED)
        advance(DAY)
        assertEquals(0, queue.payments)
    }

    @Test
    fun `keeps only the newest alerts and counts the rest`() {
        add("a", "b", "c", "d", "e")
        assertEquals(2, queue.missed)
        val screen = Screen()
        queue.connect(screen)
        for (i in 0..2) screen.replies[i](Delivery.SAVED)
        assertEquals(listOf("c", "d", "e"), screen.seen)
    }

    @Test
    fun `holds fifty unless told otherwise`() {
        val standard = createQueue()
        repeat(51) { standard.add(Alert("$it", PHONEPE, "", "₹120 paid to TEA STALL.", 1_000)) }
        assertEquals(1, standard.missed)
    }

    @Test
    fun `persistent failure is visible bounded and never blocks good alerts`() {
        add("bad", "good")
        val screen = Screen()
        queue.connect(screen)
        screen.replies[0](Delivery.UNSAVED)
        assertEquals(true, queue.unsaved)
        assertEquals(listOf("bad", "good"), screen.seen)
        screen.replies[1](Delivery.SAVED)
        advance(1000)
        screen.replies[2](Delivery.UNSAVED)
        advance(2000)
        screen.replies[3](Delivery.UNSAVED)
        assertEquals(1, queue.missed)
        assertEquals(false, queue.unsaved)
        assertEquals(true, queue.stalled)
        add("later")
        screen.replies.last()(Delivery.SAVED)
        assertEquals(false, queue.stalled)
        assertEquals(listOf("bad", "good", "bad", "bad", "later"), screen.seen)
    }

    @Test
    fun `repeated ready cannot restart a save and late acknowledgements cannot complete a retry`() {
        val screen = Screen()
        add("a")
        repeat(3) { queue.connect(screen) }
        assertEquals(listOf("a"), screen.seen)
        advance(5000)
        assertEquals(true, queue.unsaved)
        advance(1000)
        assertEquals(listOf("a", "a"), screen.seen)
        screen.replies.first()(Delivery.SAVED)
        assertEquals(false, queue.valid(screen, screen.tokens.first()))
        assertEquals(true, queue.valid(screen, screen.tokens.last()))
        screen.replies.last()(Delivery.SAVED)
        assertEquals(false, queue.unsaved)
    }

    @Test
    fun `erase invalidates outstanding attempts even for the same receiver`() {
        val screen = Screen()
        queue.connect(screen)
        add("old", "queued")
        queue.clear()
        add("new")
        screen.replies.first()(Delivery.UNSAVED)
        assertEquals(false, queue.valid(screen, screen.tokens.first()))
        assertEquals(true, queue.valid(screen, screen.tokens.last()))
        assertEquals(listOf("old", "new"), screen.seen)
    }

    @Test
    fun `live revocation prevents delivery and invalidates the outstanding attempt`() {
        val screen = Screen()
        queue.connect(screen)
        add("a", "b")
        allowed = false
        assertEquals(false, queue.valid(screen, screen.tokens.first()))
        screen.replies.first()(Delivery.SAVED)
        allowed = true
        queue.connect(screen)
        assertEquals(listOf("a"), screen.seen)
    }

    @Test
    fun `idle queue expires and rejected items are never retried`() {
        add("old")
        advance(DAY)
        val screen = Screen()
        queue.connect(screen)
        add("bad", "good")
        screen.replies.first()(Delivery.REJECTED)
        assertEquals(listOf("bad", "good"), screen.seen)
        assertEquals(2, queue.missed)
    }

    @Test
    fun `an alert sent to a screen that closed goes to the next one`() {
        add("a", "b")
        val closed = Screen()
        queue.connect(closed)
        queue.disconnect()
        val open = Screen()
        queue.connect(open)
        closed.replies[0](Delivery.SAVED)
        assertEquals("the late reply is ignored", listOf("a"), open.seen)
        open.replies[0](Delivery.SAVED)
        assertEquals(listOf("a", "b"), open.seen)
    }

    @Test
    fun `a full queue never drops the alert that is being sent`() {
        add("a")
        val screen = Screen()
        queue.connect(screen)
        add("b", "c", "d")
        assertEquals(1, queue.missed)
        for (i in 0..2) screen.replies[i](Delivery.SAVED)
        assertEquals(listOf("a", "c", "d"), screen.seen)
    }

    @Test
    fun `drops waiting alerts from an app that was switched off, or all of them`() {
        add("a")
        add("b", source = PAYTM)
        queue.dropFrom(PHONEPE)
        val screen = Screen()
        queue.connect(screen)
        assertEquals(listOf("b"), screen.seen)
        queue.disconnect()
        queue.clear()
        queue.connect(screen)
        assertEquals(listOf("b"), screen.seen)
    }

    @Test
    fun `an alert that no screen takes in time is lost, and that is remembered`() {
        add("bank debit", source = KOTAK811)
        advance(DAY - 1)
        assertEquals(0, queue.missed)
        advance(1)
        assertEquals(1, queue.missed)
        val screen = Screen()
        queue.connect(screen)
        assertEquals("it is never delivered late", emptyList<String>(), screen.seen)
        assertEquals("the count outlives the process", 1, createQueue().missed)
    }

    @Test
    fun `a payment made hours before the app is opened still arrives, in order`() {
        add("morning", source = KOTAK811)
        advance(9 * 3_600_000L)
        add("evening", source = KOTAK811)
        advance(3 * 3_600_000L)
        val screen = Screen()
        queue.connect(screen)
        screen.replies[0](Delivery.SAVED)
        screen.replies[1](Delivery.SAVED)
        assertEquals(listOf("morning", "evening"), screen.seen)
        assertEquals(0, queue.missed)
    }

    @Test
    fun `alerts that were waiting when Android stopped the app count as missed`() {
        add("a", "b")
        val screen = Screen()
        queue.connect(screen)
        screen.replies[0](Delivery.SAVED)
        assertEquals("only b was still waiting", 1, createQueue().missed)
        screen.replies[1](Delivery.SAVED)
        assertEquals(0, createQueue().missed)
    }

    @Test
    fun `the remembered count is only a number, and erasing forgets it`() {
        add("a", source = KOTAK811)
        assertEquals(listOf("1"), store.values.values.toList())
        queue.clear()
        assertEquals(1, createQueue().missed)
        queue.clear(erase = true)
        assertEquals(0, createQueue().missed)
    }

    @Test
    fun `an alert that isn't a payment is never counted, however it is lost`() {
        addAdvert("expires")
        advance(DAY)
        assertEquals(0, queue.missed)
        addAdvert("a reconnect")
        queue.clear()
        assertEquals(0, queue.missed)
        val screen = Screen()
        addAdvert("rejected", "fails")
        queue.connect(screen)
        screen.replies[0](Delivery.REJECTED)
        screen.replies[1](Delivery.UNSAVED)
        advance(1000)
        screen.replies[2](Delivery.UNSAVED)
        advance(2000)
        screen.replies[3](Delivery.UNSAVED)
        assertEquals(0, queue.missed)
        queue.disconnect()
        addAdvert("the process stops")
        assertEquals(0, createQueue().missed)
    }

    @Test
    fun `an alert that may be a payment is counted, however it is lost`() {
        add("expires")
        advance(DAY)
        assertEquals(1, queue.missed)
        add("a reconnect")
        queue.clear()
        assertEquals(2, queue.missed)
        val screen = Screen()
        add("rejected")
        queue.connect(screen)
        screen.replies[0](Delivery.REJECTED)
        assertEquals(3, queue.missed)
        queue.disconnect()
        add("the process stops")
        assertEquals(4, createQueue().missed)
    }

    @Test
    fun `adverts in a full queue make room for payments`() {
        add("a")
        addAdvert("advert")
        add("b", "c")
        assertEquals(0, queue.missed)
        val screen = Screen()
        queue.connect(screen)
        for (i in 0..2) screen.replies[i](Delivery.SAVED)
        assertEquals(listOf("a", "b", "c"), screen.seen)
        queue.disconnect()
        add("d", "e", "f")
        addAdvert("late advert")
        queue.connect(screen)
        for (i in 3..5) screen.replies[i](Delivery.SAVED)
        assertEquals("a payment is never dropped for one", listOf("d", "e", "f"), screen.seen.drop(3))
        assertEquals(0, queue.missed)
    }

    @Test
    fun `an advert still reaches the screen, because Dart decides what is recorded`() {
        val screen = Screen()
        queue.connect(screen)
        addAdvert("advert")
        assertEquals(listOf("advert"), screen.seen)
    }

    @Test
    fun `an older version's count is kept apart, and can be cleared without hiding a new loss`() {
        // Up to v0.5.0 this counted adverts too, so nobody can tell what is in it.
        store.write("missed", "24")
        val updated = createQueue()
        assertEquals(0, updated.missed)
        assertEquals(24, updated.earlierMissed)
        updated.add(Alert("a", PHONEPE, "", "₹120 paid to TEA STALL.", 1_000))
        val reopened = createQueue()
        assertEquals("the payment that was waiting", 1, reopened.missed)
        assertEquals(24, reopened.earlierMissed)
        reopened.add(Alert("b", PHONEPE, "", "₹120 paid to TEA STALL.", 1_000))
        reopened.forgetMissed()
        assertEquals(0, reopened.missed)
        assertEquals(0, reopened.earlierMissed)
        val again = createQueue()
        assertEquals("b was still waiting when it was cleared", 1, again.missed)
        assertEquals(0, again.earlierMissed)
    }

    @Test
    fun `erasing forgets an older version's count too`() {
        store.write("missed", "24")
        createQueue().clear(erase = true)
        assertEquals(emptyMap<String, String>(), store.values)
    }
}
