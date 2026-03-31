import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../services/haptic_service.dart';

final hapticEnabledProvider =
    StateNotifierProvider<HapticPreferenceNotifier, bool>((ref) {
  return HapticPreferenceNotifier();
});

class HapticPreferenceNotifier extends StateNotifier<bool> {
  static const String _hapticKey = 'app.haptic_enabled';

  HapticPreferenceNotifier() : super(true) {
    HapticService.setEnabled(true);
    _loadPreference();
  }

  Future<void> _loadPreference() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getBool(_hapticKey);
    if (saved == null) {
      HapticService.setEnabled(state);
      return;
    }

    state = saved;
    HapticService.setEnabled(saved);
  }

  Future<void> setEnabled(bool enabled) async {
    state = enabled;
    HapticService.setEnabled(enabled);

    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_hapticKey, enabled);
  }

  Future<void> toggle() async {
    await setEnabled(!state);
  }
}
