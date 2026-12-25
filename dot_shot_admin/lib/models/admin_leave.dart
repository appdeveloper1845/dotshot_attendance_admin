import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../app/theme/app_colors.dart';
import '../core/constants/app_constants.dart';
import '../core/services/firestore_service.dart';

class AdminLeave {
  final String id;
  final String leaveType; // 'Office Leave', 'Public Holiday', 'Week Off', 'Emergency Leave', 'Custom Leave'
  final String title;
  final String message;
  final List<String> dates; // 'YYYY-MM-DD'
  final String? customLeaveName;
  final String createdByName;
  final String createdByUid;
  final String? createdByEmail;
  final DateTime createdAt;
  final DateTime? updatedAt;
  final bool isActive;

  const AdminLeave({
    required this.id,
    required this.leaveType,
    required this.title,
    required this.message,
    required this.dates,
    this.customLeaveName,
    required this.createdByName,
    required this.createdByUid,
    this.createdByEmail,
    required this.createdAt,
    this.updatedAt,
    this.isActive = true,
  });

  /// Primary date string for sorting / reference
  String get primaryDate => dates.isNotEmpty ? dates.first : '';

  bool get isOfficeLeave => leaveType == AppConstants.leaveTypeOfficeLeave;
  bool get isPublicHoliday => leaveType == AppConstants.leaveTypePublicHoliday;
  bool get isWeekOff => leaveType == AppConstants.leaveTypeWeekOff;
  bool get isEmergencyLeave => leaveType == AppConstants.leaveTypeEmergencyLeave;
  bool get isCustomLeave => leaveType == AppConstants.leaveTypeCustomLeave;

  /// Per requirements: Office Leave, Public Holiday, and Week Off do not count as employee absences
  bool get doesNotCountAsAbsence => isOfficeLeave || isPublicHoliday || isWeekOff;

  /// Display title for UI
  String get displayTitle {
    if (isCustomLeave && (customLeaveName?.trim().isNotEmpty ?? false)) {
      return customLeaveName!.trim();
    }
    if (title.trim().isNotEmpty) {
      return title.trim();
    }
    return leaveType;
  }

  /// Formatted date range summary
  String get formattedDateRange {
    if (dates.isEmpty) return 'No dates selected';
    if (dates.length == 1) {
      try {
        final dt = DateTime.parse(dates.first);
        return DateFormat('EEE, dd MMM yyyy').format(dt);
      } catch (_) {
        return dates.first;
      }
    }
    final sorted = List<String>.from(dates)..sort();
    try {
      final first = DateTime.parse(sorted.first);
      final last = DateTime.parse(sorted.last);
      return '${DateFormat('dd MMM').format(first)} - ${DateFormat('dd MMM yyyy').format(last)} (${sorted.length} days)';
    } catch (_) {
      return '${sorted.first} to ${sorted.last} (${sorted.length} days)';
    }
  }

  /// Distinct color corresponding to each leave type
  Color get color {
    switch (leaveType) {
      case AppConstants.leaveTypeOfficeLeave:
        return AppColors.officeLeave;
      case AppConstants.leaveTypePublicHoliday:
        return AppColors.publicHoliday;
      case AppConstants.leaveTypeWeekOff:
        return AppColors.weekOff;
      case AppConstants.leaveTypeEmergencyLeave:
        return AppColors.emergencyLeave;
      case AppConstants.leaveTypeCustomLeave:
        return AppColors.customLeave;
      default:
        return AppColors.error;
    }
  }

  /// Icon corresponding to each leave type
  IconData get icon {
    switch (leaveType) {
      case AppConstants.leaveTypeOfficeLeave:
        return Icons.business_outlined;
      case AppConstants.leaveTypePublicHoliday:
        return Icons.celebration_outlined;
      case AppConstants.leaveTypeWeekOff:
        return Icons.weekend_outlined;
      case AppConstants.leaveTypeEmergencyLeave:
        return Icons.warning_amber_rounded;
      case AppConstants.leaveTypeCustomLeave:
        return Icons.star_outline_rounded;
      default:
        return Icons.event_available_outlined;
    }
  }

