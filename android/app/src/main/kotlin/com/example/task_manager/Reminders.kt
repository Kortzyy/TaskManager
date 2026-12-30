package com.example.task_manager

import android.app.ActivityManager
import android.app.AlarmManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.pm.ApplicationInfo
import android.os.Build
import android.os.PowerManager
import android.os.Process
import android.os.SystemClock
import android.provider.Settings
import android.text.format.DateFormat
import android.text.format.DateUtils
import org.json.JSONArray
import org.json.JSONObject
import java.text.SimpleDateFormat
import java.util.Calendar
import java.util.Date
import java.util.Locale

// Shows a notification when it is time for a reminder, also when the app is
// closed.
//
// The app keeps the reminders that are still to come, and asks the phone to
// wake it up for the first one. After showing that, it asks for the next.
object Reminders {
    // Opens the app with its page of notifications.
    const val ACTION_OPEN = "com.example.task_manager.OPEN_REMINDERS"

    private const val CHANNEL = "reminders"
    private const val STILL_TO_COME = "still_to_come"
    private const val EXPECTED_AT = "expected_at"
    private const val STARTS_OF_PHONE = "starts_of_phone"
    private const val NEEDS_ALARM_CLOCK = "needs_alarm_clock"
    private const val NEEDS_SETTINGS = "needs_settings"

    // Phones of these makers can stop an app that you swipe away, until a switch
    // in their settings lets it start by itself. They can also delay its alarms
    // without telling the app.
    private val STRICT_MAKERS = setOf(
        "xiaomi", "redmi", "poco", "oppo", "realme", "oneplus", "vivo", "iqoo",
        "huawei", "honor", "tecno", "infinix", "itel",
    )

    private val isStrict
        get() = listOf(Build.MANUFACTURER, Build.BRAND)
            .any { it.lowercase(Locale.US) in STRICT_MAKERS }

    // Whether you have been to the settings since the app was started.
    private var hasOpenedSettings = false

    // A task that you have not been reminded of yet, in the words of
    // lib/providers/task_provider.dart.
    private class Reminder(val json: JSONObject) {
        val id = json.getInt("id")
        val title: String = json.getString("title")
        val remindAt = timeOf("remindAt")
        val deadline = timeOf("deadline")
        val hasTime = json.getBoolean("hasTime")

        // The notification says "Due tomorrow" or "Due today", and this is how
        // long that is true.
        val until = if (remindAt < deadline) deadline else midnightAfter(deadline)

        // There is no time zone in it, because 9:00 is 9:00 wherever you are.
        private fun timeOf(name: String): Long =
            SimpleDateFormat("yyyy-MM-dd'T'HH:mm", Locale.US).parse(json.getString(name))!!.time

        private fun midnightAfter(time: Long): Long =
            Calendar.getInstance().run {
                timeInMillis = time
                set(get(Calendar.YEAR), get(Calendar.MONTH), get(Calendar.DATE) + 1, 0, 0, 0)
                timeInMillis
            }
    }

    // Takes over the list of the app.
    fun replaceAll(context: Context, json: String) {
        val reminders = read(json)

        // What is gone from the list, you have finished or seen in the app. What
        // is due later now, you have moved to another day.
        val due = reminders.filter { it.remindAt <= now() }.map { it.id }
        val manager = notifications(context)
        for (shown in manager.activeNotifications) {
            if (shown.id !in due) manager.cancel(shown.id)
        }

        // The time of a reminder can be over because the phone has shown it, but
        // also because the phone has not called the app for it.
        val waiting = stillToCome(context).map { it.id }
        showDue(context, reminders.filter { it.remindAt > now() || it.id in waiting })
    }

    // Shows what has to be shown by now, and waits for the rest.
    fun showDue(context: Context) = showDue(context, stillToCome(context))

    private fun showDue(context: Context, reminders: List<Reminder>) {
        val (due, later) = reminders.partition { it.remindAt <= now() }
        if (due.isNotEmpty() && isPhoneLate(context)) rememberDelay(context)
        // A phone that was off for a day can be too late.
        due.filter { it.until > now() }.forEach { show(context, it) }

        texts(context).edit()
            .putString(STILL_TO_COME, JSONArray(later.map { it.json }).toString())
            .apply()
        wakeUpAt(context, later.minOfOrNull { it.remindAt })
    }

    // Whether the phone should have called the app before now. This counts from
    // the start of the phone, because its clock can be changed. A phone that was
    // off at the time is not late.
    private fun isPhoneLate(context: Context): Boolean {
        val expectedAt = texts(context).getLong(EXPECTED_AT, Long.MAX_VALUE)
        return texts(context).getInt(STARTS_OF_PHONE, 0) == startsOfPhone(context) &&
            SystemClock.elapsedRealtime() - expectedAt > DateUtils.MINUTE_IN_MILLIS
    }

    private fun startsOfPhone(context: Context): Int =
        Settings.Global.getInt(context.contentResolver, Settings.Global.BOOT_COUNT, 0)

    // An alarm clock helps against delays. If the app uses that already, or if the
    // phone has stopped the app, only the settings of the phone can help.
    private fun rememberDelay(context: Context) {
        val needsSettings = needsAlarmClock(context) || wasStopped(context)
        texts(context).edit()
            .putBoolean(if (needsSettings) NEEDS_SETTINGS else NEEDS_ALARM_CLOCK, true)
            .apply()
    }

