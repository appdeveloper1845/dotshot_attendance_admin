import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// GetX controller managing application dark/light theme mode with local persistence.
class ThemeController extends GetxController {
  static const String _prefKey = 'app_theme_mode';

  final Rx<ThemeMode> _themeMode = ThemeMode.dark.obs;
  final SharedPreferences? _prefsOverride;

  ThemeController({SharedPreferences? prefs}) : _prefsOverride = prefs;

  static ThemeController get to => Get.find<ThemeController>();

  ThemeMode get themeMode => _themeMode.value;
  Rx<ThemeMode> get themeModeRx => _themeMode;
  bool get isDark => _themeMode.value == ThemeMode.dark;

  @override
  void onInit() {
    super.onInit();
    _loadFromPrefs();
  }

  Future<void> _loadFromPrefs() async {
    try {
      final prefs = _prefsOverride ?? await SharedPreferences.getInstance();
      final savedTheme = prefs.getString(_prefKey);
      if (savedTheme != null) {
        _themeMode.value = savedTheme == 'light' ? ThemeMode.light : ThemeMode.dark;
      }
    } catch (_) {
      // Keep default dark mode if preferences cannot be read.
    }
  }

  Future<void> toggleTheme() async {
    final next = _themeMode.value == ThemeMode.dark ? ThemeMode.light : ThemeMode.dark;
    await setThemeMode(next);
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    if (_themeMode.value == mode) return;
    _themeMode.value = mode;
    try {
      final prefs = _prefsOverride ?? await SharedPreferences.getInstance();
      await prefs.setString(_prefKey, mode == ThemeMode.light ? 'light' : 'dark');
    } catch (_) {
      // Ignore persistence write failures; in-memory theme stays updated.
    }
  }
}
