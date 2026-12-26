package dev.wisnij.unitary

import android.os.Build
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        // Called from lib/shared/utils/android_api_level.dart.
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "dev.wisnij.unitary/platform",
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "getAndroidApiLevel" -> result.success(Build.VERSION.SDK_INT)
                else -> result.notImplemented()
            }
        }
    }
}
