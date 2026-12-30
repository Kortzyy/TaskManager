import 'package:flutter/services.dart';

// Every vibration in the app. The same kind of action always feels the same,
// and the more often something happens, the lighter it is.
//
// The phone's own touch feedback setting decides whether they are felt, and
// they need no extra permission.
abstract final class Haptics {
  static const _shortestGap = Duration(milliseconds: 45);
  static DateTime _lastTick = DateTime(0);

  // Passing one step of something: a tab, a day, a quarter of an hour.
  static void tick() {
    if (_isTooSoon()) return;
    HapticFeedback.selectionClick();
  }

  // A key goes down, or a drag has come far enough to let go.
  static void press() => HapticFeedback.lightImpact();

  // A task is finished or saved, a backup is saved or restored, or the update
  // check has an answer.
  static void success() => HapticFeedback.successNotification();

  // A task is deleted.
  static void remove() => HapticFeedback.mediumImpact();

  // Something is missing or has failed.
  static void error() => HapticFeedback.errorNotification();

  // Ticks that follow each other too closely turn into a buzz.
  static bool _isTooSoon() {
    final now = DateTime.now();
    if (now.difference(_lastTick) < _shortestGap) return true;
    _lastTick = now;
    return false;
  }
}
