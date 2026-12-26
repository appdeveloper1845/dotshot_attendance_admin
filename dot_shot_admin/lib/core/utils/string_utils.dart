import '../constants/app_constants.dart';

/// Shared string and identifier utilities used across models and repositories.
class StringUtils {
  StringUtils._();

  /// Generates 1-2 uppercase initials from a full name.
  static String generateInitials(String name, {String fallback = 'DS'}) {
    final cleaned = name.trim();
    if (cleaned.isEmpty) return fallback;
    final parts = cleaned.split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return fallback;
    if (parts.length == 1) {
      final single = parts[0];
      return single.substring(0, single.length >= 2 ? 2 : 1).toUpperCase();
    }
    return (parts.first[0] + parts.last[0]).toUpperCase();
  }

  /// Checks whether any provided raw identifiers/names belong to excluded test accounts.
  static bool isExcludedEmployee({
    String? uid,
    String? employeeId,
    String? docId,
    String? name,
  }) {
    if (AppConstants.isExcludedEmployeeId(uid)) return true;
    if (AppConstants.isExcludedEmployeeId(employeeId)) return true;
    if (AppConstants.isExcludedEmployeeId(docId)) return true;
    if (AppConstants.isExcludedEmployeeName(name)) return true;

    final upperDoc = docId?.trim().toUpperCase() ?? '';
    if (upperDoc.isNotEmpty) {
      for (final excluded in AppConstants.excludedEmployeeIds) {
        if (upperDoc.startsWith('${excluded}_') || upperDoc == excluded) {
          return true;
        }
      }
    }
    return false;
  }

  /// Sanitizes a Firestore document ID component.
  static String sanitizeDocId(String raw) {
    return raw.trim().replaceAll('/', '_').replaceAll(':', '_');
  }
}
