import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../services/haptic_service.dart';

final themeProvider = StateNotifierProvider<ThemeNotifier, ThemeMode>((ref) {
  return ThemeNotifier();
});

class ThemeNotifier extends StateNotifier<ThemeMode> {
  static const String _themeKey = 'app.theme_mode';

  ThemeNotifier() : super(ThemeMode.light) {
    _loadThemeMode();
  }

  Future<void> _loadThemeMode() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString(_themeKey);

    if (saved == null) return;
    if (saved == 'dark') {
      state = ThemeMode.dark;
      return;
    }
    if (saved == 'light') {
      state = ThemeMode.light;
      return;
    }
    state = ThemeMode.system;
  }

  Future<void> _persistThemeMode(ThemeMode mode) async {
    final prefs = await SharedPreferences.getInstance();
    final value = switch (mode) {
      ThemeMode.dark => 'dark',
      ThemeMode.light => 'light',
      ThemeMode.system => 'system',
    };
    await prefs.setString(_themeKey, value);
  }

  void toggleTheme() {
    state = state == ThemeMode.light ? ThemeMode.dark : ThemeMode.light;
    unawaited(_persistThemeMode(state));
    unawaited(HapticService.selection());
  }

  void setLight() {
    state = ThemeMode.light;
    unawaited(_persistThemeMode(state));
  }

  void setDark() {
    state = ThemeMode.dark;
    unawaited(_persistThemeMode(state));
  }

  bool get isDark => state == ThemeMode.dark;
}
