import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';
import '../core/constants/app_constants.dart';
import '../core/services/firestore_service.dart';
import 'employee.dart';

class AppNotification {
  /// Indian Standard Time offset (UTC+05:30).
  static const Duration istOffset = Duration(hours: 5, minutes: 30);

  static final RegExp _dateKeyPattern = RegExp(r'^\d{4}-\d{2}-\d{2}$');

  final String id;
  final String type; // 'attendance', 'break', 'login', 'logout', 'leave', 'eod', 'task', 'profile', 'user', 'system'
  final String eventType; // 'check_in', 'check_out', 'break_start', 'break_end', 'login', 'logout', 'leave_request', 'leave_approved', 'leave_rejected', 'eod_submit', 'eod_update', 'task_create', 'task_update', 'profile_create', 'profile_update', 'system_broadcast'
  final String title;
  final String description; // message
  final String time; // Relative time e.g. "5m ago"
  final String? userId; // Employee Firebase Auth UID
  final String? employeeId; // Employee ID e.g. DS-DEV-001
  final String? employeeName;
  final String? employeeEmail;
  final String? profileImageUrl;
  final bool isRead;
  final String? targetPage; // 'attendance', 'leave_requests', 'eod_reports', 'tasks', 'employees', 'profile', 'chat'
  final DateTime? createdAt;
  final String? dateKey; // 'yyyy-MM-dd' in IST
  final Map<String, dynamic>? metadata;

  const AppNotification({
    required this.id,
    required this.type,
    String? eventType,
    required this.title,
    required this.description,
    required this.time,
    this.userId,
    this.employeeId,
    this.employeeName,
    this.employeeEmail,
    this.profileImageUrl,
    required this.isRead,
    this.targetPage,
    this.createdAt,
    this.dateKey,
    this.metadata,
  }) : eventType = eventType ?? type;

  /// Converts a real instant (UTC or local) into an IST wall-clock DateTime
  /// whose `.year/.month/.day/.hour/.minute/.second` fields represent IST.
  ///
  /// NOTE: Never pass an already-shifted `nowIst` into this method; always pass
  /// genuine UTC/local instants (e.g. `Timestamp.toDate()`, `DateTime.now()`,
  /// `DateTime.now().toUtc()`, or `DateTime.utc(...)`).
  static DateTime toIstWallClock(DateTime instant) {
    final utc = instant.isUtc ? instant : instant.toUtc();
    return utc.add(istOffset);
  }

  /// Current IST wall-clock DateTime for calendar-day comparisons.
  static DateTime nowIst([DateTime? reference]) =>
      toIstWallClock(reference ?? DateTime.now().toUtc());

