package com.example.task_manager

import android.content.Context
import org.json.JSONArray
import org.json.JSONException
import org.json.JSONObject
import java.util.Calendar
import java.util.GregorianCalendar

// A task that the app keeps on the phone, for when the app is closed. What this
// says about a task has to be the same as in lib/models/task.dart.
class Task(private val json: JSONObject) {
    val id = json.getInt("id")

    // In old versions, a title could have more than one line.
    val title = json.getString("title").lineSequence().first()
    val isDone = json.optBoolean("done")
    val isReminderSeen = json.optBoolean("seen")

    // The year, the month, and the day.
    private val date = numbers("date", 3)

    // The hour and the minute.
    private val time = numbers("time", 2)

    val hasDate = date != null
    val hasTime = time != null

    // From here on, everything needs a date.

    // The moment the task becomes overdue. A task without a time is due by the
    // end of its day.
    val deadline: Long
        get() = if (time == null) moment(24, 0) else moment(time[0], time[1])

    // The moment of the reminder. Without a time, that is in the morning.
    val remindAt: Long
        get() {
            val daysBefore = if (json.optBoolean("onDay")) 0 else 1
            return moment(time?.get(0) ?: 9, time?.get(1) ?: 0, daysBefore)
        }

    // The same task on its next date. Null if it doesn't repeat.
    fun next(): Task? {
        val (year, month, day) = date!!
        val monthDay = json.optInt("monthDay", day)
        val repeat = json.optString("repeat")
        val next = when (repeat) {
            "daily" -> GregorianCalendar(year, month - 1, day + 1)
            "weekly" -> GregorianCalendar(year, month - 1, day + 7)
            "monthly" -> GregorianCalendar(year, month, 1).apply {
                set(Calendar.DATE, minOf(monthDay, getActualMaximum(Calendar.DATE)))
            }
            else -> return null
        }
        val nextDay = next.get(Calendar.DATE)
        val nextDate = listOf(next.get(Calendar.YEAR), next.get(Calendar.MONTH) + 1, nextDay)
        val changed = JSONObject(json.toString()).put("date", JSONArray(nextDate))
        listOf("monthDay", "onDay", "seen").forEach(changed::remove)
        if (repeat == "daily") changed.put("onDay", true)
        if (repeat == "monthly" && monthDay != nextDay) changed.put("monthDay", monthDay)
        return Task(changed)
    }

    // There is no time zone in it, because 9:00 is 9:00 wherever you are.
    private fun moment(hour: Int, minute: Int, daysBefore: Int = 0): Long {
        val (year, month, day) = date!!
        return GregorianCalendar(year, month - 1, day - daysBefore, hour, minute).timeInMillis
    }

    private fun numbers(name: String, count: Int): List<Int>? {
        val list = json.optJSONArray(name) ?: return null
        return if (list.length() == count) List(count) { list.getInt(it) } else null
    }

    companion object {
        fun all(context: Context): List<Task> {
            // The same name as in lib/providers/task_provider.dart.
            val text = texts(context).getString("tasks", null) ?: return emptyList()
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

        // The texts that the app keeps on the phone.
        fun texts(context: Context) =
            context.getSharedPreferences("texts", Context.MODE_PRIVATE)
    }
}