  AdminLeave copyWith({
    String? id,
    String? leaveType,
    String? title,
    String? message,
    List<String>? dates,
    String? customLeaveName,
    String? createdByName,
    String? createdByUid,
    String? createdByEmail,
    DateTime? createdAt,
    DateTime? updatedAt,
    bool? isActive,
  }) {
    return AdminLeave(
      id: id ?? this.id,
      leaveType: leaveType ?? this.leaveType,
      title: title ?? this.title,
      message: message ?? this.message,
      dates: dates ?? this.dates,
      customLeaveName: customLeaveName ?? this.customLeaveName,
      createdByName: createdByName ?? this.createdByName,
      createdByUid: createdByUid ?? this.createdByUid,
      createdByEmail: createdByEmail ?? this.createdByEmail,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      isActive: isActive ?? this.isActive,
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'leaveType': leaveType,
      'title': title,
      'message': message,
      'dates': dates,
      'primaryDate': primaryDate,
      'customLeaveName': customLeaveName,
      'createdByName': createdByName,
      'createdByUid': createdByUid,
      'createdByEmail': createdByEmail,
      'createdAt': Timestamp.fromDate(createdAt),
      'updatedAt': updatedAt != null ? Timestamp.fromDate(updatedAt!) : FieldValue.serverTimestamp(),
      'isActive': isActive,
      'isWeekOff': isWeekOff,
      'isOfficeLeave': isOfficeLeave,
      'isPublicHoliday': isPublicHoliday,
      'isEmergencyLeave': isEmergencyLeave,
      'isCustomLeave': isCustomLeave,
    };
  }

  factory AdminLeave.fromFirestore(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data() ?? {};

    // Dates resolution: support 'dates', 'selectedDates', 'leaveDates' list or single 'dateKey' / 'date' / 'primaryDate'
    List<String> parsedDates = [];
    final rawDates = data['dates'] ?? data['selectedDates'] ?? data['leaveDates'] ?? data['targetDates'];
    if (rawDates is List) {
      parsedDates = rawDates
          .map((e) => e.toString().trim())
          .where((e) => e.isNotEmpty)
          .toList();
    } else if (data['dateKey'] != null && data['dateKey'].toString().isNotEmpty) {
      parsedDates = [data['dateKey'].toString().trim()];
    } else if (data['date'] != null && data['date'].toString().isNotEmpty) {
      parsedDates = [data['date'].toString().trim()];
    } else if (data['primaryDate'] != null && data['primaryDate'].toString().isNotEmpty) {
      parsedDates = [data['primaryDate'].toString().trim()];
    } else if (data['startDate'] != null && data['startDate'].toString().isNotEmpty) {
      parsedDates = [data['startDate'].toString().trim()];
    }

    if (parsedDates.isEmpty) {
      // Fallback from document ID if format office_leave_YYYY-MM-DD or week_off_YYYY-MM-DD
      final id = doc.id;
      final dateRegex = RegExp(r'\d{4}-\d{2}-\d{2}');
      final match = dateRegex.firstMatch(id);
      if (match != null) {
        parsedDates = [match.group(0)!];
      }
    }

    // Leave type normalization
    String parsedType = (data['leaveType'] ?? data['type'] ?? data['status'] ?? '').toString().trim();
    final lowerType = parsedType.toLowerCase();
    if (lowerType.contains('public') || lowerType.contains('holiday')) {
      parsedType = AppConstants.leaveTypePublicHoliday;
    } else if (lowerType.contains('week') || lowerType.contains('weekend') || lowerType.contains('off')) {
      parsedType = AppConstants.leaveTypeWeekOff;
    } else if (lowerType.contains('emergency')) {
      parsedType = AppConstants.leaveTypeEmergencyLeave;
    } else if (lowerType.contains('custom')) {
      parsedType = AppConstants.leaveTypeCustomLeave;
    } else if (lowerType.contains('office')) {
      parsedType = AppConstants.leaveTypeOfficeLeave;
    } else {
      parsedType = parsedType.isNotEmpty ? parsedType : AppConstants.leaveTypeOfficeLeave;
    }

    // Comprehensive message resolution
    final rawMessage = data['message'] ??
        data['adminMessage'] ??
        data['reason'] ??
        data['description'] ??
        data['announcement'] ??
        data['remarks'] ??
        data['note'] ??
        data['details'] ??
        '';

    final resolvedTitle = (data['title'] ??
            data['name'] ??
            data['leaveName'] ??
            data['customLeaveName'] ??
            parsedType)
        .toString()
        .trim();

    return AdminLeave(
      id: doc.id,
      leaveType: parsedType,
      title: resolvedTitle.isNotEmpty ? resolvedTitle : parsedType,
      message: rawMessage.toString().trim(),
      dates: parsedDates,
      customLeaveName: data['customLeaveName']?.toString() ??
          (parsedType == AppConstants.leaveTypeCustomLeave ? resolvedTitle : null),
      createdByName: (data['createdByName'] ??
              data['createdBy'] ??
              data['adminName'] ??
              'Admin')
          .toString(),
      createdByUid: (data['createdByUid'] ?? data['uid'] ?? '').toString(),
      createdByEmail: data['createdByEmail']?.toString() ?? data['email']?.toString(),
      createdAt: FirestoreService.parseDateTime(data['createdAt']) ?? DateTime.now(),
      updatedAt: FirestoreService.parseDateTime(data['updatedAt']),
      isActive: data['isActive'] is bool ? data['isActive'] as bool : true,
    );
  }
}
