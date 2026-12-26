import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:get/get.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/exceptions/app_exception.dart';
import '../../../core/services/auth_service.dart';
import '../../../core/services/logger_service.dart';
import '../../../core/utils/string_utils.dart';
import '../../../data/providers/shared_firestore_streams.dart';
import '../../../data/repositories/task_data_repository.dart';
import '../../../models/employee.dart';
import '../../../models/task_item.dart';

/// Pure GetX controller for the Tasks module.
///
/// Reuses [SharedFirestoreStreams.usersSnapshot] for employee lookup and name/photo
/// resolution (zero duplicate listeners on `users`), keeps a single bounded
/// subscription on `tasks`, prevents duplicate submissions, and surfaces real
/// error states instead of swallowing exceptions.
class TaskController extends GetxController {
  final TaskDataRepository repository;
  final SharedFirestoreStreams? sharedStreams;
  final String Function()? currentUserUidProvider;
  final String Function()? currentUserNameProvider;
  final String Function()? currentUserRoleProvider;
  final bool autoStartStreams;

  TaskController({
    required this.repository,
    this.sharedStreams,
    this.currentUserUidProvider,
    this.currentUserNameProvider,
    this.currentUserRoleProvider,
    this.autoStartStreams = true,
  });

  static TaskController get to => Get.find<TaskController>();

  final RxBool isLoading = true.obs;
  final RxnString errorMessage = RxnString();
  final RxBool isSubmitting = false.obs;

  final RxList<TaskItem> allTasks = <TaskItem>[].obs;
  final RxList<Employee> employees = <Employee>[].obs;
  final RxString searchQuery = ''.obs;
  final RxString statusFilter = 'All'.obs;
  final RxString priorityFilter = 'All'.obs;
  final RxString sortBy = 'Newest'.obs;
  final RxSet<String> busyIds = <String>{}.obs;

  final Map<String, String> _employeeNameMap = <String, String>{};
  final Map<String, String> _employeePhotoMap = <String, String>{};
  final Set<String> _excludedAdminIds = <String>{};
  final Set<String> _excludedAdminNames = <String>{};

  QuerySnapshot<Map<String, dynamic>>? _latestTasksSnapshot;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _tasksSubscription;
  final List<Worker> _workers = <Worker>[];

  String get _actorUid {
    if (currentUserUidProvider != null) return currentUserUidProvider!();
    if (Get.isRegistered<AuthService>()) {
      return AuthService.to.currentUser?.id ?? '';
    }
    return '';
  }

  String get _actorName {
    if (currentUserNameProvider != null) return currentUserNameProvider!();
    if (Get.isRegistered<AuthService>()) {
      return AuthService.to.currentUser?.name ?? 'Administrator';
    }
    return 'Administrator';
  }

  String get _actorRole {
    if (currentUserRoleProvider != null) return currentUserRoleProvider!();
    if (Get.isRegistered<AuthService>()) {
      return AuthService.to.currentUser?.role ?? AppConstants.roleEmployee;
    }
    return AppConstants.roleEmployee;
  }

  bool get canManageTasks => TaskDataRepository.canManageTasks(_actorRole);

  int get totalTasksCount => allTasks.length;
  int get completedTasksCount => allTasks.where((t) => t.isCompleted).length;
  int get pendingTasksCount => allTasks
      .where((t) => !t.isCompleted && t.status.toLowerCase() != 'completed')
      .length;
  int get overdueTasksCount => allTasks.where((t) => t.isOverdue).length;

  List<TaskItem> get filteredTasks {
    final q = searchQuery.value.trim().toLowerCase();
    final status = statusFilter.value.toLowerCase().trim();
    final priority = priorityFilter.value.toLowerCase().trim();

    final list = allTasks.where((task) {
      final matchesSearch = q.isEmpty ||
          task.title.toLowerCase().contains(q) ||
          task.assignedEmployeeName.toLowerCase().contains(q) ||
          task.project.toLowerCase().contains(q) ||
          task.description.toLowerCase().contains(q);

      final matchesStatus =
          status == 'all' || task.status.toLowerCase().trim() == status;

      final matchesPriority =
          priority == 'all' || task.priority.toLowerCase().trim() == priority;

      return matchesSearch && matchesStatus && matchesPriority;
    }).toList();

    switch (sortBy.value) {
      case 'Priority':
        int rank(String p) {
          switch (p.toLowerCase().trim()) {
            case 'urgent':
              return 0;
            case 'high':
              return 1;
            case 'medium':
              return 2;
            case 'low':
              return 3;
            default:
              return 4;
          }
        }
        list.sort((a, b) => rank(a.priority).compareTo(rank(b.priority)));
        break;
      case 'Title':
        list.sort(
          (a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()),
        );
        break;
      case 'Due Date':
        list.sort((a, b) => a.dueDate.compareTo(b.dueDate));
        break;
      case 'Newest':
      default:
        list.sort((a, b) {
          final aTime = a.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
          final bTime = b.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
          return bTime.compareTo(aTime);
        });
        break;
    }

    return list;
  }

