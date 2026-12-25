package io.github.priyanshuiron.paisapilot.upi

import io.github.priyanshuiron.paisapilot.capture.supportedSources
import java.io.File
import javax.xml.parsers.DocumentBuilderFactory
import org.junit.Assert.assertEquals
import org.junit.Test
import org.w3c.dom.Element

/** Keeps what the app can see on a phone as narrow as it says. Gradle runs this in `app/android/app`. */
class ManifestTest {
    private val manifest = DocumentBuilderFactory.newInstance().newDocumentBuilder()
        .parse(File("src/main/AndroidManifest.xml")).documentElement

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
    fun `asks for no permission to see other apps`() {
        assertEquals(
            listOf("android.permission.INTERNET"),
            manifest.all("uses-permission").map { it.getAttribute("android:name") },
        )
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
    fun `names only the four apps whose alerts can be read`() {
        assertEquals(
            supportedSources,
            queries.all("package").map { it.getAttribute("android:name") }.toSet(),
        )
    }
}
