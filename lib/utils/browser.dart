import 'package:flutter/services.dart';

// Opens a link in the browser of the phone. MainActivity.kt does the work.
abstract final class Browser {
  static const channel = MethodChannel('todos/browser');

  // Whether it opened. It doesn't on a phone without a browser, and on anything
  // that is not an Android phone.
  static Future<bool> open(Uri link) async {
    try {
      return await channel.invokeMethod<bool>('open', '$link') ?? false;
    } on Exception {
      return false;
    }
  }
}
