import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import '../core/constants/app_constants.dart';
import '../core/services/firestore_service.dart';
import '../models/task_item.dart';

class TaskRepository extends ChangeNotifier {
  final FirebaseFirestore? _firestore;
  final FirestoreService _firestoreService;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _subscription;

  List<TaskItem> _tasks = [];
  bool _isLoading = true;
  String? _errorMessage;
  String _searchQuery = '';
  String _statusFilter = 'All';
  Map<String, String> _employeeNameMap = {};
  Map<String, String> _employeePhotoMap = {};
  Set<String> _excludedAdminIds = {};
  Set<String> _excludedAdminNames = {};

  TaskRepository({
    FirebaseFirestore? firestore,
    FirestoreService? firestoreService,
  }) : _firestore =
           firestore ??
           (Firebase.apps.isNotEmpty ? FirebaseFirestore.instance : null),
       _firestoreService = firestoreService ?? FirestoreService() {
    if (Firebase.apps.isEmpty || _firestore == null) {
      _isLoading = false;
    } else {
      _initStream();
    }
  }

  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  String get searchQuery => _searchQuery;
  String get statusFilter => _statusFilter;
  Map<String, String> get employeePhotoMap => Map.unmodifiable(_employeePhotoMap);

  bool _isExcludedTask(TaskItem task) {
    if (_excludedAdminIds.contains(task.assignedEmployeeId)) return true;
    final lowerName = task.assignedEmployeeName.toLowerCase().trim();
    if (lowerName == 'admin' ||
        lowerName == 'super admin' ||
        lowerName == 'administrator' ||
        _excludedAdminNames.contains(lowerName)) {
      return true;
    }
    return false;
  }

  bool _isExcludedRaw({String? assigneeId, String? name, String? role}) {
    if (role != null) {
      final r = role.toLowerCase().trim();
      if (r == 'admin' || r == 'super_admin' || r == 'administrator') return true;
    }
    if (assigneeId != null && assigneeId.isNotEmpty && _excludedAdminIds.contains(assigneeId)) return true;
    if (name != null && name.isNotEmpty) {
      final lowerName = name.toLowerCase().trim();
      if (lowerName == 'admin' ||
          lowerName == 'super admin' ||
          lowerName == 'administrator' ||
          _excludedAdminNames.contains(lowerName)) {
        return true;
      }
    }
    return false;
  }

  void updateEmployeeNames(
    Map<String, String> map, [
    Map<String, String>? photoMap,
    Set<String>? excludedAdminIds,
    Set<String>? excludedAdminNames,
  ]) {
    _employeeNameMap = map;
    if (photoMap != null) {
      _employeePhotoMap = photoMap;
    }
    if (excludedAdminIds != null) {
      _excludedAdminIds = Set.from(excludedAdminIds);
    }
    if (excludedAdminNames != null) {
      _excludedAdminNames = Set.from(excludedAdminNames);
    }

    _tasks = _tasks
        .where((t) => !_isExcludedTask(t))
        .map((task) {
          final name = map[task.assignedEmployeeId] ?? task.assignedEmployeeName;
          final photo = _employeePhotoMap[task.assignedEmployeeId] ??
              _employeePhotoMap[name] ??
              task.photoUrl;
          return task.copyWith(
            assignedEmployeeName: name,
            initials: TaskItem.generateInitials(name),
            photoUrl: photo,
          );
        }).toList();
    notifyListeners();
  }

  List<TaskItem> get allTasks =>
      _tasks.where((t) => !_isExcludedTask(t)).toList();

  List<TaskItem> get tasks {
    return _tasks.where((task) {
      if (_isExcludedTask(task)) return false;

      final matchesSearch =
          _searchQuery.isEmpty ||
          task.title.toLowerCase().contains(_searchQuery.toLowerCase()) ||
          task.assignedEmployeeName.toLowerCase().contains(
            _searchQuery.toLowerCase(),
          ) ||
          task.project.toLowerCase().contains(_searchQuery.toLowerCase()) ||
          task.description.toLowerCase().contains(_searchQuery.toLowerCase());

      final matchesStatus =
          _statusFilter == 'All' ||
          task.status.toLowerCase() == _statusFilter.toLowerCase();

      return matchesSearch && matchesStatus;
    }).toList();
  }

  int get totalTasksCount => allTasks.length;
  int get completedTasksCount => allTasks.where((t) => t.isCompleted).length;
  int get pendingTasksCount => allTasks
      .where((t) => !t.isCompleted && t.status.toLowerCase() != 'completed')
      .length;
  int get totalPendingTasks => pendingTasksCount;

  int get dueTodayCount {
    final now = DateTime.now();
    final todayKey = FirestoreService.formatDateKey(now);
    return allTasks.where((t) => t.dueDate.contains(todayKey)).length;
  }

