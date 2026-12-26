package io.github.priyanshuiron.paisapilot.tile

import android.app.Activity
import android.app.StatusBarManager
import android.content.ComponentName
import android.content.Intent
import android.graphics.drawable.Icon
import android.os.Build
import androidx.annotation.RequiresApi
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import io.github.priyanshuiron.paisapilot.R
import java.util.concurrent.atomic.AtomicBoolean

/** Remembers that the tile opened the app until Dart asks. */
internal class Taps {
    private val waiting = AtomicBoolean()

    fun offer(action: String?): Boolean =
        (action == OPEN_RECORDER).also { if (it) waiting.set(true) }

    fun take(): Boolean = waiting.getAndSet(false)
}

/** Tells Dart when the tile was tapped, and asks Android to add it. `RecapTile` in Dart is the other end. */
class TileChannel(private val activity: Activity, messenger: BinaryMessenger) {
    private val taps = Taps()
    private val channel = MethodChannel(messenger, "paisapilot/tile")

    init {
        channel.setMethodCallHandler { call, result ->
            when {
                call.method == "take" -> result.success(taps.take())
                call.method == "canAdd" -> result.success(Build.VERSION.SDK_INT >= 33)
                call.method == "add" && Build.VERSION.SDK_INT >= 33 -> add(result)
                else -> result.notImplemented()
            }
        }
    }

    /** Main thread only. Does nothing for any other way of opening the app. */
    fun offer(intent: Intent) {
        if (taps.offer(intent.action)) channel.invokeMethod("tapped", null)
    }

    /** True if the tile is there now, false if the person said no, and null if Android couldn't. */
    @RequiresApi(33)
    private fun add(result: MethodChannel.Result) {
        activity.getSystemService(StatusBarManager::class.java).requestAddTileService(
            ComponentName(activity, RecapTile::class.java),
            TILE_LABEL,
            Icon.createWithResource(activity, R.drawable.ic_reminder),
            activity.mainExecutor,
        ) { outcome ->
            result.success(
                when (outcome) {
                    StatusBarManager.TILE_ADD_REQUEST_RESULT_TILE_ADDED,
                    StatusBarManager.TILE_ADD_REQUEST_RESULT_TILE_ALREADY_ADDED -> true
                    StatusBarManager.TILE_ADD_REQUEST_RESULT_TILE_NOT_ADDED -> false
                    else -> null
                },
            )
        }
    }

    fun close() = channel.setMethodCallHandler(null)
}
