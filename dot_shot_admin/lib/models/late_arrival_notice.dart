import 'package:cloud_firestore/cloud_firestore.dart';
import '../core/constants/app_constants.dart';
import '../core/services/firestore_service.dart';
import 'employee.dart';

/// Allowed lifecycle states for an employee's monthly late arrival message.
class LateArrivalStatus {
  LateArrivalStatus._();

  static const String pending = 'Pending';
  static const String approved = 'Approved';
  static const String rejected = 'Rejected';

  static String normalize(String? raw) {
    final value = raw?.trim().toLowerCase() ?? '';
    if (value == 'approved') return approved;
    if (value == 'rejected') return rejected;
    return pending;
  }
}

/// IST (UTC+05:30) formatting and date helpers matching the Employee App contract.
class LateArrivalIstUtils {
  LateArrivalIstUtils._();

  static const Duration istOffset = Duration(hours: 5, minutes: 30);

  static const List<String> _monthsShort = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];

  static DateTime toIst(DateTime instant) => instant.toUtc().add(istOffset);

  static String getIstDateKey([DateTime? instant]) {
    final ist = toIst(instant ?? DateTime.now().toUtc());
    final y = ist.year.toString().padLeft(4, '0');
    final m = ist.month.toString().padLeft(2, '0');
    final d = ist.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  static String getIstMonthKey([DateTime? instant]) {
    final ist = toIst(instant ?? DateTime.now().toUtc());
    final y = ist.year.toString().padLeft(4, '0');
    final m = ist.month.toString().padLeft(2, '0');
    return '$y-$m';
  }

  static bool isTodayIst(String dateKey, [DateTime? instant]) {
    return dateKey.trim() == getIstDateKey(instant);
  }

  /// Formats `YYYY-MM-DD` into a readable display string such as `30 Dec 2026`.
  static String formatDateKeyDisplay(String dateKey) {
    final parts = dateKey.trim().split('-');
    if (parts.length == 3) {
      final y = int.tryParse(parts[0]);
      final m = int.tryParse(parts[1]);
      final d = int.tryParse(parts[2]);
      if (y != null && m != null && d != null && m >= 1 && m <= 12) {
        return '$d ${_monthsShort[m - 1]} $y';
      }
    }
    return dateKey.trim();
  }

  /// Formats any instant as `30 Dec 2026, 09:15 AM IST`.
  static String formatIstDateTime(DateTime instant) {
    final ist = toIst(instant);
    final month = _monthsShort[ist.month - 1];
    int hour = ist.hour;
    final period = hour >= 12 ? 'PM' : 'AM';
    hour = hour % 12;
    if (hour == 0) hour = 12;
    final hStr = hour.toString().padLeft(2, '0');
    final mStr = ist.minute.toString().padLeft(2, '0');
    return '${ist.day} $month ${ist.year}, $hStr:$mStr $period IST';
  }
}

/// Firestore model for `late_arrival_notices/{uid}_{YYYY-MM}`.
///
/// Informational/approval communication record only — approving or rejecting
/// a notice NEVER mutates attendance, leave, working hours, or payroll records.
class LateArrivalNotice {
  static const String collectionName = AppConstants.colLateArrivalNotices;
  static const int maxAdminResponseChars = 500;

  final String id;
  final String uid;
  final String employeeId;
  final String employeeName;
  final String message;
  final String dateKey; // YYYY-MM-DD (IST)
  final String monthKey; // YYYY-MM (IST)
  final String status; // 'Pending' | 'Approved' | 'Rejected'
  final DateTime? submittedAt;
  final DateTime? reviewedAt;
  final String? reviewedBy; // Authenticated reviewer UID
  final String? adminResponse;

  // Display-only fields enriched from `users` collection.
  final String? profileImageUrl;
  final String? reviewedByName;

  const LateArrivalNotice({
    required this.id,
    required this.uid,
    required this.employeeId,
    required this.employeeName,
    required this.message,
    required this.dateKey,
    required this.monthKey,
    required this.status,
    this.submittedAt,
    this.reviewedAt,
    this.reviewedBy,
    this.adminResponse,
    this.profileImageUrl,
    this.reviewedByName,
  });

  bool get isPending => status == LateArrivalStatus.pending;
  bool get isApproved => status == LateArrivalStatus.approved;
  bool get isRejected => status == LateArrivalStatus.rejected;

  bool get hasAdminResponse =>
      adminResponse != null && adminResponse!.trim().isNotEmpty;

  String get cleanEmployeeName {
    final trimmed = employeeName.trim();
    if (trimmed.isEmpty) return 'Employee';
    return Employee.cleanNameOf(trimmed);
  }

