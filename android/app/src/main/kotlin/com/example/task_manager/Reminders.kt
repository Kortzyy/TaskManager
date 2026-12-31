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
import android.graphics.drawable.Icon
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

// Shows a notification when it is time to remind you of a task, also when the app
// is closed.
//
// The app keeps the times of the reminders that are still to come, and asks the
// phone to wake it up for the first one. After showing that, it asks for the
// next.
object Reminders {
    // Opens the app with its page of notifications.
    const val ACTION_OPEN = "com.example.task_manager.OPEN_REMINDERS"

    // What the buttons of a notification do.
    const val ACTION_FINISH = "com.example.task_manager.FINISH"
    const val ACTION_SNOOZE = "com.example.task_manager.SNOOZE"

    private const val ACTION_NEW_DAY = "com.example.task_manager.NEW_DAY"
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

    // Goes by what the tasks say now. The app calls this when it starts, and after
    // every change.
    fun update(context: Context) {
        val reminders = reminders(context)

        // The other tasks, you have finished, snoozed, seen in the app, or moved to
        // another day.
        val due = reminders.filter { it.remindAt <= now() }.map { it.id }
        val manager = notifications(context)
        for (shown in manager.activeNotifications) {
            if (shown.id !in due) manager.cancel(shown.id)
        }

        // The time of a reminder can be over because the phone has shown it, but
        // also because the phone has not called the app for it.
        val waiting = stillToCome(context)
        showDue(context, reminders.filter { it.remindAt > now() || it.isIn(waiting) }, waiting)
    }

    // Shows what has to be shown by now, and waits for the rest. What is there
    // already is shown again, because "tomorrow" can be "today" by now.
    fun showDue(context: Context) {
        val waiting = stillToCome(context)
        val shown = notifications(context).activeNotifications.map { it.id }
        showDue(context, reminders(context).filter { it.isIn(waiting) || it.id in shown }, waiting)
    }

    private fun showDue(context: Context, reminders: List<Task>, waiting: Map<Int, Long>) {
        val (over, later) = reminders.partition { it.remindAt <= now() }
        if (over.isNotEmpty() && isPhoneLate(context)) rememberDelay(context)
        // A phone that was off for a day can be too late.
        val due = over.filter { until(it) > now() }
        due.forEach { show(context, it, isNew = it.isIn(waiting)) }
        val midnight = midnightAfter(now())
        if (due.any { until(it) > midnight }) {
            val newDay = callTo(context, RemindersReceiver::class.java, ACTION_NEW_DAY)
            callAt(context, midnight, newDay)
        }

        val times = later.map {
            JSONObject().put("id", it.id).put("remindAt", timeFormat().format(Date(it.remindAt)))
        }
        texts(context).edit().putString(STILL_TO_COME, JSONArray(times).toString()).apply()
        wakeUpAt(context, later.minOfOrNull { it.remindAt })
    }

    // The tasks to remind you of, with a date for each reminder. One that repeats
    // is in the list again for its next dates, until one of those reminders is
    // still to come. So you get them all, even if you never open the app.
    private fun reminders(context: Context): List<Task> =
        Tasks.all(context)
            .filter { it.hasDate && !it.isDone }
            .flatMap { task ->
                val dates = mutableListOf(task)
                while (dates.last().remindAt <= now()) dates += dates.last().next() ?: break
                dates
            }
            .filterNot { it.isReminderSeen }

    // The first reminder of each task that the phone has not shown yet, by the
    // number of the task.
    private fun stillToCome(context: Context): Map<Int, Long> {
        val times = JSONArray(texts(context).getString(STILL_TO_COME, null) ?: "[]")
        return List(times.length()) { times.getJSONObject(it) }.associate {
            it.getInt("id") to timeFormat().parse(it.getString("remindAt"))!!.time
        }
    }

    private fun Task.isIn(waiting: Map<Int, Long>) =
        remindAt >= (waiting[id] ?: Long.MAX_VALUE)

    // There is no time zone in it, because 9:00 is 9:00 wherever you are.
    private fun timeFormat() = SimpleDateFormat("yyyy-MM-dd'T'HH:mm", Locale.US)

    // How long a notification stays: until the task is overdue, or until the end of
    // the day if it comes at that moment. After a snooze, it stays for a day.
    private fun until(task: Task): Long = when {
        task.isSnoozed -> task.remindAt + DateUtils.DAY_IN_MILLIS
        task.remindAt < task.deadline -> task.deadline
        else -> midnightAfter(task.deadline)
    }

