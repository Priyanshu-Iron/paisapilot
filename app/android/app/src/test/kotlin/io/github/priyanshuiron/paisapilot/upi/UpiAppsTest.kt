package io.github.priyanshuiron.paisapilot.upi

import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import io.github.priyanshuiron.paisapilot.capture.AlertReader
import io.github.priyanshuiron.paisapilot.capture.FakePosted
import io.github.priyanshuiron.paisapilot.capture.MapStore
import io.github.priyanshuiron.paisapilot.capture.NotificationIds
import io.github.priyanshuiron.paisapilot.capture.PHONEPE
import io.github.priyanshuiron.paisapilot.capture.SourceFilter
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

/** Made up, so that no test depends on a real bank's package name. */
private const val BANK = "com.example.kotak"
private const val OTHER_BANK = "com.example.hdfc"

private fun handler(
    packageName: String,
    label: String? = "App",
    enabled: Boolean = true,
    installed: Boolean = true,
    exported: Boolean = true,
) = UpiHandler(packageName, enabled, installed, exported) { label }

/** Remembers the one reply a channel call gets. */
private class Reply : MethodChannel.Result {
    val replies = mutableListOf<Any?>()

    override fun success(result: Any?) {
        replies.add(result)
    }

    override fun error(errorCode: String, errorMessage: String?, errorDetails: Any?) {
        replies.add(listOf("error", errorCode, errorMessage, errorDetails))
    }

    override fun notImplemented() {
        replies.add("not implemented")
    }
}

class UpiAppsTest {
    private fun packages(vararg handlers: UpiHandler) =
        upiApps(handlers.toList()).map { it["package"] }

    private fun ask(method: String, handlers: () -> List<UpiHandler>): Any? {
        val reply = Reply()
        answer(MethodCall(method, null), reply, handlers)
        return reply.replies.single()
    }

    @Test
    fun `lists payment and bank apps alike with their names`() {
        assertEquals(
            listOf(
                mapOf("package" to PHONEPE, "label" to "PhonePe"),
                mapOf("package" to BANK, "label" to "Kotak Bank"),
            ),
            upiApps(listOf(handler(PHONEPE, "PhonePe"), handler(BANK, "Kotak Bank"))),
        )
    }

    @Test
    fun `an app with several handlers is listed once in Android's order`() {
        assertEquals(
            listOf(BANK, PHONEPE),
            packages(handler(BANK), handler(PHONEPE), handler(BANK), handler(PHONEPE)),
        )
    }

    @Test
    fun `leaves out handlers that are disabled, not installed or private`() {
        assertEquals(
            listOf(PHONEPE),
            packages(
                handler("com.example.disabled", enabled = false),
                handler("com.example.removed", installed = false),
                handler("com.example.private", exported = false),
                handler(PHONEPE),
            ),
        )
    }

    @Test
    fun `a private handler does not hide a public one in the same app`() {
        assertEquals(listOf(BANK), packages(handler(BANK, exported = false), handler(BANK)))
    }

    @Test
    fun `a name that is missing or can't be read doesn't lose the app`() {
        val broken = UpiHandler(BANK, enabled = true, installed = true, exported = true) {
            throw IllegalStateException("resources are gone")
        }
        assertEquals(
            listOf(
                mapOf("package" to BANK, "label" to null),
                mapOf("package" to OTHER_BANK, "label" to null),
            ),
            upiApps(listOf(broken, handler(OTHER_BANK, label = null))),
        )
    }

    @Test
    fun `a very long name is cut before it leaves Kotlin`() {
        val label = upiApps(listOf(handler(BANK, "x".repeat(100_000)))).single()["label"]
        assertEquals(100, label!!.length)
    }

    @Test
    fun `a name is read once per app and never for one that is left out`() {
        var reads = 0
        fun counted(name: String, exported: Boolean) =
            UpiHandler(name, enabled = true, installed = true, exported = exported) {
                reads++
                "App"
            }
        upiApps(listOf(counted(BANK, true), counted(BANK, true), counted(OTHER_BANK, false)))
        assertEquals(1, reads)
    }

    @Test
    fun `finding none is an empty list and failing to look is an error`() {
        assertEquals(emptyList<Any>(), ask("installed") { emptyList() })
        assertEquals(
            "the message could name an app, so it is dropped",
            listOf("error", "discovery_unavailable", null, null),
            ask("installed") { throw SecurityException("com.example.kotak") },
        )
    }

    @Test
    fun `anything but listing is refused without asking Android`() {
        for (method in listOf("open", "pay", "launch", "")) {
            assertEquals("not implemented", ask(method) { error("looked") })
        }
    }

    @Test
    fun `finding a bank app never makes its notifications readable`() {
        assertEquals(listOf(BANK), packages(handler(BANK)))
        val store = MapStore()
        val filter = SourceFilter(store) { true }
        filter.connected(now = 500)
        filter.choose(BANK, on = true, now = 1_000)
        assertEquals(emptySet<String>(), filter.chosen)
        val reader = AlertReader(filter, NotificationIds(store))
        assertNull(reader.read(FakePosted(source = BANK, mayBeRead = false)))
    }

    @Test
    fun `a chosen source survives an update and can be removed after its app is gone`() {
        val store = MapStore()
        SourceFilter(store) { true }.choose(PHONEPE, on = true, now = 1_000)
        val updated = SourceFilter(store) { true }
        assertEquals(emptyList<Any?>(), packages())
        assertEquals("discovery never changes the choice", setOf(PHONEPE), updated.chosen)
        updated.choose(PHONEPE, on = false, now = 2_000)
        assertEquals(emptySet<String>(), updated.chosen)
    }
}