  @override
  void onInit() {
    super.onInit();
    if (autoStartStreams) {
      _attachSharedWorkers();
      _subscribeTasks();
    }
  }

  void _attachSharedWorkers() {
    final shared = sharedStreams;
    if (shared == null) return;

    shared.start();
    if (shared.usersSnapshot.value != null) {
      _processUsersSnapshot(shared.usersSnapshot.value!);
    }
    _workers.add(
      ever<QuerySnapshot<Map<String, dynamic>>?>(shared.usersSnapshot, (snap) {
        if (snap != null) _processUsersSnapshot(snap);
      }),
    );
  }

  void _subscribeTasks() {
    if (!repository.hasFirestore) {
      isLoading.value = false;
      return;
    }

    _tasksSubscription?.cancel();
    _tasksSubscription = repository.streamTasks().listen(
      (snapshot) {
        _latestTasksSnapshot = snapshot;
        _processTasksSnapshot(snapshot);
      },
      onError: (Object err) {
        LoggerService.error('TaskController', 'Task stream error', err);
        errorMessage.value = 'Failed to load tasks. Please try again.';
        isLoading.value = false;
      },
    );
  }

  void _processUsersSnapshot(QuerySnapshot<Map<String, dynamic>> snap) {
    _excludedAdminIds.clear();
    _excludedAdminNames.clear();
    _employeeNameMap.clear();
    _employeePhotoMap.clear();

    final empList = <Employee>[];
    for (final doc in snap.docs) {
      final data = doc.data();
      final role =
          (data['role'] ?? data['userRole'] ?? AppConstants.roleEmployee)
              .toString()
              .toLowerCase()
              .trim();
      final empId =
          (data['empId'] ?? data['employeeId'] ?? '').toString().trim();
      final name =
          (data['Username'] ?? data['username'] ?? data['name'] ?? '')
              .toString()
              .trim();
      final photo = (data['photoUrl'] ??
              data['photoURL'] ??
              data['profileImage'] ??
              data['avatarPath'] ??
              '')
          .toString()
          .trim();

      if (role == AppConstants.roleAdmin ||
          role == AppConstants.roleManager ||
          role == 'super_admin' ||
          role == 'administrator') {
        _excludedAdminIds.add(doc.id);
        if (empId.isNotEmpty) _excludedAdminIds.add(empId);
        if (name.isNotEmpty) _excludedAdminNames.add(name.toLowerCase());
        continue;
      }

      if (StringUtils.isExcludedEmployee(
        uid: doc.id,
        employeeId: empId,
        name: name,
      )) {
        continue;
      }

      if (name.isNotEmpty) {
        _employeeNameMap[doc.id] = name;
        if (empId.isNotEmpty) _employeeNameMap[empId] = name;
      }
      if (photo.isNotEmpty) {
        _employeePhotoMap[doc.id] = photo;
        if (empId.isNotEmpty) _employeePhotoMap[empId] = photo;
      }

      empList.add(Employee.fromFirestore(doc));
    }

    empList.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    employees.assignAll(empList);

    if (_latestTasksSnapshot != null) {
      _processTasksSnapshot(_latestTasksSnapshot!);
    }
  }

  void _processTasksSnapshot(QuerySnapshot<Map<String, dynamic>> snapshot) {
    final list = <TaskItem>[];

    for (final doc in snapshot.docs) {
      final data = doc.data();
      final assignee = (data['assignedToUid'] ??
              data['assignedTo'] ??
              data['assignedEmployeeId'] ??
              '')
          .toString()
          .trim();
      final role = (data['role'] ?? data['userRole'] ?? '').toString();
      final resolvedName = _employeeNameMap[assignee] ??
          data['assignedEmployeeName']?.toString() ??
          data['assignedToName']?.toString();

      if (_isExcludedRaw(
        assigneeId: assignee,
        name: resolvedName,
        role: role,
      )) {
        continue;
      }

      final resolvedPhoto = data['photoUrl']?.toString() ??
          _employeePhotoMap[assignee] ??
          (resolvedName != null ? _employeePhotoMap[resolvedName] : null);

      final item = TaskItem.fromFirestore(doc, resolvedName, resolvedPhoto);
      list.add(item);
    }

    list.sort((a, b) {
      final aTime = a.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
      final bTime = b.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
      return bTime.compareTo(aTime);
    });

    allTasks.assignAll(list);
    errorMessage.value = null;
    isLoading.value = false;
  }

