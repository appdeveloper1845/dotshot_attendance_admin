import 'package:flutter/foundation.dart';

/// Structured, debug-only logger that prevents sensitive values (tokens, emails,
/// private keys, passwords) from leaking into release logs.
class LoggerService {
  const LoggerService();

  static const LoggerService instance = LoggerService();

  static void debug(String tag, String message) {
    if (kDebugMode) {
      debugPrint('[$tag] $message');
    }
  }

  static void info(String tag, String message) {
    if (kDebugMode) {
      debugPrint('[$tag][INFO] $message');
    }
  }

  static void warn(String tag, String message, [Object? error]) {
    if (kDebugMode) {
      final suffix = error != null ? ' | $error' : '';
      debugPrint('[$tag][WARN] $message$suffix');
    }
  }

  static void error(String tag, String message, [Object? error]) {
    if (kDebugMode) {
      final suffix = error != null ? ' | $error' : '';
      debugPrint('[$tag][ERROR] $message$suffix');
    }
  }

  /// Redact identifiers/tokens for safe diagnostic logging.
  static String redact(String? value, {int visiblePrefix = 4}) {
    if (value == null || value.isEmpty) return '<empty>';
    if (value.length <= visiblePrefix) return '***';
    return '${value.substring(0, visiblePrefix)}***';
  }
}