  /// Formats any real instant as an IST `YYYY-MM-DD` date key.
  static String formatIstDateKey(DateTime instant) {
    final ist = toIstWallClock(instant);
    final y = ist.year.toString().padLeft(4, '0');
    final m = ist.month.toString().padLeft(2, '0');
    final d = ist.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  /// Relative time label calculated safely against genuine UTC instants.
  static String formatRelativeTime(DateTime? instant, {DateTime? reference}) {
    if (instant == null) return 'Recent';
    final nowUtc = (reference ?? DateTime.now()).toUtc();
    final dtUtc = instant.isUtc ? instant : instant.toUtc();
    final diff = nowUtc.difference(dtUtc);

    if (diff.isNegative) {
      // Allow up to 1 minute of minor device/server clock skew as "Just now".
      if (diff.abs().inSeconds <= 60) return 'Just now';
      return 'Scheduled • ${DateFormat('dd MMM, hh:mm a').format(toIstWallClock(dtUtc))}';
    }
    if (diff.inMinutes < 1) return 'Just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    if (diff.inDays < 7) return '${diff.inDays}d ago';
    return DateFormat('dd MMM, hh:mm a').format(toIstWallClock(dtUtc));
  }

  AppNotification copyWith({
    String? id,
    String? type,
    String? eventType,
    String? title,
    String? description,
    String? time,
    String? userId,
    String? employeeId,
    String? employeeName,
    String? employeeEmail,
    String? profileImageUrl,
    bool? isRead,
    String? targetPage,
    DateTime? createdAt,
    String? dateKey,
    Map<String, dynamic>? metadata,
  }) {
    return AppNotification(
      id: id ?? this.id,
      type: type ?? this.type,
      eventType: eventType ?? this.eventType,
      title: title ?? this.title,
      description: description ?? this.description,
      time: time ?? this.time,
      userId: userId ?? this.userId,
      employeeId: employeeId ?? this.employeeId,
      employeeName: employeeName ?? this.employeeName,
      employeeEmail: employeeEmail ?? this.employeeEmail,
      profileImageUrl: profileImageUrl ?? this.profileImageUrl,
      isRead: isRead ?? this.isRead,
      targetPage: targetPage ?? this.targetPage,
      createdAt: createdAt ?? this.createdAt,
      dateKey: dateKey ?? this.dateKey,
      metadata: metadata ?? this.metadata,
    );
  }

  factory AppNotification.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data() ?? {};
    final docId = doc.id;

    final title = (data['title'] ?? 'Notification').toString();
    final message =
        (data['message'] ?? data['description'] ?? data['body'] ?? '')
            .toString();
    final type = (data['type'] ?? 'system').toString();
    final eventType =
        (data['eventType'] ?? data['action'] ?? data['type'] ?? 'system')
            .toString();
    final isRead = data['isRead'] == true || data['read'] == true;

    final userId = data['userId']?.toString() ?? data['uid']?.toString();
    final employeeId =
        data['employeeId']?.toString() ?? data['empId']?.toString();
    final employeeName = data['employeeName']?.toString() ??
        data['name']?.toString() ??
        data['senderName']?.toString();
    final employeeEmail =
        data['employeeEmail']?.toString() ?? data['email']?.toString();
    final profileImageUrl = data['profileImageUrl']?.toString() ??
        data['photoUrl']?.toString() ??
        data['avatarUrl']?.toString();
    final targetPage = data['targetPage']?.toString();
    final explicitDateKey = data['dateKey']?.toString();

    final createdAt =
        FirestoreService.parseDateTime(data['createdAt'] ?? data['timestamp']);

    final meta = data['metadata'] is Map<String, dynamic>
        ? data['metadata'] as Map<String, dynamic>
        : (data['data'] is Map<String, dynamic>
            ? data['data'] as Map<String, dynamic>
            : null);

    return AppNotification(
      id: docId,
      type: type,
      eventType: eventType,
      title: title,
      description: message,
      time: formatRelativeTime(createdAt),
      userId: userId,
      employeeId: employeeId,
      employeeName: employeeName,
      employeeEmail: employeeEmail,
      profileImageUrl: profileImageUrl,
      isRead: isRead,
      targetPage: targetPage,
      createdAt: createdAt,
      dateKey: explicitDateKey,
      metadata: meta,
    );
  }

  Map<String, dynamic> toFirestore() {
    final resolvedDateKey = istDateKey;
    return {
      'notificationId': id,
      'type': type,
      'eventType': eventType,
      'title': title,
      'message': description,
      'description': description,
      'userId': userId,
      'employeeId': employeeId,
      'employeeName': employeeName,
      'employeeEmail': employeeEmail,
      'profileImageUrl': profileImageUrl,
      'isRead': isRead,
      'read': isRead, // Permanent read status compatibility
      'targetPage': targetPage,
      if (resolvedDateKey.isNotEmpty) 'dateKey': resolvedDateKey,
      'createdAt': createdAt != null
          ? Timestamp.fromDate(createdAt!)
          : FieldValue.serverTimestamp(),
      if (metadata != null) 'metadata': metadata,
    };
  }

  /// True when an explicit `YYYY-MM-DD` dateKey or a non-null `createdAt` is present.
  bool get hasValidDate {
    final explicit = dateKey?.trim();
    if (explicit != null && _dateKeyPattern.hasMatch(explicit)) return true;
    return createdAt != null;
  }

