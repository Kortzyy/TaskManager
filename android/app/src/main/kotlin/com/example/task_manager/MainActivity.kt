package com.example.task_manager

import android.Manifest
import android.app.PendingIntent
import android.content.ActivityNotFoundException
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.provider.Settings
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.util.Locale

// Does what lib/utils/phone.dart asks for.
class MainActivity : FlutterActivity() {
    private lateinit var channel: MethodChannel
    private val files = FileChooser(this)

    // The page that the app was opened with, by a tap outside of it.
    private var firstPage: String? = null

    // Whether the last question for permission came after a refusal.
    private var wasRefusedBefore = false

    override fun onCreate(savedInstanceState: Bundle?) {
        // The phone can close the app to save memory, and open it later with the
        // same intent. That isn't a new tap.
        if (savedInstanceState == null) firstPage = pageOf(intent)
        forgetInstalledUpdate()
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

                "installedApk" -> result.success(applicationInfo.sourceDir)

                "updateFolder" -> result.success(updateFolder().path)

                "install" -> result.success(install(File(call.arguments as String)))

                "read" -> result.success(savedTexts.getString(call.arguments as String, null))

                "write" -> {
                    savedTexts.edit()
                        .putString(call.argument("name"), call.argument("text"))
                        .apply()
                    result.success(null)
                }

                "saveFile" ->
                    files.save(call.argument("name")!!, call.argument("text")!!, result)

                "openFile" -> files.open(result)

                "refresh" -> {
                    Tasks.refresh(this)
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

                "wasStopped" -> result.success(Reminders.wasStoppedByPhone(this))

                "maker" -> result.success(Build.MANUFACTURER.lowercase(Locale.US))

                "openAppSettings" -> {
                    if (openAppSettings()) Reminders.settingsOpened(this)
                    result.success(null)
                }

                "firstPage" -> result.success(firstPage)

                else -> result.notImplemented()
            }
        }
        Tasks.app = channel
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        super.cleanUpFlutterEngine(flutterEngine)
        // The app can have been started again before the phone closes this one.
        if (Tasks.app === channel) Tasks.app = null
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        files.onChosen(requestCode, data?.data)
    }

    // A tap on a reminder or on the widget while the app is still open.
    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        val page = pageOf(intent) ?: return
        firstPage = page
        channel.invokeMethod("openPage", page)
    }

    // The names are in lib/utils/phone.dart.
    private fun pageOf(intent: Intent): String? {
        // The list of recent apps can repeat an old intent too.
        val isRepeated = intent.flags and Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY != 0
        return when (intent.action.takeUnless { isRepeated }) {
            Reminders.ACTION_OPEN -> "notifications"
            TodayWidget.ACTION_ADD -> "newTask"
            else -> null
        }
    }

    // Where the app makes the APK of a newer version. res/xml/update_files.xml
    // lets the phone read it there.
    private fun updateFolder() = File(cacheDir, "update")

    // Once it is installed, that APK only takes up space.
    private fun forgetInstalledUpdate() {
        val installedAt = packageManager.getPackageInfo(packageName, 0).lastUpdateTime
        if (updateFolder().lastModified() < installedAt) updateFolder().deleteRecursively()
    }

    // The phone asks if it may do this. Android closes the app to replace it, so
    // the page that says when it is done has to be a task of its own.
    private fun install(apk: File): Boolean =
        open(
            Intent(Intent.ACTION_VIEW)
                .setDataAndType(
                    FileProvider.getUriForFile(this, "$packageName.update", apk),
                    "application/vnd.android.package-archive",
                )
                .addFlags(
                    Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_ACTIVITY_NEW_TASK,
                ),
        )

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

    companion object {
        private const val ASK = 1
        private const val ASK_OR_OPEN_SETTINGS = 2

        // Opens the app from a notification or from the widget.
        fun open(context: Context, action: String = Intent.ACTION_MAIN): PendingIntent =
            PendingIntent.getActivity(
                context,
                0,
                Intent(context, MainActivity::class.java)
                    .setAction(action)
                    .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP),
                PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
            )
    }
}