  String get initials => Employee.generateInitials(cleanEmployeeName);

  String get formattedDateKey => LateArrivalIstUtils.formatDateKeyDisplay(dateKey);

  String get formattedSubmittedAt => submittedAt != null
      ? LateArrivalIstUtils.formatIstDateTime(submittedAt!)
      : 'Pending timestamp';

  String get formattedReviewedAt => reviewedAt != null
      ? LateArrivalIstUtils.formatIstDateTime(reviewedAt!)
      : 'Not available';

  String get reviewerDisplayLabel {
    final name = reviewedByName?.trim();
    if (name != null && name.isNotEmpty) return name;
    final reviewerUid = reviewedBy?.trim();
    if (reviewerUid != null && reviewerUid.isNotEmpty) return reviewerUid;
    return 'Administrator';
  }

  bool isTodayAt(DateTime reference) =>
      LateArrivalIstUtils.isTodayIst(dateKey, reference);

  static String? validateAdminResponse({
    required String decision,
    required String? response,
  }) {
    final trimmed = response?.trim() ?? '';
    if (decision == LateArrivalStatus.rejected && trimmed.isEmpty) {
      return 'A rejection reason is required.';
    }
    if (trimmed.length > maxAdminResponseChars) {
      return 'Response cannot exceed $maxAdminResponseChars characters.';
    }
    return null;
  }

  LateArrivalNotice copyWith({
    String? id,
    String? uid,
    String? employeeId,
    String? employeeName,
    String? message,
    String? dateKey,
    String? monthKey,
    String? status,
    DateTime? submittedAt,
    DateTime? reviewedAt,
    String? reviewedBy,
    String? adminResponse,
    String? profileImageUrl,
    String? reviewedByName,
  }) {
    return LateArrivalNotice(
      id: id ?? this.id,
      uid: uid ?? this.uid,
      employeeId: employeeId ?? this.employeeId,
      employeeName: employeeName ?? this.employeeName,
      message: message ?? this.message,
      dateKey: dateKey ?? this.dateKey,
      monthKey: monthKey ?? this.monthKey,
      status: status ?? this.status,
      submittedAt: submittedAt ?? this.submittedAt,
      reviewedAt: reviewedAt ?? this.reviewedAt,
      reviewedBy: reviewedBy ?? this.reviewedBy,
      adminResponse: adminResponse ?? this.adminResponse,
      profileImageUrl: profileImageUrl ?? this.profileImageUrl,
      reviewedByName: reviewedByName ?? this.reviewedByName,
    );
  }

  factory LateArrivalNotice.fromMap(
    Map<String, dynamic> data, {
    required String docId,
    String? resolvedEmployeeName,
    String? resolvedPhotoUrl,
    String? resolvedReviewerName,
  }) {
    String? parseOptionalString(dynamic value) {
      if (value == null) return null;
      final str = value.toString().trim();
      return str.isEmpty ? null : str;
    }

    final rawName = data['employeeName']?.toString().trim() ?? '';
    final effectiveName =
        rawName.isNotEmpty ? rawName : (resolvedEmployeeName?.trim() ?? 'Employee');

    return LateArrivalNotice(
      id: (data['id']?.toString().trim().isNotEmpty ?? false)
          ? data['id'].toString().trim()
          : docId,
      uid: data['uid']?.toString().trim() ?? '',
      employeeId: data['employeeId']?.toString().trim() ?? '',
      employeeName: effectiveName,
      message: data['message']?.toString() ?? '',
      dateKey: data['dateKey']?.toString().trim() ?? '',
      monthKey: data['monthKey']?.toString().trim() ?? '',
      status: LateArrivalStatus.normalize(data['status']?.toString()),
      submittedAt: FirestoreService.parseDateTime(data['submittedAt']),
      reviewedAt: FirestoreService.parseDateTime(data['reviewedAt']),
      reviewedBy: parseOptionalString(data['reviewedBy']),
      adminResponse: parseOptionalString(data['adminResponse']),
      profileImageUrl: parseOptionalString(resolvedPhotoUrl),
      reviewedByName: parseOptionalString(resolvedReviewerName),
    );
  }

  factory LateArrivalNotice.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc, {
    String? resolvedEmployeeName,
    String? resolvedPhotoUrl,
    String? resolvedReviewerName,
  }) {
    final data = doc.data() ?? const <String, dynamic>{};
    return LateArrivalNotice.fromMap(
      data,
      docId: doc.id,
      resolvedEmployeeName: resolvedEmployeeName,
      resolvedPhotoUrl: resolvedPhotoUrl,
      resolvedReviewerName: resolvedReviewerName,
    );
  }
}