  bool _isExcludedRaw({String? assigneeId, String? name, String? role}) {
    if (role != null) {
      final r = role.toLowerCase().trim();
      if (r == 'admin' || r == 'super_admin' || r == 'administrator') {
        return true;
      }
    }
    if (assigneeId != null &&
        assigneeId.isNotEmpty &&
        _excludedAdminIds.contains(assigneeId)) {
      return true;
    }
    if (name != null && name.isNotEmpty) {
      final lower = name.toLowerCase().trim();
      if (lower == 'admin' ||
          lower == 'super admin' ||
          lower == 'administrator' ||
          _excludedAdminNames.contains(lower)) {
        return true;
      }
    }
    return false;
  }

  void setSearchQuery(String query) => searchQuery.value = query;
  void setStatusFilter(String status) => statusFilter.value = status;
  void setPriorityFilter(String priority) => priorityFilter.value = priority;
  void setSortBy(String value) => sortBy.value = value;

  void resetFilters() {
    searchQuery.value = '';
    statusFilter.value = 'All';
    priorityFilter.value = 'All';
    sortBy.value = 'Newest';
  }

  Future<void> refreshTasks() async {
    errorMessage.value = null;
    if (repository.hasFirestore) {
      isLoading.value = allTasks.isEmpty;
      _subscribeTasks();
    }
  }

  String? _validateAssigneeUid(String assigneeUid, {String? existingTaskUid}) {
    final trimmed = assigneeUid.trim();
    if (trimmed.isEmpty) {
      return 'Please select an employee to assign this task.';
    }
    if (employees.isNotEmpty) {
      final matchesDirectory = employees.any(
        (e) =>
            (e.uid.isNotEmpty && e.uid == trimmed) ||
            (e.id.isNotEmpty && e.id == trimmed),
      );
      final preservesExisting =
          existingTaskUid != null && existingTaskUid.trim() == trimmed;
      if (!matchesDirectory && !preservesExisting) {
        return 'Selected employee UID is invalid or no longer active.';
      }
    }
    return null;
  }

  Future<({bool ok, String message})> addTask(TaskItem task) async {
    if (isSubmitting.value) {
      return (ok: false, message: 'A task request is already in progress.');
    }
    if (!canManageTasks) {
      return (
        ok: false,
        message: 'Only authorized administrators or managers can create tasks.',
      );
    }

    final assigneeError = _validateAssigneeUid(task.assignedEmployeeId);
    if (assigneeError != null) {
      return (ok: false, message: assigneeError);
    }

    isSubmitting.value = true;
    try {
      final createdId = await repository.addTask(
        task: task,
        actorUid: _actorUid,
        actorName: _actorName,
        actorRole: _actorRole,
      );

      if (!repository.hasFirestore) {
        allTasks.insert(
          0,
          task.copyWith(
            id: createdId,
            assignedBy: _actorName,
            assignedByUid: _actorUid,
            createdAt: DateTime.now(),
          ),
        );
      }

      return (ok: true, message: 'Task "${task.title}" assigned successfully.');
    } on AppException catch (e) {
      return (ok: false, message: e.message);
    } catch (e) {
      return (ok: false, message: 'Failed to create task: $e');
    } finally {
      isSubmitting.value = false;
    }
  }

