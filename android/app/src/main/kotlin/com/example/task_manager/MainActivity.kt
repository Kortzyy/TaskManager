package com.example.task_manager

import android.content.ActivityNotFoundException
import android.content.Intent
import android.net.Uri
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    // Opens the links that lib/utils/browser.dart sends, and answers whether it worked.
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "todos/browser")
            .setMethodCallHandler { call, result ->
                if (call.method == "open") {
                    result.success(open(call.arguments as String))
                } else {
                    result.notImplemented()
                }
            }
    }

    private fun open(link: String): Boolean =
        try {
            startActivity(Intent(Intent.ACTION_VIEW, Uri.parse(link)))
            true
        } catch (_: ActivityNotFoundException) {
            // The phone has no browser.
            false
        }
}
