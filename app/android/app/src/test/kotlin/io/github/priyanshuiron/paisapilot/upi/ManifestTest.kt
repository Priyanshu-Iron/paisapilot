package io.github.priyanshuiron.paisapilot.upi

import io.github.priyanshuiron.paisapilot.capture.supportedSources
import io.github.priyanshuiron.paisapilot.share.TABLE_TYPES
import java.io.File
import javax.xml.parsers.DocumentBuilderFactory
import org.junit.Assert.assertEquals
import org.junit.Test
import org.w3c.dom.Element

/** Keeps what the app can see on a phone as narrow as it says. Gradle runs this in `app/android/app`. */
class ManifestTest {
    private fun read(sourceSet: String): Element = DocumentBuilderFactory.newInstance()
        .newDocumentBuilder().parse(File("src/$sourceSet/AndroidManifest.xml")).documentElement

    private val manifest = read("main")

    private fun Element.all(name: String): List<Element> {
        val found = getElementsByTagName(name)
        return (0 until found.length).map { found.item(it) as Element }
    }

    private fun Element.attributes(): Map<String, String> =
        (0 until attributes.length).associate {
            attributes.item(it).nodeName to attributes.item(it).nodeValue
        }

    private val queries = manifest.all("queries").single()

    @Test
    fun `a release without Sarvam asks for no permissions, not even internet`() {
        assertEquals(
            emptyList<String>(),
            manifest.all("uses-permission").map { it.getAttribute("android:name") },
        )
    }

    /** Otherwise Flutter opens the address of a tap on a widget as a second home page of its own. */
    @Test
    fun `only the app itself decides where a tap leads`() {
        val main = manifest.all("activity").single { it.getAttribute("android:name") == ".MainActivity" }
        assertEquals(
            listOf("false"),
            main.all("meta-data")
                .filter { it.getAttribute("android:name") == "flutter_deeplinking_enabled" }
                .map { it.getAttribute("android:value") },
        )
    }

    private val forRecaps = listOf(
        "android.permission.RECORD_AUDIO",
        "android.permission.POST_NOTIFICATIONS",
        "android.permission.VIBRATE",
    )

    @Test
    fun `isolated QA removes the real listener and accepts only a launcher intent`() {
        val qa = read("qa")
        val namespace = "io.github.priyanshuiron.paisapilot"
        assertEquals(
            mapOf("android:name" to "$namespace.capture.AlertListener", "tools:node" to "remove"),
            qa.all("service").single().attributes(),
        )
        val activity = qa.all("activity").single()
        assertEquals("$namespace.MainActivity", activity.getAttribute("android:name"))
        assertEquals("replace", activity.getAttribute("tools:node"))
        assertEquals("android.intent.action.MAIN", activity.all("action").single().getAttribute("android:name"))
        assertEquals(
            listOf(mapOf("android:name" to "android.permission.INTERNET")) +
                forRecaps.map { mapOf("android:name" to it, "tools:node" to "remove") },
            qa.all("uses-permission").map { it.attributes() },
        )
    }

    @Test
    fun `all app manifests stay free of SMS permissions and receivers`() {
        for (variant in listOf("main", "debug", "profile", "qa", "online", "offline")) {
            val names = read(variant).all("*").map { it.getAttribute("android:name") }
            assertEquals(variant, emptyList<String>(), names.filter { it.contains("SMS", ignoreCase = true) })
        }
    }

    @Test
    fun `it also refuses the permissions that plugins would add`() {
        val refused = read("offline")
        assertEquals(forRecaps.size, refused.all("*").size)
        assertEquals(
            forRecaps.map { mapOf("android:name" to it, "tools:node" to "remove") },
            refused.all("uses-permission").map { it.attributes() },
        )
    }

    @Test
    fun `a release that can reach Sarvam adds internet, the microphone, the reminder and the tile`() {
        val added = read("online")
        assertEquals(
            listOf("android.permission.INTERNET") + forRecaps +
                "android.permission.RECEIVE_BOOT_COMPLETED",
            added.all("uses-permission").map { it.getAttribute("android:name") },
        )
        val receivers = added.all("receiver")
        assertEquals(
            listOf("ScheduledNotificationReceiver", "ScheduledNotificationBootReceiver")
                .map { "com.dexterous.flutterlocalnotifications.$it" to "false" },
            receivers.map {
                it.getAttribute("android:name") to it.getAttribute("android:exported")
            },
        )
        assertEquals(
            listOf(
                "android.intent.action.BOOT_COMPLETED",
                "android.intent.action.MY_PACKAGE_REPLACED",
                "android.service.quicksettings.action.QS_TILE",
            ),
            added.all("action").map { it.getAttribute("android:name") },
        )
    }

    @Test
    fun `accepts shared images, PDFs, statements and one message, and nothing else`() {
        val shares = manifest.all("intent-filter")
            .associateBy { it.all("action").single().getAttribute("android:name") }
            .filterKeys { it.startsWith("android.intent.action.SEND") }
        assertEquals(
            setOf("android.intent.action.SEND", "android.intent.action.SEND_MULTIPLE"),
            shares.keys,
        )
        for ((action, filter) in shares) {
            // Several texts at once aren't one message.
            val text = if (action == "android.intent.action.SEND") listOf("text/plain") else emptyList()
            assertEquals("activity", filter.parentNode.nodeName)
            assertEquals(
                listOf("android.intent.category.DEFAULT"),
                filter.all("category").map { it.getAttribute("android:name") },
            )
            assertEquals(
                (listOf("image/*", "application/pdf") + TABLE_TYPES + text)
                    .map { mapOf("android:mimeType" to it) },
                filter.all("data").map { it.attributes() },
            )
        }
    }

    @Test
    fun `looks up UPI payment links and nothing broader`() {
        val intents = queries.all("intent").associate { intent ->
            intent.all("action").single().getAttribute("android:name") to
                intent.all("data").single().attributes()
        }
        assertEquals(
            mapOf(
                "android.intent.action.PROCESS_TEXT" to mapOf("android:mimeType" to "text/plain"),
                "android.intent.action.VIEW" to
                    mapOf("android:scheme" to "upi", "android:host" to "pay"),
            ),
            intents,
        )
    }

    @Test
    fun `names only the apps whose alerts can be read`() {
        assertEquals(
            supportedSources,
            queries.all("package").map { it.getAttribute("android:name") }.toSet(),
        )
    }
}