  Future<({bool ok, String message})> updateTask(TaskItem task) async {
    if (isSubmitting.value || busyIds.contains(task.id)) {
      return (ok: false, message: 'This task is already being updated.');
    }
    if (!canManageTasks) {
      return (
        ok: false,
        message: 'Only authorized administrators or managers can edit tasks.',
      );
    }

    final existing = allTasks.firstWhereOrNull((t) => t.id == task.id);
    final assigneeError = _validateAssigneeUid(
      task.assignedEmployeeId,
      existingTaskUid: existing?.assignedEmployeeId,
    );
    if (assigneeError != null) {
      return (ok: false, message: assigneeError);
    }

    isSubmitting.value = true;
    busyIds.add(task.id);
    try {
      await repository.updateTask(
        task: task,
        actorRole: _actorRole,
      );

      if (!repository.hasFirestore) {
        final idx = allTasks.indexWhere((t) => t.id == task.id);
        if (idx >= 0) {
          allTasks[idx] = task.copyWith(
            isCompleted: task.status.toLowerCase().trim() == 'completed',
            updatedAt: DateTime.now(),
          );
        }
      }

      return (ok: true, message: 'Task "${task.title}" updated successfully.');
    } on AppException catch (e) {
      return (ok: false, message: e.message);
    } catch (e) {
      return (ok: false, message: 'Failed to update task: $e');
    } finally {
      busyIds.remove(task.id);
      isSubmitting.value = false;
    }
  }

  Future<({bool ok, String message})> toggleTaskCompletion(
    TaskItem task,
  ) async {
    if (busyIds.contains(task.id)) {
      return (ok: false, message: 'This task is already being updated.');
    }
    if (!canManageTasks) {
      return (
        ok: false,
        message: 'Only authorized administrators or managers can update tasks.',
      );
    }

    busyIds.add(task.id);
    try {
      await repository.toggleTaskCompletion(
        task: task,
        actorRole: _actorRole,
      );

      final nextStatus = task.isCompleted ? 'Pending' : 'Completed';
      if (!repository.hasFirestore) {
        final idx = allTasks.indexWhere((t) => t.id == task.id);
        if (idx >= 0) {
          allTasks[idx] = allTasks[idx].copyWith(
            status: nextStatus,
            isCompleted: nextStatus == 'Completed',
            updatedAt: DateTime.now(),
          );
        }
      }

      return (
        ok: true,
        message: 'Task marked as ${nextStatus.toLowerCase()}.',
      );
    } on AppException catch (e) {
      return (ok: false, message: e.message);
    } catch (e) {
      return (ok: false, message: 'Failed to update task status: $e');
    } finally {
      busyIds.remove(task.id);
    }
  }

  Future<({bool ok, String message})> updateTaskStatus(
    TaskItem task,
    String newStatus,
  ) async {
    if (busyIds.contains(task.id)) {
      return (ok: false, message: 'This task is already being updated.');
    }
    if (!canManageTasks) {
      return (
        ok: false,
        message: 'Only authorized administrators or managers can update tasks.',
      );
    }

    busyIds.add(task.id);
    try {
      await repository.updateTaskStatus(
        id: task.id,
        newStatus: newStatus,
        actorRole: _actorRole,
      );

      if (!repository.hasFirestore) {
        final idx = allTasks.indexWhere((t) => t.id == task.id);
        if (idx >= 0) {
          allTasks[idx] = allTasks[idx].copyWith(
            status: newStatus,
            isCompleted: newStatus == 'Completed',
            updatedAt: DateTime.now(),
          );
        }
      }

      return (ok: true, message: 'Task status changed to $newStatus.');
    } on AppException catch (e) {
      return (ok: false, message: e.message);
    } catch (e) {
      return (ok: false, message: 'Failed to change task status: $e');
    } finally {
      busyIds.remove(task.id);
    }
  }

  Future<({bool ok, String message})> deleteTask(TaskItem task) async {
    if (busyIds.contains(task.id)) {
      return (ok: false, message: 'This task is already being updated.');
    }
    if (!canManageTasks) {
      return (
        ok: false,
        message: 'Only authorized administrators or managers can delete tasks.',
      );
    }

    busyIds.add(task.id);
    try {
      await repository.deleteTask(
        id: task.id,
        actorRole: _actorRole,
      );

      if (!repository.hasFirestore) {
        allTasks.removeWhere((t) => t.id == task.id);
      }

      return (ok: true, message: 'Task "${task.title}" deleted.');
    } on AppException catch (e) {
      return (ok: false, message: e.message);
    } catch (e) {
      return (ok: false, message: 'Failed to delete task: $e');
    } finally {
      busyIds.remove(task.id);
    }
  }

  void seedForTesting({
    List<TaskItem>? tasks,
    List<Employee>? employeeList,
    bool loading = false,
    String? error,
  }) {
    if (tasks != null) allTasks.assignAll(tasks);
    if (employeeList != null) employees.assignAll(employeeList);
    isLoading.value = loading;
    errorMessage.value = error;
  }

  @override
  void onClose() {
    _tasksSubscription?.cancel();
    for (final w in _workers) {
      w.dispose();
    }
    _workers.clear();
    super.onClose();
  }
}
