package io.github.priyanshuiron.paisapilot

import android.content.Intent
import android.os.Bundle
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.github.priyanshuiron.paisapilot.capture.CaptureChannel
import io.github.priyanshuiron.paisapilot.share.ShareChannel
import io.github.priyanshuiron.paisapilot.tile.TileChannel
import io.github.priyanshuiron.paisapilot.upi.UpiAppsChannel

class MainActivity : FlutterActivity() {
    private var capture: CaptureChannel? = null
    private var upiApps: UpiAppsChannel? = null
    private var share: ShareChannel? = null
    private var tile: TileChannel? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        // Android hands a restored screen, or one reopened from Recents, the share or tile tap it
        // first opened with. That one has been dealt with.
        val old = savedInstanceState != null ||
            intent.flags and Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY != 0
        if (old) intent = Intent(Intent.ACTION_MAIN)
        super.onCreate(savedInstanceState)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        capture = CaptureChannel(this, flutterEngine.dartExecutor.binaryMessenger)
        upiApps = UpiAppsChannel(this, flutterEngine.dartExecutor.binaryMessenger)
        share = ShareChannel(this, flutterEngine.dartExecutor.binaryMessenger).also { it.offer(intent) }
        tile = TileChannel(this, flutterEngine.dartExecutor.binaryMessenger).also { it.offer(intent) }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        share?.offer(intent)
        tile?.offer(intent)
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode == ShareChannel.CHOOSE_FILES && resultCode == RESULT_OK) {
            share?.offerChosen(data)
        }
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        tile?.close()
        tile = null
        share?.close()
        share = null
        upiApps?.close()
        upiApps = null
        capture?.close()
        capture = null
        super.cleanUpFlutterEngine(flutterEngine)
    }
}
