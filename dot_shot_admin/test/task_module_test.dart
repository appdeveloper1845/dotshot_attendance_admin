import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:dot_shot_admin/core/exceptions/app_exception.dart';
import 'package:dot_shot_admin/data/repositories/task_data_repository.dart';
import 'package:dot_shot_admin/features/tasks/bindings/task_binding.dart';
import 'package:dot_shot_admin/features/tasks/controllers/task_controller.dart';
import 'package:dot_shot_admin/features/tasks/screens/tasks_screen.dart';
import 'package:dot_shot_admin/features/tasks/widgets/add_task_dialog.dart';
import 'package:dot_shot_admin/models/employee.dart';
import 'package:dot_shot_admin/models/task_item.dart';

class _FakeTaskDataRepository extends TaskDataRepository {
  final List<TaskItem> added = [];
  final List<TaskItem> updated = [];
  final List<String> deleted = [];
  final List<({String id, String status})> statusChanges = [];
  Completer<void>? gate;
  bool shouldFail = false;

  @override
  bool get hasFirestore => false;

  @override
  Future<String> addTask({
    required TaskItem task,
    required String actorUid,
    required String actorName,
    required String actorRole,
  }) async {
    if (!TaskDataRepository.canManageTasks(actorRole)) {
      throw AppException.permissionDenied('Unauthorized');
    }
    if (shouldFail) throw AppException.network('Network down');
    if (gate != null) await gate!.future;
    added.add(task);
    return 'tsk-${added.length}';
  }

  @override
  Future<void> updateTask({
    required TaskItem task,
    required String actorRole,
  }) async {
    if (!TaskDataRepository.canManageTasks(actorRole)) {
      throw AppException.permissionDenied('Unauthorized');
    }
    if (shouldFail) throw AppException.network('Update failed');
    updated.add(task);
  }

  @override
  Future<void> updateTaskStatus({
    required String id,
    required String newStatus,
    required String actorRole,
  }) async {
    if (!TaskDataRepository.canManageTasks(actorRole)) {
      throw AppException.permissionDenied('Unauthorized');
    }
    if (shouldFail) throw AppException.network('Status failed');
    statusChanges.add((id: id, status: newStatus));
  }

  @override
  Future<void> deleteTask({
    required String id,
    required String actorRole,
  }) async {
    if (!TaskDataRepository.canManageTasks(actorRole)) {
      throw AppException.permissionDenied('Unauthorized');
    }
    if (shouldFail) throw AppException.network('Delete failed');
    deleted.add(id);
  }
}

Employee _emp({required String uid, required String id, required String name}) =>
    Employee(
      uid: uid,
      id: id,
      name: name,
      email: '${name.toLowerCase().replaceAll(' ', '')}@dotshot.in',
      phoneNumber: '9999999999',
      department: 'Engineering',
      faceIdStatus: 'Registered',
      status: 'Active',
      initials: Employee.generateInitials(name),
    );

TaskItem _task({
  required String id,
  required String title,
  required String assigneeId,
  required String assigneeName,
  String dueDate = '2099-01-01',
  String status = 'Pending',
  String priority = 'High',
  bool isCompleted = false,
}) =>
    TaskItem(
      id: id,
      title: title,
      project: 'DotShot App',
      description: 'Complete milestone',
      assignedEmployeeId: assigneeId,
      assignedEmployeeName: assigneeName,
      initials: TaskItem.generateInitials(assigneeName),
      dueDate: dueDate,
      status: status,
      priority: priority,
      isCompleted: isCompleted,
      createdAt: DateTime(2026, 12, 20),
    );

