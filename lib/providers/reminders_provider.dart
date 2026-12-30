import 'package:material_ui/material_ui.dart';

import '../utils/phone.dart';

// What can keep the reminders from coming, with the worst one first.
enum ReminderProblem {
  isOff,

  // The phone has stopped the app, or can do that when you close it. Then its
  // reminders are gone.
  wasStopped,
  canGetLost,

  // The phone can hold them back to save its battery.
  canBeHeldBack,
}

// RemindersProvider knows if the reminders can come while the app is closed.
class RemindersProvider extends ChangeNotifier {
  ReminderProblem? _problem;
  String? _maker;

  // Null while this is not known, and when nothing is wrong.
  ReminderProblem? get problem => _problem;

  // The maker of the phone, such as "realme".
  String? get maker => _maker;

  // Whether reminders get lost until you change something in the settings.
  bool get areBlocked =>
      _problem == ReminderProblem.wasStopped ||
      _problem == ReminderProblem.canGetLost;

  // The answers change while the app is away: in the settings, or because the
  // phone has stopped it.
  Future<void> check() async {
    final problem = await _find();
    _maker ??= await Phone.maker();
    if (problem == _problem) return;
    _problem = problem;
    // The app can be gone by now.
    if (hasListeners) notifyListeners();
  }

  static Future<ReminderProblem?> _find() async {
    final canNotify = await Phone.canNotify();
    if (canNotify == null) return null;
    if (!canNotify) return ReminderProblem.isOff;
    if (await Phone.wasStopped() ?? false) return ReminderProblem.wasStopped;
    if (await Phone.canGetLost() ?? false) return ReminderProblem.canGetLost;
    if (await Phone.canBeHeldBack() ?? false) {
      return ReminderProblem.canBeHeldBack;
    }
    return null;
  }
}
