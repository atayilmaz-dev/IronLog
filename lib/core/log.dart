import 'package:flutter/foundation.dart';

/// Debug-only logging. Never pass user data (sets, notes) to this function.
void logDebug(String message) {
  if (kDebugMode) {
    debugPrint('[IronLog] $message');
  }
}
