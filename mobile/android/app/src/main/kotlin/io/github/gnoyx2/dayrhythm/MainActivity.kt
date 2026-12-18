package io.github.gnoyx2.dayrhythm

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "dayrhythm/watch")
            .setMethodCallHandler { call, result ->
                val snapshot = call.arguments as? String
                if (call.method == "sync" && snapshot != null) {
                    WatchSyncService.saveAndSend(applicationContext, snapshot)
                    result.success(null)
                } else {
                    result.notImplemented()
                }
            }
    }
}
