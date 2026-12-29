package io.github.priyanshuiron.paisapilot

import android.content.Intent
import android.os.Build
import android.os.Bundle
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.github.priyanshuiron.paisapilot.ask.AskChannel
import io.github.priyanshuiron.paisapilot.capture.CaptureChannel
import io.github.priyanshuiron.paisapilot.open.OpenChannel
import io.github.priyanshuiron.paisapilot.share.ShareChannel
import io.github.priyanshuiron.paisapilot.tile.TileChannel
import io.github.priyanshuiron.paisapilot.upi.UpiAppsChannel
import io.github.priyanshuiron.paisapilot.widget.WidgetsChannel

class MainActivity : FlutterActivity() {
    private var capture: CaptureChannel? = null
    private var upiApps: UpiAppsChannel? = null
    private var share: ShareChannel? = null
    private var tile: TileChannel? = null
    private var ask: AskChannel? = null
    private var widgets: WidgetsChannel? = null
    private var open: OpenChannel? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        // Android hands a restored screen, or one reopened from Recents, the share or tap it
        // first opened with. That one has been dealt with.
        val old = savedInstanceState != null ||
            intent.flags and Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY != 0
        if (old) intent = Intent(Intent.ACTION_MAIN)
        super.onCreate(savedInstanceState)
        // Flutter's first frame looks the same as Android's launch screen and starts moving at
        // once. Without this, Android would fade its own out over the top of it.
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            splashScreen.setOnExitAnimationListener { it.remove() }
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        capture = CaptureChannel(this, flutterEngine.dartExecutor.binaryMessenger)
        upiApps = UpiAppsChannel(this, flutterEngine.dartExecutor.binaryMessenger)
        val opened = intent
        share = ShareChannel(this, flutterEngine.dartExecutor.binaryMessenger).also {
            // This screen would otherwise hold a shared message for as long as it is open.
            if (it.offer(opened)) intent = Intent(Intent.ACTION_MAIN)
        }
        tile = TileChannel(this, flutterEngine.dartExecutor.binaryMessenger).also { it.offer(opened) }
        ask = AskChannel(this, flutterEngine.dartExecutor.binaryMessenger)
        widgets = WidgetsChannel(this, flutterEngine.dartExecutor.binaryMessenger)
        open = OpenChannel(flutterEngine.dartExecutor.binaryMessenger).also {
            // Nor should it save an answer again.
            if (it.offer(opened)) intent = Intent(Intent.ACTION_MAIN)
        }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        share?.offer(intent)
        tile?.offer(intent)
        open?.offer(intent)
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode == ShareChannel.CHOOSE_FILES && resultCode == RESULT_OK) {
            share?.offerChosen(data)
        }
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        open?.close()
        open = null
        widgets?.close()
        widgets = null
        ask?.close()
        ask = null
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
