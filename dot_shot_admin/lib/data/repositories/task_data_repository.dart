import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import '../../core/constants/app_constants.dart';
import '../../core/exceptions/app_exception.dart';
import '../../core/services/firestore_service.dart';
import '../../core/services/logger_service.dart';
import '../../models/task_item.dart';

/// Stateless Firestore repository for Tasks.
///
/// Uses bounded real-time reads, enforces admin/manager authorization,
/// validates assignee UIDs, and preserves compatibility with the companion
/// employee app's Firestore fields (`assignedTo`, `assignedToUid`,
/// `assignedEmployeeId`).
class TaskDataRepository {
  final FirebaseFirestore? _firestoreOverride;
  final FirestoreService? _firestoreServiceOverride;

  TaskDataRepository({
    FirebaseFirestore? firestore,
    FirestoreService? firestoreService,
  })  : _firestoreOverride = firestore,
        _firestoreServiceOverride = firestoreService;

  FirebaseFirestore? get _firestore =>
      _firestoreOverride ??
      (Firebase.apps.isNotEmpty ? FirebaseFirestore.instance : null);

  FirestoreService get _firestoreService =>
      _firestoreServiceOverride ?? FirestoreService.to;

  bool get hasFirestore => _firestore != null;

  static bool canManageTasks(String? role) {
    final r = (role ?? '').toLowerCase().trim();
    return r == AppConstants.roleAdmin ||
        r == AppConstants.roleManager ||
        r == 'super_admin';
  }

  /// Bounded real-time stream of tasks.
  /// Sorts client-side so legacy task documents without `createdAt` remain visible.
  Stream<QuerySnapshot<Map<String, dynamic>>> streamTasks({int limit = 300}) {
    final fs = _firestore;
    if (fs == null) {
      return const Stream.empty();
    }
    return fs
        .collection(AppConstants.colTasks)
        .limit(limit)
        .snapshots();
  }

  void _requireManagePermission(String actorRole) {
    if (!canManageTasks(actorRole)) {
      throw AppException.permissionDenied(
        'Only authorized administrators or managers can modify tasks.',
      );
    }
  }

  void _validateTaskInput({
    required String title,
    required String assignedEmployeeId,
    required String dueDate,
  }) {
    if (title.trim().isEmpty) {
      throw AppException.validation('Task title is required.');
    }
    if (assignedEmployeeId.trim().isEmpty) {
      throw AppException.validation('Please assign this task to an employee.');
    }
    if (dueDate.trim().isEmpty) {
      throw AppException.validation('Please provide a due date.');
    }
  }

  /// Creates a task and sends an in-app notification + Spark push job.
  Future<String> addTask({
    required TaskItem task,
    required String actorUid,
    required String actorName,
    required String actorRole,
  }) async {
    _requireManagePermission(actorRole);
    _validateTaskInput(
      title: task.title,
      assignedEmployeeId: task.assignedEmployeeId,
      dueDate: task.dueDate,
    );

    try {
      final taskId = await _firestoreService.createTaskWithNotification(
        title: task.title.trim(),
        project:
            task.project.trim().isNotEmpty ? task.project.trim() : 'General',
        description: task.description.trim(),
        priority: task.priority,
        assignedToUid: task.assignedEmployeeId.trim(),
        assignedToName: task.assignedEmployeeName.trim().isNotEmpty
            ? task.assignedEmployeeName.trim()
            : null,
        assignedByUid: actorUid.trim().isNotEmpty ? actorUid.trim() : 'admin',
        assignedByName:
            actorName.trim().isNotEmpty ? actorName.trim() : 'Administrator',
        dueDate: task.dueDate.trim(),
      );
      LoggerService.info(
        'TaskRepo',
        'Created task ${LoggerService.redact(taskId)}.',
      );
      return taskId;
    } catch (e) {
      LoggerService.error('TaskRepo', 'Error adding task', e);
      rethrow;
    }
  }

  /// Updates an existing task without overwriting ownership (`assignedByUid`)
  /// or deleting any unrelated employee/report records.
  Future<void> updateTask({
    required TaskItem task,
    required String actorRole,
  }) async {
    _requireManagePermission(actorRole);
    if (task.id.trim().isEmpty) {
      throw AppException.validation('Invalid task ID.');
    }
    _validateTaskInput(
      title: task.title,
      assignedEmployeeId: task.assignedEmployeeId,
      dueDate: task.dueDate,
    );

    final fs = _firestore;
    if (fs == null) {
      throw AppException.network('Database unavailable. Please try again.');
    }

    final resolvedUid = task.assignedEmployeeId.trim();
    final resolvedName = task.assignedEmployeeName.trim();
    final isDone =
        task.status.toLowerCase().trim() == 'completed' || task.isCompleted;
    final normalizedStatus = isDone ? 'Completed' : task.status;

    try {
      await fs.collection(AppConstants.colTasks).doc(task.id).update({
        'title': task.title.trim(),
        'project':
            task.project.trim().isNotEmpty ? task.project.trim() : 'General',
        'description': task.description.trim(),
        'priority': task.priority,
        'status': normalizedStatus,
        'isCompleted': isDone,
        'assignedTo': resolvedUid,
        'assignedToUid': resolvedUid,
        'assignedEmployeeId': resolvedUid,
        if (resolvedName.isNotEmpty) 'assignedEmployeeName': resolvedName,
        if (resolvedName.isNotEmpty) 'assignedToName': resolvedName,
        if (resolvedName.isNotEmpty) 'assigneeName': resolvedName,
        if (resolvedName.isNotEmpty) 'employeeName': resolvedName,
        'dueDate': task.dueDate.trim(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
      LoggerService.info(
        'TaskRepo',
        'Updated task ${LoggerService.redact(task.id)}.',
      );
    } catch (e) {
      LoggerService.error('TaskRepo', 'Error updating task', e);
      rethrow;
    }
  }

  /// Updates only the task status and completion flag.
  Future<void> updateTaskStatus({
    required String id,
    required String newStatus,
    required String actorRole,
  }) async {
    _requireManagePermission(actorRole);
    const allowed = {'Pending', 'In Progress', 'Completed'};
    if (!allowed.contains(newStatus)) {
      throw AppException.validation('Invalid task status: $newStatus.');
    }

    final fs = _firestore;
    if (fs == null) {
      throw AppException.network('Database unavailable. Please try again.');
    }

    try {
      await fs.collection(AppConstants.colTasks).doc(id).update({
        'status': newStatus,
        'isCompleted': newStatus == 'Completed',
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      LoggerService.error('TaskRepo', 'Error updating task status', e);
      rethrow;
    }
  }

  /// Toggles task completion state.
  Future<void> toggleTaskCompletion({
    required TaskItem task,
    required String actorRole,
  }) async {
    final nextStatus = task.isCompleted ? 'Pending' : 'Completed';
    await updateTaskStatus(
      id: task.id,
      newStatus: nextStatus,
      actorRole: actorRole,
    );
  }

  /// Deletes only the specified task document.
  Future<void> deleteTask({
    required String id,
    required String actorRole,
  }) async {
    _requireManagePermission(actorRole);
    if (id.trim().isEmpty) {
      throw AppException.validation('Invalid task ID.');
    }

    final fs = _firestore;
    if (fs == null) {
      throw AppException.network('Database unavailable. Please try again.');
    }

    try {
      await fs.collection(AppConstants.colTasks).doc(id).delete();
      LoggerService.info(
        'TaskRepo',
        'Deleted task ${LoggerService.redact(id)}.',
      );
    } catch (e) {
      LoggerService.error('TaskRepo', 'Error deleting task', e);
      rethrow;
    }
  }
}
