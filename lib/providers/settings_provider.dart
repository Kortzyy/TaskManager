import 'package:material_ui/material_ui.dart';

import '../utils/phone.dart';

// SettingsProvider holds what you choose on the More tab.
class SettingsProvider extends ChangeNotifier {
  SettingsProvider({bool isLight = false}) : _isLight = isLight;

  static Future<SettingsProvider> load() async =>
      SettingsProvider(isLight: await Phone.read(_name) == _light);

  // The name under which the phone keeps the look of the app.
  static const _name = 'look';
  static const _light = 'light';

  bool _isLight;

  bool get isLight => _isLight;

  void setLight(bool isLight) {
    _isLight = isLight;
    notifyListeners();
    Phone.write(_name, isLight ? _light : 'dark');
    Phone.refresh();
  }
}