void main() {
  setUp(Get.reset);
  tearDown(Get.reset);

  group('TaskBinding & Lifecycle', () {
    test('registers and disposes cleanly', () {
      final repo = _FakeTaskDataRepository();
      final ctrl = TaskController(repository: repo, autoStartStreams: false);
      TaskBinding(repositoryOverride: repo, controllerOverride: ctrl)
          .dependencies();

      expect(Get.isRegistered<TaskDataRepository>(), isTrue);
      expect(Get.isRegistered<TaskController>(), isTrue);

      TaskBinding.dispose();

      expect(Get.isRegistered<TaskController>(), isFalse);
      expect(Get.isRegistered<TaskDataRepository>(), isFalse);
    });
  });

  group('TaskController Security, Validation & CRUD', () {
    test('blocks unauthorized employee role from adding/updating/deleting tasks',
        () async {
      final repo = _FakeTaskDataRepository();
      final ctrl = TaskController(
        repository: repo,
        autoStartStreams: false,
        currentUserUidProvider: () => 'emp-1',
        currentUserNameProvider: () => 'Worker',
        currentUserRoleProvider: () => 'employee',
      );
      ctrl.onInit();
      ctrl.seedForTesting(
        employeeList: [_emp(uid: 'u1', id: 'DD01', name: 'Aarav')],
        tasks: [
          _task(
            id: 't1',
            title: 'Audit',
            assigneeId: 'u1',
            assigneeName: 'Aarav',
          ),
        ],
      );

      expect(ctrl.canManageTasks, isFalse);

      final addRes = await ctrl.addTask(
        _task(id: 'new', title: 'X', assigneeId: 'u1', assigneeName: 'Aarav'),
      );
      final updRes = await ctrl.updateTask(ctrl.allTasks.first);
      final delRes = await ctrl.deleteTask(ctrl.allTasks.first);

      expect(addRes.ok, isFalse);
      expect(updRes.ok, isFalse);
      expect(delRes.ok, isFalse);
      expect(repo.added, isEmpty);
      expect(repo.updated, isEmpty);
      expect(repo.deleted, isEmpty);
    });

    test('validates employee UID before task assignment', () async {
      final repo = _FakeTaskDataRepository();
      final ctrl = TaskController(
        repository: repo,
        autoStartStreams: false,
        currentUserUidProvider: () => 'adm-1',
        currentUserNameProvider: () => 'Admin',
        currentUserRoleProvider: () => 'admin',
      );
      ctrl.onInit();
      ctrl.seedForTesting(
        employeeList: [_emp(uid: 'u1', id: 'DD01', name: 'Aarav')],
      );

      final emptyUid = await ctrl.addTask(
        _task(id: '1', title: 'Task A', assigneeId: '', assigneeName: 'Nobody'),
      );
      expect(emptyUid.ok, isFalse);

      final unknownUid = await ctrl.addTask(
        _task(
          id: '2',
          title: 'Task B',
          assigneeId: 'unknown-uid',
          assigneeName: 'Ghost',
        ),
      );
      expect(unknownUid.ok, isFalse);
      expect(repo.added, isEmpty);

      final valid = await ctrl.addTask(
        _task(id: '3', title: 'Task C', assigneeId: 'u1', assigneeName: 'Aarav'),
      );
      expect(valid.ok, isTrue);
      expect(repo.added.length, 1);
      expect(ctrl.allTasks.length, 1);
    });

    test('prevents duplicate concurrent task submission', () async {
      final repo = _FakeTaskDataRepository()..gate = Completer<void>();
      final ctrl = TaskController(
        repository: repo,
        autoStartStreams: false,
        currentUserUidProvider: () => 'adm-1',
        currentUserNameProvider: () => 'Admin',
        currentUserRoleProvider: () => 'admin',
      );
      ctrl.onInit();
      ctrl.seedForTesting(
        employeeList: [_emp(uid: 'u1', id: 'DD01', name: 'Aarav')],
      );

      final firstFuture = ctrl.addTask(
        _task(id: '1', title: 'First', assigneeId: 'u1', assigneeName: 'Aarav'),
      );
      final secondRes = await ctrl.addTask(
        _task(id: '2', title: 'Second', assigneeId: 'u1', assigneeName: 'Aarav'),
      );

      expect(secondRes.ok, isFalse);
      repo.gate!.complete();
      final firstRes = await firstFuture;
      expect(firstRes.ok, isTrue);
      expect(repo.added.length, 1);
    });

    test('surfaces errors instead of swallowing them', () async {
      final repo = _FakeTaskDataRepository()..shouldFail = true;
      final ctrl = TaskController(
        repository: repo,
        autoStartStreams: false,
        currentUserUidProvider: () => 'adm-1',
        currentUserNameProvider: () => 'Admin',
        currentUserRoleProvider: () => 'admin',
      );
      ctrl.onInit();
      ctrl.seedForTesting(
        employeeList: [_emp(uid: 'u1', id: 'DD01', name: 'Aarav')],
      );

      final res = await ctrl.addTask(
        _task(id: '1', title: 'Fail', assigneeId: 'u1', assigneeName: 'Aarav'),
      );
      expect(res.ok, isFalse);
      expect(res.message, contains('Network down'));
    });

    test('detects overdue tasks accurately', () {
      final ref = DateTime(2026, 12, 25);
      final past = _task(
        id: '1',
        title: 'Past',
        assigneeId: 'u1',
        assigneeName: 'Aarav',
        dueDate: '2026-12-20',
      );
      final done = _task(
        id: '2',
        title: 'Done',
        assigneeId: 'u1',
        assigneeName: 'Aarav',
        dueDate: '2026-12-20',
        status: 'Completed',
        isCompleted: true,
      );
      final future = _task(
        id: '3',
        title: 'Future',
        assigneeId: 'u1',
        assigneeName: 'Aarav',
        dueDate: '2026-12-30',
      );

      expect(past.isOverdueAt(ref), isTrue);
      expect(done.isOverdueAt(ref), isFalse);
      expect(future.isOverdueAt(ref), isFalse);
    });

    test('filters by search, status, priority and sorts by priority', () {
      final ctrl = TaskController(
        repository: _FakeTaskDataRepository(),
        autoStartStreams: false,
      );
      ctrl.onInit();
      ctrl.seedForTesting(
        tasks: [
          _task(
            id: '1',
            title: 'Alpha',
            assigneeId: 'u1',
            assigneeName: 'Aarav',
            priority: 'Low',
            status: 'Pending',
          ),
          _task(
            id: '2',
            title: 'Beta',
            assigneeId: 'u2',
            assigneeName: 'Meera',
            priority: 'Urgent',
            status: 'In Progress',
          ),
        ],
      );

      ctrl.setSortBy('Priority');
      expect(ctrl.filteredTasks.first.title, 'Beta');

      ctrl.setStatusFilter('In Progress');
      expect(ctrl.filteredTasks.length, 1);

      ctrl.setPriorityFilter('Low');
      expect(ctrl.filteredTasks, isEmpty);

      ctrl.resetFilters();
      expect(ctrl.filteredTasks.length, 2);
    });
  });

  group('Tasks UI & AddTaskDialog', () {
    testWidgets('AddTaskDialog has NO hardcoded fallback employee when empty',
        (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: AddTaskDialog(
              employees: const [],
              onTaskSaved: (_) async => (ok: true, message: 'ok'),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.textContaining('Ritik Pawar'), findsNothing);
      expect(find.textContaining('No employees available'), findsOneWidget);
    });

    for (final width in [390.0, 800.0, 1920.0]) {
      testWidgets('TasksScreen renders cleanly at ${width.toInt()}px',
          (tester) async {
        tester.view.physicalSize = Size(width, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final ctrl = TaskController(
          repository: _FakeTaskDataRepository(),
          autoStartStreams: false,
          currentUserUidProvider: () => 'adm-1',
          currentUserNameProvider: () => 'Admin',
          currentUserRoleProvider: () => 'admin',
        );
        ctrl.onInit();
        ctrl.seedForTesting(
          employeeList: [_emp(uid: 'u1', id: 'DD01', name: 'Aarav Sharma')],
          tasks: [
            _task(
              id: 't1',
              title: 'Build Attendance Export Module',
              assigneeId: 'u1',
              assigneeName: 'Aarav Sharma',
              dueDate: '2020-01-01',
              priority: 'Urgent',
            ),
          ],
        );

        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeData.dark(),
            home: Scaffold(body: TasksScreen(controller: ctrl)),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Build Attendance Export Module'), findsOneWidget);
        expect(find.text('Overdue'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }
  });
}
