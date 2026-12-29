package com.example.task_manager

import android.Manifest
import android.content.ActivityNotFoundException
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.provider.Settings
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

// Does what lib/utils/phone.dart asks for.
class MainActivity : FlutterActivity() {
    private lateinit var channel: MethodChannel

    private var wasOpenedByReminder = false

    // Whether the last question for permission came after a refusal.
    private var wasRefusedBefore = false

    override fun onCreate(savedInstanceState: Bundle?) {
        // The phone can close the app to save memory, and open it later with the
        // same intent. That isn't a new tap.
        wasOpenedByReminder = savedInstanceState == null && isTapOnReminder(intent)
        super.onCreate(savedInstanceState)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "todos/phone")
        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                "openLink" -> {
                    val link = Uri.parse(call.arguments as String)
                    result.success(open(Intent(Intent.ACTION_VIEW, link)))
                }

                "read" -> result.success(texts().getString(call.arguments as String, null))

                "write" -> {
                    texts().edit()
                        .putString(call.argument("name"), call.argument("text"))
                        .apply()
                    result.success(null)
                }

                "setReminders" -> {
                    Reminders.replaceAll(this, call.arguments as String)
                    result.success(null)
                }

                "canNotify" -> result.success(Reminders.canShow(this))

                "turnOnNotifications" -> {
                    turnOnNotifications(orOpenSettings = call.arguments as Boolean)
                    result.success(null)
                }

                "canBeHeldBack" -> result.success(Reminders.canBeHeldBack(this))

                "askToRunInBackground" -> {
                    askToRunInBackground()
                    result.success(null)
                }

                "canGetLost" -> result.success(Reminders.canGetLost(this))

                "openAppSettings" -> {
                    if (openAppSettings()) Reminders.settingsOpened(this)
                    result.success(null)
                }

                "wasOpenedByReminder" -> result.success(wasOpenedByReminder)

                else -> result.notImplemented()
            }
        }
    }

    // A tap on a reminder while the app is still open.
    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        if (!isTapOnReminder(intent)) return
        wasOpenedByReminder = true
        channel.invokeMethod("reminderTapped", null)
    }

    private fun isTapOnReminder(intent: Intent): Boolean {
        // The list of recent apps can repeat an old intent too.
        val isRepeated = intent.flags and Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY != 0
        return intent.action == Reminders.ACTION_OPEN && !isRepeated
    }

    // The texts that the app keeps on the phone.
    private fun texts() = getSharedPreferences("texts", Context.MODE_PRIVATE)

    // Since Android 13, an app needs permission to show notifications. Before
    // that, they can only be off in the settings.
    private fun turnOnNotifications(orOpenSettings: Boolean) {
        val permission = Manifest.permission.POST_NOTIFICATIONS
        if (Build.VERSION.SDK_INT >= 33 &&
            checkSelfPermission(permission) != PackageManager.PERMISSION_GRANTED
        ) {
            wasRefusedBefore = shouldShowRequestPermissionRationale(permission)
            requestPermissions(
                arrayOf(permission),
                if (orOpenSettings) ASK_OR_OPEN_SETTINGS else ASK,
            )
        } else if (orOpenSettings) {
            openNotificationSettings()
        }
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<String>,
        grantResults: IntArray,
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode != ASK_OR_OPEN_SETTINGS) return
        if (grantResults.firstOrNull() != PackageManager.PERMISSION_DENIED) return
        // After two refusals, the phone doesn't ask any more and says no right
        // away. Then only its settings can help.
        val isRefusedNow = shouldShowRequestPermissionRationale(permissions[0])
        if (!wasRefusedBefore && !isRefusedNow) openNotificationSettings()
    }

    private fun openNotificationSettings() {
        if (Build.VERSION.SDK_INT >= 26) {
            open(
                Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS)
                    .putExtra(Settings.EXTRA_APP_PACKAGE, packageName),
            )
        } else {
            openAppSettings()
        }
    }

    // The phone asks this with a question of its own. One that can't has a list
    // of apps in its settings.
    private fun askToRunInBackground() {
        val question = Intent(Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS, thisApp())
        if (!open(question)) open(Intent(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS))
    }

    private fun openAppSettings(): Boolean =
        open(Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, thisApp()))

    private fun thisApp() = Uri.fromParts("package", packageName, null)

    // Says whether that worked. A link doesn't open on a phone without a browser.
    private fun open(intent: Intent): Boolean =
        try {
            startActivity(intent)
            true
        } catch (_: ActivityNotFoundException) {
            false
        }

    private companion object {
        const val ASK = 1
        const val ASK_OR_OPEN_SETTINGS = 2
    }
}
