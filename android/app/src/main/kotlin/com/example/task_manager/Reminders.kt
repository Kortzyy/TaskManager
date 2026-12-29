package com.example.task_manager

import android.app.AlarmManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.Build
import android.os.PowerManager
import android.os.SystemClock
import android.text.format.DateFormat
import android.text.format.DateUtils
import org.json.JSONArray
import org.json.JSONObject
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

// Shows a notification one day before a task is due, also when the app is
// closed.
//
// The app keeps the reminders that are still to come, and asks the phone to
// wake it up for the first one. After showing that, it asks for the next.
object Reminders {
    // Opens the app with its page of notifications.
    const val ACTION_OPEN = "com.example.task_manager.OPEN_REMINDERS"

    private const val CHANNEL = "reminders"
    private const val STILL_TO_COME = "still_to_come"
    private const val CAN_GET_LOST = "can_get_lost"

    // Phones of these makers drop the reminders of an app that you swipe away,
    // until a switch in their settings lets it start by itself.
    private val STRICT_MAKERS = setOf(
        "xiaomi", "redmi", "poco", "oppo", "realme", "oneplus", "vivo", "iqoo",
        "huawei", "honor", "tecno", "infinix", "itel",
    )

    // A task that you have not been reminded of yet, in the words of
    // lib/providers/task_provider.dart.
    private class Reminder(val json: JSONObject) {
        val id = json.getInt("id")
        val title: String = json.getString("title")
        val remindAt = timeOf("remindAt")
        val deadline = timeOf("deadline")
        val hasTime = json.getBoolean("hasTime")

        // There is no time zone in it, because 9:00 is 9:00 wherever you are.
        private fun timeOf(name: String): Long =
            SimpleDateFormat("yyyy-MM-dd'T'HH:mm", Locale.US).parse(json.getString(name))!!.time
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
        val waiting = stillToCome(context)
        if (waiting.any { isLost(it) }) {
            texts(context).edit().putBoolean(CAN_GET_LOST, true).apply()
        }
        val late = waiting.map { it.id }
        showDue(context, reminders.filter { it.remindAt > now() || it.id in late })
    }

    // A phone that was off at the time of a reminder has not lost it. It calls
    // the app a while after it has started.
    private fun isLost(reminder: Reminder): Boolean {
        val phoneStarted = now() - SystemClock.elapsedRealtime()
        return reminder.remindAt in phoneStarted..now() - DateUtils.MINUTE_IN_MILLIS
    }

    // Shows what has to be shown by now, and waits for the rest.
    fun showDue(context: Context) = showDue(context, stillToCome(context))

    private fun showDue(context: Context, reminders: List<Reminder>) {
        val (due, later) = reminders.partition { it.remindAt <= now() }
        // A phone that was off for a day can be too late.
        due.filter { it.deadline > now() }.forEach { show(context, it) }

        texts(context).edit()
            .putString(STILL_TO_COME, JSONArray(later.map { it.json }).toString())
            .apply()
        wakeUpAt(context, later.minOfOrNull { it.remindAt })
    }

    private fun wakeUpAt(context: Context, time: Long?) {
        val alarms = context.getSystemService(AlarmManager::class.java)
        val wakeUp = PendingIntent.getBroadcast(
            context,
            0,
            Intent(context, RemindersReceiver::class.java),
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
        )
        if (time == null) {
            alarms.cancel(wakeUp)
        } else if (Build.VERSION.SDK_INT < 31 || alarms.canScheduleExactAlarms()) {
            alarms.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, time, wakeUp)
        } else {
            // On Android 12, the settings can forbid alarms to the minute. This
            // one can come an hour late, or later while the phone saves battery.
            alarms.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, time, wakeUp)
        }
    }

    // Whether the phone may hold back a closed app to save its battery.
    fun canBeHeldBack(context: Context): Boolean =
        !context.getSystemService(PowerManager::class.java)
            .isIgnoringBatteryOptimizations(context.packageName)

    // Whether the phone may drop the reminders of a closed app. An app can't see
    // the switch for that. So a strict phone gets a yes until you have been to
    // its settings, and any phone gets one after it has lost a reminder.
    fun canGetLost(context: Context): Boolean {
        val isStrict = listOf(Build.MANUFACTURER, Build.BRAND)
            .any { it.lowercase(Locale.US) in STRICT_MAKERS }
        return texts(context).getBoolean(CAN_GET_LOST, isStrict)
    }

    fun settingsOpened(context: Context) =
        texts(context).edit().putBoolean(CAN_GET_LOST, false).apply()

    private fun show(context: Context, reminder: Reminder) {
        val open = PendingIntent.getActivity(
            context,
            0,
            Intent(context, MainActivity::class.java)
                .setAction(ACTION_OPEN)
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP),
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
        )
        val notification = if (Build.VERSION.SDK_INT >= 26) {
            // "Due tomorrow" is not true any more once the task is overdue.
            Notification.Builder(context, CHANNEL).setTimeoutAfter(reminder.deadline - now())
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
                .setContentIntent(open)
                .setAutoCancel(true)
                .build(),
        )
    }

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
            channel.description = "One day before a task is due"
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
