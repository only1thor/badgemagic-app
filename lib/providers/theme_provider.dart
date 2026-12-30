import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Holds whether the app is light, dark or follows the system.
class ThemeProvider extends ChangeNotifier {
  static const String _key = 'theme_mode';

  ThemeMode _mode;

  ThemeProvider([this._mode = ThemeMode.system]);

  static Future<ThemeProvider> load() async {
    final prefs = await SharedPreferences.getInstance();
    return ThemeProvider(ThemeMode.values.asNameMap()[prefs.getString(_key)] ??
        ThemeMode.system);
  }

  ThemeMode get mode => _mode;

  Future<void> setMode(ThemeMode mode) async {
    if (mode == _mode) return;
    _mode = mode;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, mode.name);
  }
}
