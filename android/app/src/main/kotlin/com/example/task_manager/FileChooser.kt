package com.example.task_manager

import android.app.Activity
import android.content.ActivityNotFoundException
import android.content.Intent
import android.net.Uri
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream
import java.io.File
import java.io.OutputStream
import kotlin.concurrent.thread

// Writes a text in a file outside the app, and reads one. You choose the file on
// a page of the phone, so the app needs no permission, and sees no other files.
class FileChooser(private val activity: Activity) {
    // Waits until you have chosen a file.
    private var answer: MethodChannel.Result? = null

    // The text to write. The phone can close the app to save memory while you
    // look for a place, so the text waits in a file too.
    private val waiting get() = File(activity.cacheDir, "backup.json")

    fun save(name: String, text: String, answer: MethodChannel.Result) {
        waiting.writeText(text)
        val question = Intent(Intent.ACTION_CREATE_DOCUMENT)
            .setType("application/json")
            .putExtra(Intent.EXTRA_TITLE, name)
        ask(question, SAVE, answer)
    }

    fun open(answer: MethodChannel.Result) {
        // Another app can have changed the type of a file that it has sent.
        ask(Intent(Intent.ACTION_OPEN_DOCUMENT).setType("*/*"), OPEN, answer)
    }

    private fun ask(question: Intent, code: Int, answer: MethodChannel.Result) {
        this.answer = answer
        try {
            activity.startActivityForResult(question.addCategory(Intent.CATEGORY_OPENABLE), code)
        } catch (_: ActivityNotFoundException) {
            reply(failed(code))
        }
    }

    // The file is null if you went back without choosing one.
    fun onChosen(code: Int, file: Uri?) {
        if (code != SAVE && code != OPEN) return
        if (file == null) return reply(null)
        // A file in Google Drive can take a while.
        thread {
            val result = try {
                if (code == SAVE) write(file) else read(file)
            } catch (_: Exception) {
                // The file belongs to another app, so anything can go wrong.
                failed(code)
            }
            activity.runOnUiThread { reply(result) }
        }
    }

    private fun reply(result: Any?) {
        answer?.success(result)
        answer = null
    }

    private fun failed(code: Int): Any = if (code == SAVE) false else ""

    private fun write(file: Uri): Boolean {
        emptied(file)!!.use { it.write(waiting.readBytes()) }
        waiting.delete()
        return true
    }

    // Without the "t", some apps leave the end of a longer text that was in the
    // file before. Others don't know that letter.
    private fun emptied(file: Uri): OutputStream? = try {
        activity.contentResolver.openOutputStream(file, "wt")
    } catch (_: Exception) {
        activity.contentResolver.openOutputStream(file, "w")
    }

    private fun read(file: Uri): String {
        val text = ByteArrayOutputStream()
        activity.contentResolver.openInputStream(file)!!.use { input ->
            val part = ByteArray(8192)
            while (true) {
                val size = input.read(part)
                if (size == -1) break
                text.write(part, 0, size)
                // It can be anything, such as a video.
                if (text.size() > LARGEST_BACKUP) return ""
            }
        }
        return String(text.toByteArray())
    }

    private companion object {
        const val SAVE = 3
        const val OPEN = 4
        const val LARGEST_BACKUP = 10_000_000
    }
}