  /// Converts [createdAt] to Indian Standard Time (IST, UTC+05:30).
  /// Falls back to UTC epoch (never `DateTime.now()`) when [createdAt] is null
  /// so undated records are never falsely classified as Today.
  DateTime get istCreatedAt {
    if (createdAt != null) return toIstWallClock(createdAt!);
    final explicit = dateKey?.trim();
    if (explicit != null && _dateKeyPattern.hasMatch(explicit)) {
      final parsed = DateTime.tryParse(explicit);
      if (parsed != null) return parsed;
    }
    return DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);
  }

  /// Date key in `YYYY-MM-DD` formatted according to IST, or `''` when undated.
  String get istDateKey {
    final explicit = dateKey?.trim();
    if (explicit != null && _dateKeyPattern.hasMatch(explicit)) {
      return explicit;
    }
    if (createdAt == null) return '';
    return formatIstDateKey(createdAt!);
  }

  /// Checks if this notification belongs to the same IST calendar date as [reference].
  bool isTodayAt(DateTime reference) {
    final key = istDateKey;
    if (key.isEmpty) return false;
    return key == formatIstDateKey(reference);
  }

  /// Checks if this notification belongs to the IST calendar date immediately before [reference].
  bool isYesterdayAt(DateTime reference) {
    final key = istDateKey;
    if (key.isEmpty) return false;
    final refIst = toIstWallClock(reference);
    final yesterdayIst = DateTime.utc(refIst.year, refIst.month, refIst.day)
        .subtract(const Duration(days: 1));
    final y = yesterdayIst.year.toString().padLeft(4, '0');
    final m = yesterdayIst.month.toString().padLeft(2, '0');
    final d = yesterdayIst.day.toString().padLeft(2, '0');
    return key == '$y-$m-$d';
  }

  /// Checks if this notification was created Today in IST.
  bool get isToday => isTodayAt(DateTime.now().toUtc());

  /// Checks if this notification was created Yesterday in IST.
  bool get isYesterday => isYesterdayAt(DateTime.now().toUtc());

  /// Date grouping label at an explicit [reference] instant.
  String dateGroupLabelAt(DateTime reference) {
    if (!hasValidDate) return 'Unknown Date';
    if (isTodayAt(reference)) return 'Today';
    if (isYesterdayAt(reference)) return 'Yesterday';
    return DateFormat('dd MMM yyyy').format(istCreatedAt);
  }

  /// Date grouping label for Date-Wise notification views:
  /// "Today", "Yesterday", formatted previous date (e.g. "12 Oct 2026"), or "Unknown Date".
  String get dateGroupLabel => dateGroupLabelAt(DateTime.now().toUtc());

  /// Maps notification type / targetPage to navigation index.
  int get targetNavIndex {
    final page = (targetPage ?? type).toLowerCase();
    if (page.contains('late_arrival') ||
        page.contains('late-arrival') ||
        page.contains('late arrival')) {
      return 10; // Late Arrivals
    } else if (page.contains('attend') ||
        page.contains('check') ||
        page.contains('break')) {
      return 2; // Attendance
    } else if (page.contains('leave')) {
      return 3; // Leave Requests
    } else if (page.contains('task')) {
      return 4; // Tasks
    } else if (page.contains('eod')) {
      return 5; // EOD Reports
    } else if (page.contains('chat') || page.contains('message')) {
      return 6; // Chat
    } else if (page.contains('employ') ||
        page.contains('user') ||
        page.contains('profile')) {
      return 1; // Employees
    } else if (page.contains('setting')) {
      return 8; // Settings
    }
    return 7; // Notifications
  }

  /// Returns employee name stripped of brackets, IDs, or codes.
  String get cleanEmployeeName {
    final raw = employeeName;
    if (raw == null || raw.trim().isEmpty) return 'Employee';
    return Employee.cleanNameOf(raw);
  }

  /// Formatted date string in IST, e.g. "14 Oct 2026".
  String get formattedDate {
    if (!hasValidDate) return time;
    return DateFormat('dd MMM yyyy').format(istCreatedAt);
  }

  /// Formatted time string in IST, e.g. "10:45 AM".
  String get formattedTime {
    if (createdAt == null) return time;
    return DateFormat('hh:mm a').format(istCreatedAt);
  }

  /// Full formatted date & time in IST, e.g. "14 Oct 2026, 10:45 AM".
  String get fullFormattedDateTime {
    if (createdAt == null) return time;
    return DateFormat('dd MMM yyyy, hh:mm a').format(istCreatedAt);
  }

  /// Whether this notification belongs to an excluded employee (e.g. DDRP145, DDUS111, Rajesh Patankar).
  bool get isExcluded {
    if (AppConstants.isExcludedEmployeeId(employeeId)) return true;
    if (AppConstants.isExcludedEmployeeId(userId)) return true;
    if (AppConstants.isExcludedEmployeeId(id)) return true;
    if (AppConstants.isExcludedEmployeeName(employeeName)) return true;

    final upperId = id.toUpperCase();
    final upperTitle = title.toUpperCase();
    final upperDesc = description.toUpperCase();
    for (final excludedId in AppConstants.excludedEmployeeIds) {
      if (upperId.contains(excludedId) ||
          upperTitle.contains(excludedId) ||
          upperDesc.contains(excludedId)) {
        return true;
      }
    }

    for (final excludedName in AppConstants.excludedEmployeeNames) {
      if (upperTitle.contains(excludedName) ||
          upperDesc.contains(excludedName)) {
        return true;
      }
    }

    if (metadata != null) {
      final metaEmp = metadata!['empId']?.toString() ??
          metadata!['employeeId']?.toString();
      if (AppConstants.isExcludedEmployeeId(metaEmp)) return true;
      final metaUser =
          metadata!['userId']?.toString() ?? metadata!['uid']?.toString();
      if (AppConstants.isExcludedEmployeeId(metaUser)) return true;
      final metaName =
          metadata!['employeeName']?.toString() ?? metadata!['name']?.toString();
      if (AppConstants.isExcludedEmployeeName(metaName)) return true;
    }

    return false;
  }
}
