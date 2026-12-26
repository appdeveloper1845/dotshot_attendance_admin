import '../constants/app_constants.dart';

/// Pure, timezone-safe attendance calculation utility (zero Flutter/Firebase deps).
///
/// All duration calculations compare **UTC instants** so device local timezone
/// or shifted IST wall-clock values never inflate or deflate working hours.
class AttendanceCalculator {
  AttendanceCalculator._();

  /// Existing approved classification thresholds preserved from codebase:
  /// - `>= 300` min (5h): `FULL DAY`
  /// - `>= 60` min (1h): `HALF DAY`
  /// - `< 60` min: `Absent` (never misclassified as FULL DAY)
  static const int fullDayThresholdMinutes = 300;
  static const int halfDayThresholdMinutes = 60;

  /// Calculates net working duration in minutes using UTC instants.
  ///
  /// When [allowOvernight] is true and [checkOut] is strictly before [checkIn]
  /// by less than 24 hours (e.g., time-only parsed values crossing midnight),
  /// 24 hours are added to [checkOut] before differencing.
  static int calculateDurationMinutes({
    required DateTime checkIn,
    DateTime? checkOut,
    int breakMinutes = 0,
    DateTime? now,
    bool allowOvernight = false,
  }) {
    final inUtc = checkIn.toUtc();
    var endUtc = (checkOut ?? now ?? DateTime.now()).toUtc();

    if (endUtc.isBefore(inUtc)) {
      if (allowOvernight && checkOut != null) {
        final rolled = endUtc.add(const Duration(hours: 24));
        if (!rolled.isBefore(inUtc) &&
            rolled.difference(inUtc).inMinutes <= 1440) {
          endUtc = rolled;
        } else {
          return 0;
        }
      } else {
        return 0;
      }
    }

    final totalMins = endUtc.difference(inUtc).inMinutes;
    final safeBreak = breakMinutes < 0 ? 0 : breakMinutes;
    return (totalMins - safeBreak).clamp(0, 1440);
  }

  /// Formats minutes into zero-padded `HHh MMm` (e.g. `08h 30m`).
  static String formatDuration(int minutes) {
    final safe = minutes.clamp(0, 1440);
    final h = (safe ~/ 60).toString().padLeft(2, '0');
    final m = (safe % 60).toString().padLeft(2, '0');
    return '${h}h ${m}m';
  }

  /// Classifies attendance status without ever marking `< 60 min` as `FULL DAY`.
  static String classifyStatus({
    required int netMinutes,
    required bool hasCheckIn,
    required bool hasCheckOut,
    bool isOnBreak = false,
    String? existingStatus,
  }) {
    final existing = (existingStatus ?? '').toLowerCase().trim();
    if (existing == 'leave' ||
        existing == 'week off' ||
        existing == 'office leave' ||
        existing == 'public holiday' ||
        existing == 'emergency leave' ||
        existing == 'custom leave') {
      return existingStatus!.trim();
    }

    if (!hasCheckIn) {
      return AppConstants.statusAbsent;
    }

    if (!hasCheckOut) {
      return isOnBreak ? AppConstants.statusOnBreak : AppConstants.statusWorking;
    }

    if (netMinutes >= fullDayThresholdMinutes) {
      return AppConstants.statusFullDay;
    }
    if (netMinutes >= halfDayThresholdMinutes) {
      return AppConstants.statusHalfDay;
    }
    return AppConstants.statusAbsent;
  }

  /// Determines whether an IST wall-clock check-in time is after the configured
  /// late cutoff (`AppConstants.lateCutoffHour:lateCutoffMinute`, i.e. 10:45 AM).
  static bool isLateArrival(DateTime checkInIst) {
    final checkInMinutesOfDay = checkInIst.hour * 60 + checkInIst.minute;
    final cutoffMinutesOfDay =
        AppConstants.lateCutoffHour * 60 + AppConstants.lateCutoffMinute;
    return checkInMinutesOfDay > cutoffMinutesOfDay;
  }

  /// Parses a clock string (`10:30 AM` or `10:30`) onto [baseDate] in local time.
  static DateTime? parseTimeOnDate(DateTime baseDate, String rawTime) {
    final clean = rawTime.trim().toUpperCase();
    if (clean.isEmpty ||
        clean == '--' ||
        clean == '-- : --' ||
        clean == '--:--') {
      return null;
    }
    final amPmMatch =
        RegExp(r'^(\d{1,2}):(\d{2})\s*(AM|PM)$').firstMatch(clean);
    if (amPmMatch != null) {
      var hour = int.tryParse(amPmMatch.group(1)!) ?? 0;
      final minute = int.tryParse(amPmMatch.group(2)!) ?? 0;
      final period = amPmMatch.group(3)!;
      if (period == 'PM' && hour != 12) hour += 12;
      if (period == 'AM' && hour == 12) hour = 0;
      return DateTime(baseDate.year, baseDate.month, baseDate.day, hour, minute);
    }

    final h24Match = RegExp(r'^(\d{1,2}):(\d{2})$').firstMatch(clean);
    if (h24Match != null) {
      final hour = int.tryParse(h24Match.group(1)!) ?? 0;
      final minute = int.tryParse(h24Match.group(2)!) ?? 0;
      if (hour >= 0 && hour <= 23 && minute >= 0 && minute <= 59) {
        return DateTime(baseDate.year, baseDate.month, baseDate.day, hour, minute);
      }
    }
    return null;
  }
}
