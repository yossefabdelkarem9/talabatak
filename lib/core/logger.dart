import 'dart:developer' as dev;

import 'package:flutter/foundation.dart';

/// Debug-only logging. [onError] forwards errors to crash reporting when live.
abstract final class Log {
  static void Function(Object error, StackTrace? stack, String message)? onError;

  static void info(String message) {
    if (kDebugMode) dev.log(message, name: 'Talabatak');
  }

  static void error(String message, [Object? error, StackTrace? stack]) {
    if (kDebugMode) dev.log(message, name: 'Talabatak', error: error, stackTrace: stack, level: 1000);
    if (error != null) onError?.call(error, stack, message);
  }
}
