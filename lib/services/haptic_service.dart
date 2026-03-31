import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

class HapticService {
  static bool _enabled = true;

  static bool get isEnabled => _enabled;

  static void setEnabled(bool enabled) {
    _enabled = enabled;
  }

  static Future<void> selection() async {
    if (!_enabled) return;
    try {
      await HapticFeedback.selectionClick();
    } catch (_) {}
  }

  static Future<void> light() async {
    if (!_enabled) return;
    try {
      await HapticFeedback.lightImpact();
    } catch (_) {}
  }

  static Future<void> medium() async {
    if (!_enabled) return;
    try {
      await HapticFeedback.mediumImpact();
    } catch (_) {}
  }

  static Future<void> heavy() async {
    if (!_enabled) return;
    try {
      await HapticFeedback.heavyImpact();
    } catch (_) {}
  }

  static Future<void> offlineAlert() async {
    if (!_enabled || kIsWeb) return;

    try {
      if (defaultTargetPlatform == TargetPlatform.iOS) {
        await HapticFeedback.selectionClick();
        await Future<void>.delayed(const Duration(milliseconds: 80));
        await HapticFeedback.selectionClick();
        return;
      }

      if (defaultTargetPlatform == TargetPlatform.android) {
        await HapticFeedback.selectionClick();
        return;
      }

      await HapticFeedback.selectionClick();
    } catch (_) {}
  }
}
