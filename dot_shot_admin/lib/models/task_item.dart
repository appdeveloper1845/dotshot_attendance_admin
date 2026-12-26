import 'package:cloud_firestore/cloud_firestore.dart';
import '../core/services/firestore_service.dart';
import '../core/utils/string_utils.dart';
import 'employee.dart';

class TaskItem {
  final String id;
  final String title;
  final String project;
  final String description;
  final String assignedEmployeeId;
  final String assignedEmployeeName;
  final String initials;
  final String dueDate;
  final String status; // 'Pending', 'In Progress', 'Completed'
  final String priority; // 'High', 'Medium', 'Low'
  final bool isCompleted;
  final String? assignedBy;
  final String? assignedByUid;
  final String? photoUrl;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  const TaskItem({
    required this.id,
    required this.title,
    this.project = 'General',
    this.description = '',
    required this.assignedEmployeeId,
    required this.assignedEmployeeName,
    required this.initials,
    required this.dueDate,
    required this.status,
    this.priority = 'Medium',
    this.isCompleted = false,
    this.assignedBy = 'Admin',
    this.assignedByUid,
    this.photoUrl,
    this.createdAt,
    this.updatedAt,
  });

  bool isOverdueAt(DateTime referenceDate) {
    if (isCompleted || status.toLowerCase().trim() == 'completed') {
      return false;
    }
    final raw = dueDate.trim();
    if (raw.isEmpty || raw.toLowerCase() == 'no due date') return false;

    final isoMatch = RegExp(r'(\d{4})-(\d{2})-(\d{2})').firstMatch(raw);
    if (isoMatch != null) {
      final year = int.tryParse(isoMatch.group(1)!);
      final month = int.tryParse(isoMatch.group(2)!);
      final day = int.tryParse(isoMatch.group(3)!);
      if (year != null && month != null && day != null) {
        final due = DateTime(year, month, day);
        final today = DateTime(
          referenceDate.year,
          referenceDate.month,
          referenceDate.day,
        );
        return due.isBefore(today);
      }
    }
    return false;
  }

  bool get isOverdue => isOverdueAt(DateTime.now());

  TaskItem copyWith({
    String? id,
    String? title,
    String? project,
    String? description,
    String? assignedEmployeeId,
    String? assignedEmployeeName,
    String? initials,
    String? dueDate,
    String? status,
    String? priority,
    bool? isCompleted,
    String? assignedBy,
    String? assignedByUid,
    String? photoUrl,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return TaskItem(
      id: id ?? this.id,
      title: title ?? this.title,
      project: project ?? this.project,
      description: description ?? this.description,
      assignedEmployeeId: assignedEmployeeId ?? this.assignedEmployeeId,
      assignedEmployeeName: assignedEmployeeName ?? this.assignedEmployeeName,
      initials: initials ?? this.initials,
      dueDate: dueDate ?? this.dueDate,
      status: status ?? this.status,
      priority: priority ?? this.priority,
      isCompleted: isCompleted ?? this.isCompleted,
      assignedBy: assignedBy ?? this.assignedBy,
      assignedByUid: assignedByUid ?? this.assignedByUid,
      photoUrl: photoUrl ?? this.photoUrl,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  factory TaskItem.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc, [
    String? resolvedAssigneeName,
    String? resolvedPhotoUrl,
  ]) {
    final data = doc.data() ?? {};
    final docId = doc.id;

    final title = (data['title'] ?? 'Task').toString();
    final project = (data['project'] ?? 'General').toString();
    final desc = (data['description'] ?? '').toString();
    final priority = (data['priority'] ?? 'Medium').toString();
    final status = (data['status'] ?? 'Pending').toString();
    final isDone = status.toLowerCase() == 'completed' || data['isCompleted'] == true;

    final assignedTo = (data['assignedToUid'] ??
            data['assignedTo'] ??
            data['assignedEmployeeId'] ??
            '')
        .toString()
        .trim();

    String extractAssigneeName() {
      if (resolvedAssigneeName != null &&
          resolvedAssigneeName.trim().isNotEmpty &&
          resolvedAssigneeName.trim().toLowerCase() != 'unassigned' &&
          resolvedAssigneeName.trim().toLowerCase() != 'team member') {
        return resolvedAssigneeName.trim();
      }
      final candidates = [
        data['assignedEmployeeName'],
        data['assignedToName'],
        data['assigneeName'],
        data['employeeName'],
        data['name'],
        data['Username'],
        data['username'],
        data['displayName'],
      ];
      for (final c in candidates) {
        if (c != null) {
          final s = c.toString().trim();
          if (s.isNotEmpty &&
              s.toLowerCase() != 'team member' &&
              s.toLowerCase() != 'unassigned' &&
              s.toLowerCase() != 'null') {
            return s;
          }
        }
      }
      return assignedTo.isNotEmpty ? assignedTo : 'Team member';
    }

    final rawAssigneeName = extractAssigneeName();
    final assigneeName = Employee.cleanNameOf(rawAssigneeName);
    final dueDate = (data['dueDate'] ?? 'No Due Date').toString();

    final createdAt = FirestoreService.parseDateTime(data['createdAt']);
    final updatedAt = FirestoreService.parseDateTime(data['updatedAt']);

    final rawPhoto = (data['photoUrl'] ??
            data['photoURL'] ??
            data['profileImage'] ??
            data['profile_image'] ??
            data['imageUrl'] ??
            data['photo'])
        ?.toString()
        .trim();
    final effectivePhoto = resolvedPhotoUrl ??
        ((rawPhoto != null && rawPhoto.isNotEmpty) ? rawPhoto : null);

    return TaskItem(
      id: docId,
      title: title,
      project: project,
      description: desc,
      assignedEmployeeId: assignedTo,
      assignedEmployeeName: assigneeName.isNotEmpty ? assigneeName : 'Team member',
      initials: StringUtils.generateInitials(assigneeName),
      dueDate: dueDate,
      status: status,
      priority: priority,
      isCompleted: isDone,
      assignedBy: data['assignedBy']?.toString() ?? 'Admin',
      assignedByUid: data['assignedByUid']?.toString(),
      photoUrl: effectivePhoto,
      createdAt: createdAt,
      updatedAt: updatedAt,
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'title': title,
      'project': project,
      'description': description,
      'priority': priority,
      'status': status,
      'assignedTo': assignedEmployeeId,
      'assignedToUid': assignedEmployeeId,
      'assignedEmployeeId': assignedEmployeeId,
      'assignedEmployeeName': assignedEmployeeName,
      'assignedToName': assignedEmployeeName,
      'assignedBy': assignedBy ?? 'Admin',
      if (assignedByUid != null) 'assignedByUid': assignedByUid,
      if (photoUrl != null && photoUrl!.isNotEmpty) 'photoUrl': photoUrl,
      'dueDate': dueDate,
      'isCompleted': isCompleted,
      'updatedAt': FieldValue.serverTimestamp(),
    };
  }

  static String generateInitials(String name) =>
      StringUtils.generateInitials(name);
}
