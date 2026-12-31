package com.example.task_manager

import org.json.JSONArray
import org.json.JSONObject
import java.util.Calendar
import java.util.GregorianCalendar

// A task that the app keeps on the phone, for when the app is closed. What this
// says about a task has to be the same as in lib/models/task.dart.
class Task(private val json: JSONObject) {
    val id = json.getInt("id")

    // In old versions, a title could have more than one line.
    val title = json.getString("title").lineSequence().first()
    val isPinned = json.optBoolean("pinned")
    val isDone = json.optBoolean("done")
    val isReminderSeen = json.optBoolean("seen")
    private val repeat = json.optString("repeat")

    // The year, the month, and the day.
    private val date = numbers("date", 3)

    // The hour and the minute.
    private val time = numbers("time", 2)

    // All five of them, for when to remind you again.
    private val snooze = numbers("snooze", 5)

    val hasDate = date != null
    val hasTime = time != null
    val isSnoozed = snooze != null

    // From here on, everything needs a date.

    // The moment the task becomes overdue. A task without a time is due by the
    // end of its day.
    val deadline: Long
        get() = if (time == null) moment(24, 0) else moment(time[0], time[1])

    // The middle of its day.
    val noon: Long
        get() = moment(12, 0)

    // One day before the task is due. Without a time, that is in the morning of
    // the day before.
    val dueSoonAt: Long
        get() = momentBefore(days = 1)

    // The moment of the reminder.
    val remindAt: Long
        get() = when {
            snooze != null -> {
                val (year, month, day, hour, minute) = snooze
                GregorianCalendar(year, month - 1, day, hour, minute).timeInMillis
            }

            json.optBoolean("onDay") -> momentBefore(days = 0)
            else -> dueSoonAt
        }

    private fun momentBefore(days: Int) = moment(time?.get(0) ?: 9, time?.get(1) ?: 0, days)

    // There is no time zone in it, because 9:00 is 9:00 wherever you are.
    private fun moment(hour: Int, minute: Int, daysBefore: Int = 0): Long {
        val (year, month, day) = date!!
        return GregorianCalendar(year, month - 1, day - daysBefore, hour, minute).timeInMillis
    }

    // The same task on its next date. Null if it doesn't repeat.
    fun next(): Task? {
        val (year, month, day) = date ?: return null
        val monthDay = json.optInt("monthDay", day)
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
        return copy(
            "date" to JSONArray(nextDate),
            "monthDay" to monthDay.takeIf { repeat == "monthly" && it != nextDay },
            "onDay" to (repeat == "daily"),
            "seen" to false,
            "snooze" to null,
        )
    }

    // The task that counts by now. When you have missed one that repeats, the
    // next one takes its place as soon as that is due within a day. On the day
    // itself, you can still finish it. After a snooze you can do that until the
    // next one reminds you.
    fun atNow(now: Long): Task {
        var task = this
        while (!isDone && hasDate && task.moment(24, 0) <= now) {
            val next = task.next() ?: break
            if ((if (task.isSnoozed) next.remindAt else next.dueSoonAt) > now) break
            task = next
        }
        return task
    }

    // A finished task no longer repeats, because the next one does.
    fun finished() = copy("done" to true, "repeat" to null, "monthDay" to null, "snooze" to null)

    fun reopened() = copy("done" to false)

    // Reminds you again at that moment. If the next one reminds you before that,
    // it takes the place of this one.
    fun snoozed(until: Long): Task {
        val moment = Calendar.getInstance()
        moment.timeInMillis = minOf(until, next()?.remindAt ?: until)
        val numbers = listOf(
            moment.get(Calendar.YEAR),
            moment.get(Calendar.MONTH) + 1,
            moment.get(Calendar.DATE),
            moment.get(Calendar.HOUR_OF_DAY),
            moment.get(Calendar.MINUTE),
        )
        return copy("snooze" to JSONArray(numbers), "seen" to false)
    }

    // The same as a new task, which the app saves with _justSaved in
    // lib/providers/task_provider.dart.
    fun asNew(id: Int, now: Long): Task {
        val task = copy("id" to id, "pinned" to false).atNow(now)
        val saved = task.copy("onDay" to (task.repeat == "daily" || task.dueSoonAt <= now))
        return saved.copy("seen" to (saved.remindAt <= now))
    }

    // The app doesn't write down what is false or what isn't there.
    private fun copy(vararg changes: Pair<String, Any?>): Task {
        val copy = JSONObject(json.toString())
        for ((name, value) in changes) copy.put(name, value.takeIf { it != false })
        return Task(copy)
    }

    private fun numbers(name: String, count: Int): List<Int>? {
        val list = json.optJSONArray(name) ?: return null
        return if (list.length() == count) List(count) { list.getInt(it) } else null
    }

    // As the app keeps it.
    override fun toString() = json.toString()
}
