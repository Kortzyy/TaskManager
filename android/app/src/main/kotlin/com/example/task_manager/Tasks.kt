package com.example.task_manager

import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.text.format.DateUtils
import io.flutter.plugin.common.MethodChannel
import org.json.JSONArray
import org.json.JSONException

// All tasks that the app keeps on the phone. The widget and the reminders can
// change them while the app is closed, and that has to do the same as
// lib/providers/task_provider.dart.
object Tasks {
    // The same name as in that file.
    private const val NAME = "tasks"

    // The way to the app while it is running. It has a list of its own, so it has
    // to know when a task has changed here.
    var app: MethodChannel? = null

    fun all(context: Context): List<Task> {
        val text = context.savedTexts.getString(NAME, null) ?: return emptyList()
        val list = try {
            JSONArray(text)
        } catch (_: JSONException) {
            return emptyList()
        }
        return (0 until list.length()).mapNotNull {
            try {
                Task(list.getJSONObject(it))
            } catch (_: JSONException) {
                null
            }
        }
    }

    // Finishes a task, and adds the next one if it repeats. The reminder of that
    // one is still to come, or it would have taken the place of this task.
    fun finish(context: Context, id: Int) = change(context, id) { task, tasks, _ ->
        val next = task.next()?.asNew(tasks.maxOf { it.id } + 1)
        tasks.map { if (it == task) task.finished() else it } + listOfNotNull(next)
    }

    fun reopen(context: Context, id: Int) = change(context, id) { task, tasks, _ ->
        tasks.map { if (it == task) task.reopened() else it }
    }

    // Reminds you of a task again in one hour.
    fun snooze(context: Context, id: Int) = change(context, id) { task, tasks, now ->
        tasks.map { if (it == task) task.snoozed(now + DateUtils.HOUR_IN_MILLIS) else it }
    }

    // [change] makes a new list out of the task with this id and all tasks.
    private fun change(
        context: Context,
        id: Int,
        change: (task: Task, tasks: List<Task>, now: Long) -> List<Task>,
    ) {
        val now = System.currentTimeMillis()
        val tasks = all(context).map { it.atNow(now) }
        val task = tasks.find { it.id == id }
        if (task != null) {
            val text = change(task, tasks, now).joinToString(",", "[", "]")
            context.savedTexts.edit().putString(NAME, text).apply()
            app?.invokeMethod("tasksChanged", text)
        }
        refresh(context)
    }

    // Brings everything up to date that also works while the app is closed.
    fun refresh(context: Context) {
        Reminders.update(context)
        TodayWidget.update(context)
    }
}

// A tap or an alarm that calls a part of the app, also while the app is closed.
fun callTo(
    context: Context,
    receiver: Class<out BroadcastReceiver>,
    action: String? = null,
    task: Int = 0,
): PendingIntent = PendingIntent.getBroadcast(
    context,
    task,
    Intent(context, receiver).setAction(action).putExtra(TASK, task),
    PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
)

// Which task it is about.
val Intent.task: Int
    get() = getIntExtra(TASK, 0)

private const val TASK = "task"

// The texts that lib/utils/phone.dart reads and writes.
val Context.savedTexts: SharedPreferences
    get() = getSharedPreferences("texts", Context.MODE_PRIVATE)
