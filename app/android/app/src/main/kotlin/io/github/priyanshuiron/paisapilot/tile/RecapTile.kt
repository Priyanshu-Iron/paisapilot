package io.github.priyanshuiron.paisapilot.tile

import android.annotation.SuppressLint
import android.app.PendingIntent
import android.content.Intent
import android.os.Build
import android.service.quicksettings.Tile
import android.service.quicksettings.TileService
import io.github.priyanshuiron.paisapilot.MainActivity

internal const val OPEN_RECORDER = "io.github.priyanshuiron.paisapilot.OPEN_RECORDER"

/** The same as in the online manifest. Android shows it under the tile and when asking to add it. */
internal const val TILE_LABEL = "Add by voice"

/**
 * A Quick Settings tile that opens the app at the recorder. It records nothing itself, and nothing
 * is recorded there either until the person taps Start.
 */
class RecapTile : TileService() {
    override fun onStartListening() {
        // It isn't a switch, so it never looks turned on.
        qsTile?.apply { state = Tile.STATE_INACTIVE }?.updateTile()
    }

    override fun onClick() {
        if (isLocked) unlockAndRun(::openRecorder) else openRecorder()
    }

    // Android 14 throws unless it gets a PendingIntent, and versions before it have only the other.
    @SuppressLint("StartActivityAndCollapseDeprecated")
    @Suppress("DEPRECATION")
    private fun openRecorder() {
        val open = Intent(this, MainActivity::class.java)
            .setAction(OPEN_RECORDER)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        if (Build.VERSION.SDK_INT >= 34) {
            startActivityAndCollapse(
                PendingIntent.getActivity(this, 0, open, PendingIntent.FLAG_IMMUTABLE),
            )
        } else {
            startActivityAndCollapse(open)
        }
    }
}
