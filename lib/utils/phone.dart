import 'package:flutter/services.dart';

// Everything the app asks the phone to do. MainActivity.kt does the work, so
// only Android phones answer. Anywhere else these calls do nothing.
abstract final class Phone {
  static const channel = MethodChannel('todos/phone');

  // Opens a link in the browser, and says whether that worked. It doesn't on a
  // phone without a browser.
  static Future<bool> openLink(Uri link) async =>
      await _ask<bool>('openLink', '$link') ?? false;

  // Keeps a text on the phone, so that it is still there when the app starts
  // again.
  static Future<void> write(String name, String text) =>
      _ask<void>('write', {'name': name, 'text': text});

  static Future<String?> read(String name) => _ask<String>('read', name);

  // Gives the phone the tasks to remind you of. The text is a list in JSON,
  // which Reminders.kt reads.
  static Future<void> setReminders(String reminders) =>
      _ask<void>('setReminders', reminders);

  // Whether the app may show notifications. Null if there are none here.
  static Future<bool?> canNotify() => _ask<bool>('canNotify');

  // Asks for permission to show notifications. A phone that doesn't ask that
  // any more can open its settings instead.
  static Future<void> turnOnNotifications({required bool orOpenSettings}) =>
      _ask<void>('turnOnNotifications', orOpenSettings);

  // Whether the app was started by a tap on a reminder.
  static Future<bool> wasOpenedByReminder() async =>
      await _ask<bool>('wasOpenedByReminder') ?? false;

  // Calls [onTap] when a reminder is tapped while the app is running.
  static void onReminderTap(void Function() onTap) =>
      channel.setMethodCallHandler((call) async {
        if (call.method == 'reminderTapped') onTap();
      });

  static Future<T?> _ask<T>(String method, [Object? arguments]) async {
    try {
      return await channel.invokeMethod<T>(method, arguments);
    } on Exception {
      return null;
    }
  }
}
