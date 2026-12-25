package io.github.priyanshuiron.paisapilot

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.github.priyanshuiron.paisapilot.capture.CaptureChannel
import io.github.priyanshuiron.paisapilot.upi.UpiAppsChannel

class MainActivity : FlutterActivity() {
    private var capture: CaptureChannel? = null
    private var upiApps: UpiAppsChannel? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        capture = CaptureChannel(this, flutterEngine.dartExecutor.binaryMessenger)
        upiApps = UpiAppsChannel(this, flutterEngine.dartExecutor.binaryMessenger)
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        upiApps?.close()
        upiApps = null
        capture?.close()
        capture = null
        super.cleanUpFlutterEngine(flutterEngine)
    }
}
