import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:shared_preferences/shared_preferences.dart';

class ThemeCubit extends Cubit<ThemeMode> {
  ThemeCubit({ThemeMode initialMode = ThemeMode.light}) : super(initialMode);

  static const String _prefKey = 'mride_theme_mode';

  Future<void> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getString(_prefKey);
      if (saved == 'dark' && !isClosed) {
        emit(ThemeMode.dark);
      } else if (saved == 'light' && !isClosed) {
        emit(ThemeMode.light);
      }
    } catch (_) {
      // Keep current mode if preferences are unavailable.
    }
  }

  Future<void> setDarkMode(bool enabled) async {
    final next = enabled ? ThemeMode.dark : ThemeMode.light;
    if (!isClosed) {
      emit(next);
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_prefKey, enabled ? 'dark' : 'light');
    } catch (_) {}
  }

  Future<void> toggle() => setDarkMode(state != ThemeMode.dark);
}
