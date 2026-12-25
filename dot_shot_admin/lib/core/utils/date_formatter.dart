import 'package:intl/intl.dart';

class DateFormatter {
  DateFormatter._();

  /// Formats DateTime into 'D MMM YYYY' format without zero-padding day (e.g. '17 Oct 2026' or '1 Oct 2026').
  static String formatFullDate(DateTime date) {
    return DateFormat('d MMM yyyy').format(date);
  }

  static String formatMonthYear(DateTime date) {
    return DateFormat('MMMM yyyy').format(date);
  }

  static String formatTime(DateTime date) {
    return DateFormat('hh:mm a').format(date);
  }

  static String formatShortDate(DateTime date) {
    return DateFormat('d MMM').format(date);
  }

  /// Formats date string (e.g. '2026-10-17' or ISO) into 'D MMM YYYY' (e.g. '17 Oct 2026' or '1 Oct 2026').
  static String formatDateString(String dateStr) {
    final trimmed = dateStr.trim();
    if (trimmed.isEmpty) return '';
    try {
      final parts = trimmed.split('-');
      if (parts.length == 3 && parts[0].length == 4) {
        final year = int.parse(parts[0]);
        final month = int.parse(parts[1]);
        final day = int.parse(parts[2]);
        return formatFullDate(DateTime(year, month, day));
      }
      final parsed = DateTime.tryParse(trimmed);
      if (parsed != null) {
        return formatFullDate(parsed);
      }
    } catch (_) {}
    return dateStr;
  }

  /// Formats multiple dates or range in D MMM YYYY: '17 Oct 2026' or '17 Oct 2026 - 19 Oct 2026'
  static String formatDatesList(List<String> dates, {bool useRange = false}) {
    if (dates.isEmpty) return '';
    final formatted = dates.map(formatDateString).where((s) => s.isNotEmpty).toList();
    if (formatted.length == 1) return formatted.first;
    if (useRange) {
      final sorted = List<String>.from(dates)..sort();
      return '${formatDateString(sorted.first)} - ${formatDateString(sorted.last)}';
    }
    return formatted.join(', ');
  }
}