    private fun wakeUpAt(context: Context, time: Long?) {
        val alarms = context.getSystemService(AlarmManager::class.java)
        val wakeUp = PendingIntent.getBroadcast(
            context,
            0,
            Intent(context, RemindersReceiver::class.java),
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
        )
        val expected = texts(context).edit().remove(EXPECTED_AT)
        if (time == null) {
            alarms.cancel(wakeUp)
        } else if (Build.VERSION.SDK_INT >= 31 && !alarms.canScheduleExactAlarms()) {
            // The settings of Android 12 can forbid alarms to the minute. This one
            // can come an hour late, or later while the phone saves battery.
            alarms.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, time, wakeUp)
        } else {
            if (needsAlarmClock(context)) {
                // Android never moves an alarm clock. While it is set, the phone
                // can show a small clock. A tap on that opens the app.
                val clock = AlarmManager.AlarmClockInfo(time, openApp(context, Intent.ACTION_MAIN))
                alarms.setAlarmClock(clock, wakeUp)
            } else {
                alarms.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, time, wakeUp)
            }
            expected
                .putLong(EXPECTED_AT, SystemClock.elapsedRealtime() + time - now())
                .putInt(STARTS_OF_PHONE, startsOfPhone(context))
        }
        expected.apply()
    }

    private fun needsAlarmClock(context: Context): Boolean =
        isStrict || texts(context).getBoolean(NEEDS_ALARM_CLOCK, false)

    // Whether the phone may hold back a closed app to save its battery.
    fun canBeHeldBack(context: Context): Boolean =
        !context.getSystemService(PowerManager::class.java)
            .isIgnoringBatteryOptimizations(context.packageName)

    // Whether the phone may drop the reminders of a closed app. An app can't see
    // the switch for that. So a strict phone gets a yes until you have been to
    // its settings, and any phone gets one after it has lost a reminder.
    fun canGetLost(context: Context): Boolean =
        texts(context).getBoolean(NEEDS_SETTINGS, isStrict)

    // Whether that has happened to the app since it was open the last time. On a
    // phone that isn't strict, you have stopped it yourself, and "flutter run"
    // always does that before it starts the app.
    fun wasStoppedByPhone(context: Context): Boolean {
        val isDebug = context.applicationInfo.flags and ApplicationInfo.FLAG_DEBUGGABLE != 0
        return isStrict && !isDebug && !hasOpenedSettings && wasStopped(context)
    }

    // Android cancels all alarms of an app that is stopped. Before version 15, it
    // doesn't tell the app about that.
    private fun wasStopped(context: Context): Boolean =
        Build.VERSION.SDK_INT >= 35 &&
            context.getSystemService(ActivityManager::class.java)
                .getHistoricalProcessStartReasons(1)
                .any { it.pid == Process.myPid() && it.wasForceStopped() }

    fun settingsOpened(context: Context) {
        hasOpenedSettings = true
        texts(context).edit().putBoolean(NEEDS_SETTINGS, false).apply()
    }

    private fun show(context: Context, reminder: Reminder) {
        val notification = if (Build.VERSION.SDK_INT >= 26) {
            Notification.Builder(context, CHANNEL).setTimeoutAfter(reminder.until - now())
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(context)
                .setPriority(Notification.PRIORITY_HIGH)
                .setDefaults(Notification.DEFAULT_ALL)
        }
        notifications(context).notify(
            reminder.id,
            notification
                .setSmallIcon(R.drawable.ic_reminder)
                .setColor(context.getColor(R.color.app_violet))
                .setContentTitle(reminder.title)
                .setContentText(whenDue(context, reminder))
                .setCategory(Notification.CATEGORY_REMINDER)
                .setContentIntent(openApp(context, ACTION_OPEN))
                .setAutoCancel(true)
                .build(),
        )
    }

    private fun openApp(context: Context, action: String): PendingIntent =
        PendingIntent.getActivity(
            context,
            0,
            Intent(context, MainActivity::class.java)
                .setAction(action)
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP),
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
        )

    // "Due tomorrow at 9:00 AM". Without a time, a task is due by midnight at
    // the end of its day.
    private fun whenDue(context: Context, reminder: Reminder): String {
        val moment = if (reminder.hasTime) reminder.deadline else reminder.deadline - 1
        val day = if (DateUtils.isToday(moment)) "today" else "tomorrow"
        if (!reminder.hasTime) return "Due $day"
        return "Due $day at ${DateFormat.getTimeFormat(context).format(Date(moment))}"
    }

    fun canShow(context: Context): Boolean {
        val manager = notifications(context)
        val isChannelOff = Build.VERSION.SDK_INT >= 26 &&
            manager.getNotificationChannel(CHANNEL).importance == NotificationManager.IMPORTANCE_NONE
        return manager.areNotificationsEnabled() && !isChannelOff
    }

    // The channel is what you see in the settings of the phone. Making it again
    // changes nothing.
    private fun notifications(context: Context): NotificationManager {
        val manager = context.getSystemService(NotificationManager::class.java)
        if (Build.VERSION.SDK_INT >= 26) {
            val channel =
                NotificationChannel(CHANNEL, "Reminders", NotificationManager.IMPORTANCE_HIGH)
            channel.description = "Before a task is due"
            manager.createNotificationChannel(channel)
        }
        return manager
    }

    private fun stillToCome(context: Context) =
        read(texts(context).getString(STILL_TO_COME, null) ?: "[]")

    private fun read(json: String): List<Reminder> {
        val list = JSONArray(json)
        return List(list.length()) { Reminder(list.getJSONObject(it)) }
    }

    private fun texts(context: Context) =
        context.getSharedPreferences("reminders", Context.MODE_PRIVATE)

    private fun now() = System.currentTimeMillis()
}

// The phone calls this when it is time for the next reminder. It forgets that
// time when it is switched off, so it also calls this after it has started, when
// its clock is changed, and when the app may set alarms to the minute again.
class RemindersReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) = Reminders.showDue(context)
}
