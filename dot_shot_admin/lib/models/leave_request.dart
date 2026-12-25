import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';
import '../core/services/firestore_service.dart';
import 'employee.dart';

class LeaveRequest {
  final String id;
  final String? userId;
  final String employeeId;
  final String employeeName;
  final String initials;
  final String leaveType; // 'Personal Work', 'Sick Leave', 'Emergency Leave', 'Half Day Leave', 'Casual Leave'
  final String date; // Primary date 'YYYY-MM-DD'
  final List<String> selectedDates;
  final int totalDays;
  final String dateRange; // Formatted display e.g. "24 Sep 2026 - 25 Sep 2026"
  final String duration; // e.g. "2 Days", "1 Day", "Half Day"
  final String reason;
  final String status; // 'Pending', 'Approved', 'Rejected'
  final String appliedTime; // Formatted relative or time string e.g. "2h ago"
  final DateTime appliedAt;
  final DateTime? updatedAt;
  final String? actionBy;
  final String? adminRemarks;
  final String? photoUrl;

  List<String> get dates => selectedDates.isNotEmpty ? selectedDates : (date.isNotEmpty ? [date] : []);

  const LeaveRequest({
    required this.id,
    this.userId,
    required this.employeeId,
    required this.employeeName,
    required this.initials,
    required this.leaveType,
    required this.date,
    this.selectedDates = const [],
    this.totalDays = 1,
    required this.dateRange,
    required this.duration,
    required this.reason,
    required this.status,
    required this.appliedTime,
    required this.appliedAt,
    this.updatedAt,
    this.actionBy,
    this.adminRemarks,
    this.photoUrl,
  });

  bool get isPending => status.toLowerCase() == 'pending';
  bool get isApproved => status.toLowerCase() == 'approved';
  bool get isRejected => status.toLowerCase() == 'rejected';

  LeaveRequest copyWith({
    String? id,
    String? userId,
    String? employeeId,
    String? employeeName,
    String? initials,
    String? leaveType,
    String? date,
    List<String>? selectedDates,
    int? totalDays,
    String? dateRange,
    String? duration,
    String? reason,
    String? status,
    String? appliedTime,
    DateTime? appliedAt,
    DateTime? updatedAt,
    String? actionBy,
    String? adminRemarks,
    String? photoUrl,
  }) {
    return LeaveRequest(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      employeeId: employeeId ?? this.employeeId,
      employeeName: employeeName ?? this.employeeName,
      initials: initials ?? this.initials,
      leaveType: leaveType ?? this.leaveType,
      date: date ?? this.date,
      selectedDates: selectedDates ?? this.selectedDates,
      totalDays: totalDays ?? this.totalDays,
      dateRange: dateRange ?? this.dateRange,
      duration: duration ?? this.duration,
      reason: reason ?? this.reason,
      status: status ?? this.status,
      appliedTime: appliedTime ?? this.appliedTime,
      appliedAt: appliedAt ?? this.appliedAt,
      updatedAt: updatedAt ?? this.updatedAt,
      actionBy: actionBy ?? this.actionBy,
      adminRemarks: adminRemarks ?? this.adminRemarks,
      photoUrl: photoUrl ?? this.photoUrl,
    );
  }

