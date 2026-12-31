package com.example.task_manager

import android.app.AlarmManager
import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.content.BroadcastReceiver
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.graphics.Paint
import android.text.format.DateFormat
import android.text.format.DateUtils
import android.view.View
import android.widget.RemoteViews
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

// The widget for the home screen, with the tasks of today and the ones that are
// overdue. A tap on a circle finishes its task without opening the app.
//
// The phone calls this when you add a widget, when you give it another size, and
// when the clock is changed. After that, the widget is drawn again.
class TodayWidget : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val id = intent.getIntExtra(TASK, 0)
        when (intent.action) {
            ACTION_FINISH -> {
                justFinished += id
                Tasks.finish(context, id)
            }

            ACTION_REOPEN -> Tasks.reopen(context, id)

            else -> {
                justFinished.clear()
                update(context)
            }
        }
    }

    // The colors of the app, from lib/theme/app_colors.dart. The app has a light
    // mode of its own, so the one of the phone doesn't matter.
    private enum class Look(
        val card: Int,
        val openTask: Int,
        val text: Int,
        val mutedText: Int,
        val redText: Int,
    ) {
        DARK(
            card = R.drawable.widget_dark,
            openTask = R.drawable.widget_open_dark,
            text = 0xFFFFFFFF.toInt(),
            mutedText = 0xA8FFFFFF.toInt(),
            redText = 0xFFFF8A8A.toInt(),
        ),
        LIGHT(
            card = R.drawable.widget_light,
            openTask = R.drawable.widget_open_light,
            text = 0xFF17162E.toInt(),
            mutedText = 0xAD17162E.toInt(),
            redText = 0xFFB4232F.toInt(),
        ),
    }

    companion object {
        // Opens the app with the page for a new task.
        const val ACTION_ADD = "com.example.task_manager.ADD_TASK"

        private const val ACTION_FINISH = "com.example.task_manager.FINISH"
        private const val ACTION_REOPEN = "com.example.task_manager.REOPEN"
        private const val TASK = "task"

        // These are in dp, for the normal size of text. A widget that doesn't say
        // how high it is gets the height from today_widget.xml.
        private const val HEIGHT = 180
        private const val HEADER = 48
        private const val NOTE = 18

        // A finished task keeps its place for a moment. So a second tap brings it
        // back, and doesn't finish the task that would have moved up.
        private val justFinished = mutableSetOf<Int>()
        private const val MOMENT = 5 * DateUtils.SECOND_IN_MILLIS

        // Draws the widget again, everywhere that you have put it.
        fun update(context: Context) {
            // There is no manager on a phone that can't have widgets.
            val manager = AppWidgetManager.getInstance(context) ?: return
            val widgets = manager.getAppWidgetIds(ComponentName(context, TodayWidget::class.java))
            val now = System.currentTimeMillis()
            val tasks = Tasks.all(context).filter { it.hasDate }.map { it.atNow(now) }
            for (widget in widgets) {
                val size = manager.getAppWidgetOptions(widget)
                fun drawWith(height: String) =
                    draw(context, tasks, now, size.getInt(height, HEIGHT))
                val views = RemoteViews(
                    // While the phone lies on its side, the widget is less high.
                    drawWith(AppWidgetManager.OPTION_APPWIDGET_MIN_HEIGHT),
                    drawWith(AppWidgetManager.OPTION_APPWIDGET_MAX_HEIGHT),
                )
                manager.updateAppWidget(widget, views)
            }
            drawAgainAt(context, nextChange(tasks, now).takeIf { widgets.isNotEmpty() })
        }

        private fun draw(context: Context, tasks: List<Task>, now: Long, height: Int): RemoteViews {
            val isLight = context.savedTexts.getString("look", null) == "light"
            val look = if (isLight) Look.LIGHT else Look.DARK
            val (today, others) = tasks.partition { DateUtils.isToday(it.noon) }
            fun isOver(task: Task) = task.isDone && task.id !in justFinished
            val missed = others.filter { it.noon < now && !isOver(it) }
            // The same order as in the app, with the finished tasks at the end.
            val shown = (missed + today).sortedWith(
                compareBy(::isOver, { !it.isPinned }, { it.deadline }, { it.id }),
            )

            val views = RemoteViews(context.packageName, R.layout.widget)
            views.setInt(android.R.id.background, "setBackgroundResource", look.card)
            views.setOnClickPendingIntent(android.R.id.background, MainActivity.open(context))
            views.setOnClickPendingIntent(R.id.add, MainActivity.open(context, ACTION_ADD))
            views.setTextColor(R.id.title, look.text)
            views.setTextColor(R.id.subtitle, look.mutedText)
            views.setTextColor(R.id.note, look.mutedText)

            val progress = "${today.count { it.isDone }} of ${today.size} done"
            val date = dateFormat("EEE, MMM d").format(Date(now))
            views.setTextViewText(
                R.id.subtitle,
                if (today.isEmpty()) date else "$date  ·  $progress",
            )

            val room = roomFor(shown.size, context, height)
            views.removeAllViews(R.id.tasks)
            for (task in shown.take(room)) views.addView(R.id.tasks, row(context, task, look, now))
            views.setTextViewText(
                R.id.note,
                when {
                    shown.isEmpty() -> "Nothing due today"
                    shown.size > room -> "+${shown.size - room} more"
                    else -> ""
                },
            )
            return views
        }

        // How many of the tasks have room on the widget. If there are more, a note
        // says how many, and it needs some room as well.
        private fun roomFor(tasks: Int, context: Context, height: Int): Int {
            val resources = context.resources
            fun dp(size: Int) = resources.getDimension(size) / resources.displayMetrics.density
            val textSize = resources.configuration.fontScale
            val free = height - 2 * dp(R.dimen.widget_padding) - HEADER * maxOf(textSize, 1f)
            val fitting = (free / dp(R.dimen.widget_task)).toInt()
            if (tasks <= fitting) return tasks
            return ((free - NOTE * textSize) / dp(R.dimen.widget_task)).toInt().coerceAtLeast(1)
        }

        private fun row(context: Context, task: Task, look: Look, now: Long): RemoteViews {
            val views = RemoteViews(context.packageName, R.layout.widget_task)
            val action = if (task.isDone) ACTION_REOPEN else ACTION_FINISH
            views.setImageViewResource(
                R.id.check,
                if (task.isDone) R.drawable.widget_done else look.openTask,
            )
            views.setContentDescription(
                R.id.check,
                "Mark \"${task.title}\" as ${if (task.isDone) "not done" else "done"}",
            )
            views.setOnClickPendingIntent(R.id.check, callThis(context, action, task.id))

            views.setTextViewText(R.id.title, task.title)
            views.setTextColor(R.id.title, if (task.isDone) look.mutedText else look.text)
            if (task.isDone) {
                views.setInt(
                    R.id.title,
                    "setPaintFlags",
                    Paint.STRIKE_THRU_TEXT_FLAG or Paint.ANTI_ALIAS_FLAG,
                )
            }
            views.setTextViewText(R.id.due, dueLabel(context, task))
            val isOverdue = !task.isDone && task.deadline <= now
            views.setTextColor(R.id.due, if (isOverdue) look.redText else look.mutedText)
            return views
        }

        // "9:00 AM" for a task of today, and "Yesterday" or "Dec 25" for one that
        // is overdue.
        private fun dueLabel(context: Context, task: Task): String = when {
            !DateUtils.isToday(task.noon) ->
                if (DateUtils.isToday(task.noon + DateUtils.DAY_IN_MILLIS)) {
                    "Yesterday"
                } else {
                    dateFormat("MMM d").format(Date(task.noon))
                }

            task.hasTime -> DateFormat.getTimeFormat(context).format(Date(task.deadline))

            else -> ""
        }

        // The whole app is in English, so the names of the days are too.
        private fun dateFormat(pattern: String) = SimpleDateFormat(pattern, Locale.US)

        // When what the widget shows is no longer true: a new day begins, a task
        // becomes overdue, or the next one takes the place of one that you missed.
        private fun nextChange(tasks: List<Task>, now: Long): Long {
            if (justFinished.isNotEmpty()) return now + MOMENT
            return tasks.filterNot { it.isDone }
                .flatMap { listOfNotNull(it.deadline, it.next()?.dueSoonAt) }
                .plus(Reminders.midnightAfter(now))
                .filter { it > now }
                .min()
        }

        private fun drawAgainAt(context: Context, time: Long?) {
            val alarms = context.getSystemService(AlarmManager::class.java)
            val again = callThis(context)
            when {
                time == null -> alarms.cancel(again)
                // This doesn't wake up the phone. It can wait until you look at it.
                Reminders.canBeExact(alarms) -> alarms.setExact(AlarmManager.RTC, time, again)
                else -> alarms.set(AlarmManager.RTC, time, again)
            }
        }

        private fun callThis(context: Context, action: String? = null, task: Int = 0) =
            PendingIntent.getBroadcast(
                context,
                task,
                Intent(context, TodayWidget::class.java).setAction(action).putExtra(TASK, task),
                PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
            )
    }
}
