package io.github.priyanshuiron.paisapilot.tile

import android.service.quicksettings.TileService
import java.io.File
import javax.xml.parsers.DocumentBuilderFactory
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test
import org.w3c.dom.Element

class RecapTileTest {
    private fun services(sourceSet: String): List<Element> {
        val file = File("src/$sourceSet/AndroidManifest.xml")
        val found = DocumentBuilderFactory.newInstance().newDocumentBuilder().parse(file)
            .getElementsByTagName("service")
        return (0 until found.length).map { found.item(it) as Element }
    }

    @Test
    fun `only Android can start the tile, and only a build that can listen has it`() {
        val tile = services("online").single()
        val attributes = (0 until tile.attributes.length)
            .associate { tile.attributes.item(it).nodeName to tile.attributes.item(it).nodeValue }
        assertEquals(
            mapOf(
                "android:name" to "io.github.priyanshuiron.paisapilot.tile.RecapTile",
                "android:exported" to "true",
                "android:permission" to "android.permission.BIND_QUICK_SETTINGS_TILE",
                "android:label" to TILE_LABEL,
                "android:icon" to "@drawable/ic_reminder",
            ),
            attributes,
        )
        val action = tile.getElementsByTagName("action").item(0) as Element
        assertEquals(TileService.ACTION_QS_TILE, action.getAttribute("android:name"))
        assertTrue(File("src/main/res/drawable/ic_reminder.xml").exists())
        for (other in listOf("main", "offline")) {
            assertFalse(services(other).any { "tile" in it.getAttribute("android:name") })
        }
    }

    @Test
    fun `the manifest names a real tile service`() {
        val name = services("online").single().getAttribute("android:name")
        assertEquals(TileService::class.java, Class.forName(name).superclass)
    }

    @Test
    fun `a tap is handed over once, and other ways of opening the app aren't taps`() {
        val taps = Taps()
        assertFalse(taps.offer("android.intent.action.MAIN"))
        assertFalse(taps.offer(null))
        assertFalse(taps.take())
        assertTrue(taps.offer(OPEN_RECORDER))
        assertTrue(taps.take())
        assertFalse(taps.take())
    }
}