  void _initStream() {
    final fs = _firestore;
    if (Firebase.apps.isEmpty || fs == null) {
      _isLoading = false;
      notifyListeners();
      return;
    }

    _subscription?.cancel();
    _subscription = fs
        .collection(AppConstants.colTasks)
        .snapshots()
        .listen(
          (snapshot) {
            final list = <TaskItem>[];
            for (final doc in snapshot.docs) {
              final data = doc.data();
              final assignee =
                  (data['assignedTo'] ?? data['assignedEmployeeId'] ?? '')
                      .toString();
              final role = (data['role'] ?? data['userRole'] ?? '').toString();
              final resolvedName =
                  _employeeNameMap[assignee] ??
                  data['assignedEmployeeName']?.toString();

              if (_isExcludedRaw(assigneeId: assignee, name: resolvedName, role: role)) {
                continue;
              }

              final resolvedPhoto = data['photoUrl']?.toString() ??
                  _employeePhotoMap[assignee] ??
                  (resolvedName != null ? _employeePhotoMap[resolvedName] : null);

              final item = TaskItem.fromFirestore(doc, resolvedName, resolvedPhoto);
              if (!_isExcludedTask(item)) {
                list.add(item);
              }
            }

            list.sort((a, b) {
              final aTime =
                  a.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
              final bTime =
                  b.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
              return bTime.compareTo(aTime);
            });

            _tasks = list;
            _isLoading = false;
            _errorMessage = null;
            notifyListeners();
          },
          onError: (err) {
            debugPrint('[TaskRepository] Stream error: $err');
            _errorMessage = err.toString();
            _isLoading = false;
            notifyListeners();
          },
        );
  }

  void setSearchQuery(String q) {
    _searchQuery = q;
    notifyListeners();
  }

  void setStatusFilter(String s) {
    _statusFilter = s;
    notifyListeners();
  }

  /// Toggle task completion in Firestore
  Future<void> toggleTaskCompletion(String id) async {
    final fs = _firestore;
    if (fs == null || Firebase.apps.isEmpty) return;

    final task = _tasks.firstWhere(
      (t) => t.id == id,
      orElse: () => throw Exception('Task not found'),
    );
    final newCompleted = !task.isCompleted;
    final newStatus = newCompleted ? 'Completed' : 'Pending';

    try {
      await fs.collection(AppConstants.colTasks).doc(id).update({
        'isCompleted': newCompleted,
        'status': newStatus,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      debugPrint('[TaskRepository] Error toggling task: $e');
      rethrow;
    }
  }

  /// Add new task with notification to assigned employee
  Future<void> addTask(TaskItem task) async {
    try {
      final resolvedName = task.assignedEmployeeName.isNotEmpty
          ? task.assignedEmployeeName
          : (_employeeNameMap[task.assignedEmployeeId] ?? '');
      await _firestoreService.createTaskWithNotification(
        title: task.title,
        project: task.project,
        description: task.description,
        priority: task.priority,
        assignedToUid: task.assignedEmployeeId,
        assignedToName: resolvedName.isNotEmpty ? resolvedName : null,
        assignedByUid: task.assignedByUid ?? 'admin',
        assignedByName: task.assignedBy ?? 'Admin',
        dueDate: task.dueDate,
      );
    } catch (e) {
      debugPrint('[TaskRepository] Error adding task: $e');
      rethrow;
    }
  }

  /// Update full task details in Firestore
  Future<void> updateTask(TaskItem task) async {
    final fs = _firestore;
    if (fs == null || Firebase.apps.isEmpty) return;

    try {
      final resolvedName = task.assignedEmployeeName.isNotEmpty
          ? task.assignedEmployeeName
          : (_employeeNameMap[task.assignedEmployeeId] ?? '');
      await fs.collection(AppConstants.colTasks).doc(task.id).update({
        'title': task.title.trim(),
        'project': task.project.trim().isNotEmpty ? task.project.trim() : 'General',
        'description': task.description.trim(),
        'priority': task.priority,
        'status': task.status,
        'isCompleted': task.status.toLowerCase() == 'completed' || task.isCompleted,
        'assignedTo': task.assignedEmployeeId.trim(),
        'assignedEmployeeId': task.assignedEmployeeId.trim(),
        if (resolvedName.isNotEmpty) 'assignedEmployeeName': resolvedName,
        if (resolvedName.isNotEmpty) 'assignedToName': resolvedName,
        'dueDate': task.dueDate.trim(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      debugPrint('[TaskRepository] Error updating task: $e');
      rethrow;
    }
  }

  /// Update task status in Firestore
  Future<void> updateTaskStatus(String id, String newStatus) async {
    final fs = _firestore;
    if (fs == null || Firebase.apps.isEmpty) return;

    try {
      await fs.collection(AppConstants.colTasks).doc(id).update({
        'status': newStatus,
        'isCompleted': newStatus.toLowerCase() == 'completed',
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      debugPrint('[TaskRepository] Error updating task status: $e');
      rethrow;
    }
  }

  /// Delete task from Firestore
  Future<void> deleteTask(String id) async {
    final fs = _firestore;
    if (fs == null || Firebase.apps.isEmpty) return;

    try {
      await fs.collection(AppConstants.colTasks).doc(id).delete();
    } catch (e) {
      debugPrint('[TaskRepository] Error deleting task: $e');
      rethrow;
    }
  }

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }
}