    fun midnightAfter(time: Long): Long =
        Calendar.getInstance().run {
            timeInMillis = time
            set(get(Calendar.YEAR), get(Calendar.MONTH), get(Calendar.DATE) + 1, 0, 0, 0)
            set(Calendar.MILLISECOND, 0)
            timeInMillis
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
        val wakeUp = callTo(context, RemindersReceiver::class.java)
        val expected = texts(context).edit().remove(EXPECTED_AT)
        if (time == null) {
            alarms.cancel(wakeUp)
        } else if (!canBeExact(alarms)) {
            // This one can come an hour late, or later while the phone saves
            // battery.
            alarms.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, time, wakeUp)
        } else {
            if (needsAlarmClock(context)) {
                // Android never moves an alarm clock. While it is set, the phone
                // can show a small clock. A tap on that opens the app.
                val clock = AlarmManager.AlarmClockInfo(time, MainActivity.open(context))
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

    // For something that can wait until you look at the phone, because it doesn't
    // wake up the phone.
    fun callAt(context: Context, time: Long, call: PendingIntent) {
        val alarms = context.getSystemService(AlarmManager::class.java)
        if (canBeExact(alarms)) {
            alarms.setExact(AlarmManager.RTC, time, call)
        } else {
            alarms.set(AlarmManager.RTC, time, call)
        }
    }

    // The settings of Android 12 can forbid alarms to the minute.
    private fun canBeExact(alarms: AlarmManager): Boolean =
        Build.VERSION.SDK_INT < 31 || alarms.canScheduleExactAlarms()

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

    // The phone makes a sound only if the reminder is new.
    private fun show(context: Context, task: Task, isNew: Boolean) {
        val notification = if (Build.VERSION.SDK_INT >= 26) {
            Notification.Builder(context, CHANNEL).setTimeoutAfter(until(task) - now())
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(context)
                .setPriority(Notification.PRIORITY_HIGH)
                .setDefaults(Notification.DEFAULT_ALL)
        }
        notifications(context).notify(
            task.id,
            notification
                .setSmallIcon(R.drawable.ic_reminder)
                .setColor(context.getColor(R.color.app_violet))
                .setContentTitle(task.title)
                .setContentText(whenDue(context, task))
                .setWhen(task.remindAt)
                .setOnlyAlertOnce(!isNew)
                .setCategory(Notification.CATEGORY_REMINDER)
                .setContentIntent(MainActivity.open(context, ACTION_OPEN))
                .setAutoCancel(true)
                .addAction(button(context, "Done", ACTION_FINISH, task))
                .addAction(button(context, "Snooze 1 hour", ACTION_SNOOZE, task))
                .build(),
        )
    }

    // Since Android 7, a button in a notification has no icon.
    private fun button(context: Context, label: String, action: String, task: Task) =
        Notification.Action.Builder(
            null as Icon?,
            label,
            callTo(context, RemindersReceiver::class.java, action, task.id),
        ).build()

    // "Due tomorrow at 9:00 AM", or "Was due today" after a snooze for longer than
    // that.
    private fun whenDue(context: Context, task: Task): String {
        val isToday = DateUtils.isToday(task.noon)
        val due = when {
            !isToday && task.noon > now() -> "Due tomorrow"
            !isToday -> "Was due yesterday"
            task.remindAt > task.deadline -> "Was due today"
            else -> "Due today"
        }
        if (!task.hasTime) return due
        return "$due at ${DateFormat.getTimeFormat(context).format(Date(task.deadline))}"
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

    private fun texts(context: Context) =
        context.getSharedPreferences("reminders", Context.MODE_PRIVATE)

    private fun now() = System.currentTimeMillis()
}

// The phone calls this when it is time for the next reminder. It forgets that
// time when it is switched off, so it also calls this after it has started, when
// its clock is changed, and when the app may set alarms to the minute again.
//
// It is also called when you tap a button of a notification.
class RemindersReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) = when (intent.action) {
        Reminders.ACTION_FINISH -> Tasks.finish(context, intent.task)
        Reminders.ACTION_SNOOZE -> Tasks.snooze(context, intent.task)
        else -> Reminders.showDue(context)
    }
}
