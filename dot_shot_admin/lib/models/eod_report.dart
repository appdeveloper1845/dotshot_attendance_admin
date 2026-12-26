import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';
import '../core/services/firestore_service.dart';
import '../core/utils/string_utils.dart';
import 'employee.dart';

class EodReport {
  final String id;
  final String? userId;
  final String employeeId;
  final String employeeName;
  final String initials;
  final String date; // YYYY-MM-DD
  final String project;
  final String description; // Summary description or remarks
  final List<String> tasksCompleted;
  final String hoursWorked;
  final String status; // 'Submitted', 'Missing'
  final String submittedTime;
  final String remark; // Blockers
  final String tomorrow; // Plans for tomorrow
  final String? reviewedBy;
  final String? photoUrl;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  const EodReport({
    required this.id,
    this.userId,
    required this.employeeId,
    required this.employeeName,
    required this.initials,
    required this.date,
    this.project = 'GENERAL',
    required this.description,
    required this.tasksCompleted,
    required this.hoursWorked,
    this.status = 'Submitted',
    required this.submittedTime,
    this.remark = 'None',
    this.tomorrow = 'No plan added',
    this.reviewedBy,
    this.photoUrl,
    this.createdAt,
    this.updatedAt,
  });

  bool get isReviewed => reviewedBy != null && reviewedBy!.trim().isNotEmpty;

  EodReport copyWith({
    String? id,
    String? userId,
    String? employeeId,
    String? employeeName,
    String? initials,
    String? date,
    String? project,
    String? description,
    List<String>? tasksCompleted,
    String? hoursWorked,
    String? status,
    String? submittedTime,
    String? remark,
    String? tomorrow,
    String? reviewedBy,
    String? photoUrl,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return EodReport(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      employeeId: employeeId ?? this.employeeId,
      employeeName: employeeName ?? this.employeeName,
      initials: initials ?? this.initials,
      date: date ?? this.date,
      project: project ?? this.project,
      description: description ?? this.description,
      tasksCompleted: tasksCompleted ?? this.tasksCompleted,
      hoursWorked: hoursWorked ?? this.hoursWorked,
      status: status ?? this.status,
      submittedTime: submittedTime ?? this.submittedTime,
      remark: remark ?? this.remark,
      tomorrow: tomorrow ?? this.tomorrow,
      reviewedBy: reviewedBy ?? this.reviewedBy,
      photoUrl: photoUrl ?? this.photoUrl,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  factory EodReport.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc, [
    String? resolvedName,
    String? resolvedPhotoUrl,
  ]) {
    final data = doc.data() ?? {};
    final docId = doc.id;

    final uid = (data['userId'] ?? data['uid'] ?? '').toString().trim();
    final rawEmpId = (data['employeeId'] ?? data['empId'] ?? data['employee_id'] ?? '')
        .toString()
        .trim();
    final effectiveEmpId = rawEmpId.isNotEmpty ? rawEmpId : uid;
    final rawDate = (data['date'] ?? '').toString();
    final project = (data['project'] ?? 'GENERAL').toString().toUpperCase();

    final rawTasks = data['tasks'];
    List<String> tasksList = [];
    if (rawTasks is List) {
      tasksList = rawTasks.map((e) => e.toString().trim()).where((e) => e.isNotEmpty).toList();
    }

    final remark = (data['remark'] ?? data['blocker'] ?? data['blockers'] ?? 'None').toString();
    final tomorrow = (data['tomorrow'] ?? data['plansTomorrow'] ?? 'No plan added').toString();
    final hours = (data['hours'] ?? data['hoursWorked'] ?? '8.0 hrs').toString();

    final createdAt = FirestoreService.parseDateTime(data['createdAt'] ?? data['submittedAt']);
    final updatedAt = FirestoreService.parseDateTime(data['updatedAt']);

    String formatTime(DateTime? dt) {
      if (dt == null) return 'Evening';
      return DateFormat('hh:mm a').format(dt);
    }

    String extractEodName() {
      if (resolvedName != null &&
          resolvedName.trim().isNotEmpty &&
          resolvedName.trim().toLowerCase() != 'developer' &&
          resolvedName.trim().toLowerCase() != 'employee') {
        return resolvedName.trim();
      }
      final candidates = [
        data['employeeName'],
        data['employee_name'],
        data['Username'],
        data['username'],
        data['userName'],
        data['displayName'],
        data['name'],
        data['Name'],
        data['empName'],
      ];
      for (final c in candidates) {
        if (c != null) {
          final s = c.toString().trim();
          if (s.isNotEmpty &&
              s.toLowerCase() != 'developer' &&
              s.toLowerCase() != 'employee' &&
              s.toLowerCase() != 'null') {
            return s;
          }
        }
      }
      return uid.isNotEmpty ? uid : 'Developer';
    }

    final rawEmpName = extractEodName();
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

    return EodReport(
      id: docId,
      userId: uid,
      employeeId: effectiveEmpId,
      employeeName: empName.isNotEmpty ? empName : 'Developer',
      initials: StringUtils.generateInitials(empName),
      date: rawDate,
      project: project,
      description: tasksList.isNotEmpty ? tasksList.first : remark,
      tasksCompleted: tasksList,
      hoursWorked: hours,
      status: 'Submitted',
      submittedTime: formatTime(createdAt),
      remark: remark,
      tomorrow: tomorrow,
      reviewedBy: data['reviewedBy']?.toString(),
      photoUrl: effectivePhoto,
      createdAt: createdAt,
      updatedAt: updatedAt,
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'userId': userId ?? employeeId,
      'uid': userId ?? employeeId,
      'employeeId': employeeId,
      'employeeName': employeeName,
      'name': employeeName,
      'displayName': employeeName,
      'date': date,
      'project': project,
      'tasks': tasksCompleted,
      'remark': remark,
      'tomorrow': tomorrow,
      'hours': hoursWorked,
      if (reviewedBy != null) 'reviewedBy': reviewedBy,
      if (photoUrl != null && photoUrl!.isNotEmpty) 'photoUrl': photoUrl,
      'updatedAt': FieldValue.serverTimestamp(),
    };
  }

  static String generateInitials(String name) =>
      StringUtils.generateInitials(name);
}