  factory LeaveRequest.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc, [
    String? resolvedName,
    String? resolvedPhotoUrl,
  ]) {
    final data = doc.data() ?? {};
    final docId = doc.id;

    final empId = (data['employeeId'] ?? data['empId'] ?? data['employee_id'] ?? data['id'] ?? '').toString().trim();
    final uid = data['userId']?.toString() ?? data['uid']?.toString();

    String parseDateString(dynamic item) {
      if (item == null) return '';
      if (item is Timestamp) {
        return FirestoreService.formatDateKey(item.toDate());
      }
      if (item is DateTime) {
        return FirestoreService.formatDateKey(item);
      }
      final s = item.toString().trim();
      if (RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(s)) return s;
      final parsed = DateTime.tryParse(s);
      if (parsed != null) return FirestoreService.formatDateKey(parsed);
      return s;
    }

    final rawDates = data['selectedDates'] ?? data['dates'] ?? data['leaveDates'];
    List<String> parsedDates = [];
    if (rawDates is List) {
      parsedDates = rawDates
          .map(parseDateString)
          .where((e) => e.isNotEmpty)
          .toList();
    } else if (data['date'] != null && data['date'].toString().isNotEmpty) {
      final parsed = parseDateString(data['date']);
      if (parsed.isNotEmpty) parsedDates = [parsed];
    }

    final primaryDate = parseDateString(data['date'] ?? (parsedDates.isNotEmpty ? parsedDates.first : ''));

    int count = 1;
    if (data['totalDays'] is num) {
      count = (data['totalDays'] as num).toInt();
    } else if (data['totalDays'] != null) {
      count = num.tryParse(data['totalDays'].toString())?.toInt() ?? 1;
    } else if (parsedDates.isNotEmpty) {
      count = parsedDates.length;
    }

    String buildDateRange(List<String> dates, String fallback) {
      if (dates.isEmpty) return fallback.isNotEmpty ? fallback : 'Today';
      if (dates.length == 1) {
        final d = DateTime.tryParse(dates.first);
        return d != null ? DateFormat('dd MMM yyyy').format(d) : dates.first;
      }
      final first = DateTime.tryParse(dates.first);
      final last = DateTime.tryParse(dates.last);
      if (first != null && last != null) {
        return '${DateFormat('dd MMM').format(first)} - ${DateFormat('dd MMM yyyy').format(last)}';
      }
      return '${dates.first} to ${dates.last}';
    }

    final dateRangeStr = buildDateRange(parsedDates, primaryDate);
    final durationStr = count == 1 ? '1 Day' : '$count Days';
    final appliedDt = FirestoreService.parseDateTime(
      data['appliedAt'] ??
      data['createdAt'] ??
      data['timestamp'] ??
      data['appliedDate'] ??
      data['date'],
    ) ?? DateTime.now();

    String formatRelativeTime(DateTime dt) {
      final now = DateTime.now();
      final diff = now.difference(dt);
      if (diff.inMinutes < 1) return 'Just now';
      if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
      if (diff.inHours < 24) return '${diff.inHours}h ago';
      if (diff.inDays < 7) return '${diff.inDays}d ago';
      return DateFormat('dd MMM').format(dt);
    }

    final rawStatus = (data['status'] ?? 'Pending').toString().trim();
    String normalizedStatus = 'Pending';
    if (rawStatus.toLowerCase() == 'approved') {
      normalizedStatus = 'Approved';
    } else if (rawStatus.toLowerCase() == 'rejected') {
      normalizedStatus = 'Rejected';
    } else {
      normalizedStatus = 'Pending';
    }

    String extractLeaveName() {
      if (resolvedName != null &&
          resolvedName.trim().isNotEmpty &&
          resolvedName.trim().toLowerCase() != 'employee') {
        return resolvedName.trim();
      }
      final candidates = [
        data['employeeName'],
        data['employee_name'],
        data['name'],
        data['Username'],
        data['username'],
        data['userName'],
        data['fullName'],
        data['displayName'],
        data['empName'],
      ];
      for (final c in candidates) {
        if (c != null) {
          final s = c.toString().trim();
          if (s.isNotEmpty &&
              s.toLowerCase() != 'employee' &&
              s.toLowerCase() != 'user' &&
              s.toLowerCase() != 'null') {
            return s;
          }
        }
      }
      return empId.isNotEmpty ? empId : 'Employee';
    }

    final rawEmpName = extractLeaveName();
    final empName = Employee.cleanNameOf(rawEmpName);

    final rawPhoto = (data['photoUrl'] ??
            data['photoURL'] ??
            data['profileImage'] ??
            data['profile_image'] ??
            data['avatarPath'] ??
            data['avatarUrl'] ??
            data['imageUrl'] ??
            data['photo'])
        ?.toString()
        .trim();
    final effectivePhoto = resolvedPhotoUrl ??
        ((rawPhoto != null && rawPhoto.isNotEmpty) ? rawPhoto : null);

    return LeaveRequest(
      id: docId,
      userId: uid,
      employeeId: empId.isNotEmpty ? empId : (uid ?? 'N/A'),
      employeeName: empName,
      initials: generateInitials(empName),
      leaveType: (data['leaveType'] ?? data['type'] ?? data['leave_type'] ?? 'Casual Leave').toString(),
      date: primaryDate,
      selectedDates: parsedDates,
      totalDays: count,
      dateRange: dateRangeStr,
      duration: durationStr,
      reason: (data['reason'] ?? data['message'] ?? data['description'] ?? 'No reason provided').toString(),
      status: normalizedStatus,
      appliedTime: formatRelativeTime(appliedDt),
      appliedAt: appliedDt,
      updatedAt: FirestoreService.parseDateTime(data['updatedAt']),
      actionBy: data['actionBy']?.toString(),
      adminRemarks: data['adminRemarks']?.toString(),
      photoUrl: effectivePhoto,
    );
  }

  Map<String, dynamic> toFirestore() {
    final effectiveDates = selectedDates.isNotEmpty ? selectedDates : [date];
    return {
      if (userId != null) 'userId': userId,
      if (userId != null) 'uid': userId,
      'employeeId': employeeId,
      'empId': employeeId,
      'employeeName': employeeName,
      'name': employeeName,
      'displayName': employeeName,
      'date': date,
      'selectedDates': effectiveDates,
      'totalDays': totalDays > 0 ? totalDays : effectiveDates.length,
      'leaveType': leaveType,
      'reason': reason,
      'status': status,
      'appliedAt': Timestamp.fromDate(appliedAt),
      if (updatedAt != null) 'updatedAt': Timestamp.fromDate(updatedAt!),
      if (actionBy != null) 'actionBy': actionBy,
      if (adminRemarks != null) 'adminRemarks': adminRemarks,
      if (photoUrl != null && photoUrl!.isNotEmpty) 'photoUrl': photoUrl,
    };
  }

  static String generateInitials(String name) {
    final parts = name.trim().split(RegExp(r'\s+'));
    if (parts.isEmpty || parts[0].isEmpty) return 'EM';
    if (parts.length == 1) {
      return parts[0].substring(0, parts[0].length >= 2 ? 2 : 1).toUpperCase();
    }
    return (parts[0][0] + parts[parts.length - 1][0]).toUpperCase();
  }
}
