import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

// Everything the app asks the phone to do. MainActivity.kt does the work, so
// only Android phones answer. Anywhere else these calls do nothing.
abstract final class Phone {
  static const channel = MethodChannel('todos/phone');

  static bool get isAndroid =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  // Opens a link in the browser, and says whether that worked. It doesn't on a
  // phone without a browser.
  static Future<bool> openLink(Uri link) async =>
      await _ask<bool>('openLink', '$link') ?? false;

  // The APK that the app was installed from. Null if there is none here.
  static Future<String?> installedApk() => _ask<String>('installedApk');

  // Where the files of an update can be. The phone empties this folder after it
  // has installed the update.
  static Future<String?> updateFolder() => _ask<String>('updateFolder');

  // Lets the phone ask if it may install an APK from that folder. Says whether
  // the phone can do that.
  static Future<bool> install(String apk) async =>
      await _ask<bool>('install', apk) ?? false;

  // Keeps a text on the phone, so that it is still there when the app starts
  // again.
  static Future<void> write(String name, String text) =>
      _ask<void>('write', {'name': name, 'text': text});

  static Future<String?> read(String name) => _ask<String>('read', name);

  // Lets you choose where to keep a file outside the app, and writes a text in
  // it. Says whether that worked. Null if you went back without choosing.
  static Future<bool?> saveFile(String name, String text) =>
      _ask<bool>('saveFile', {'name': name, 'text': text});

  // Lets you choose a file, and reads it. Null if you went back without
  // choosing, and empty if the phone can't read it as a text.
  static Future<String?> openFile() => _ask<String>('openFile');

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

  // Whether the phone may hold back the reminders of a closed app to save its
  // battery. Null if there are none here.
  static Future<bool?> canBeHeldBack() => _ask<bool>('canBeHeldBack');

  // Asks to let the reminders through while the phone saves its battery.
  static Future<void> askToRunInBackground() =>
      _ask<void>('askToRunInBackground');

  // Whether the phone may stop an app that you swipe away, because a switch in
  // its settings doesn't let the app start by itself. Then the reminders of the
  // app are gone.
  static Future<bool?> canGetLost() => _ask<bool>('canGetLost');

  // Whether the phone has done that since the app was open the last time. Only
  // Android 15 and newer can tell.
  static Future<bool?> wasStopped() => _ask<bool>('wasStopped');

  // The maker of the phone in small letters, because that switch has another
  // name and place on every brand.
  static Future<String?> maker() => _ask<String>('maker');

  // Opens the page of this app in the settings, where that switch is.
  static Future<void> openAppSettings() => _ask<void>('openAppSettings');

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
