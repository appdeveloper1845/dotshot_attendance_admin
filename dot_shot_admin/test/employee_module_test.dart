import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:dot_shot_admin/core/exceptions/app_exception.dart';
import 'package:dot_shot_admin/data/repositories/employee_data_repository.dart';
import 'package:dot_shot_admin/features/employees/bindings/employee_binding.dart';
import 'package:dot_shot_admin/features/employees/controllers/employee_controller.dart';
import 'package:dot_shot_admin/features/employees/screens/employees_screen.dart';
import 'package:dot_shot_admin/features/employees/widgets/employee_card.dart';
import 'package:dot_shot_admin/features/employees/widgets/employee_profile_dialog.dart';
import 'package:dot_shot_admin/features/employees/widgets/employee_table.dart';
import 'package:dot_shot_admin/models/employee.dart';

class _FakeEmployeeDataRepository extends EmployeeDataRepository {
  String? lastToggledUid;
  bool? lastToggleValue;
  String? lastDeletedUid;
  String? lastAddedRole;
  String? lastUpdatedUid;
  String? lastUpdatedActorRole;

  @override
  bool get hasFirestore => false;

  @override
  Future<Employee> addEmployee(
    Employee employee, {
    required String actorUid,
    required String actorRole,
  }) async {
    if (!EmployeeDataRepository.isPrivilegedRole(actorRole)) {
      throw AppException.permissionDenied('Denied');
    }
    lastAddedRole = 'employee'; // Forced employee role
    return employee.copyWith(uid: 'generated-uid', role: 'employee');
  }

  @override
  Future<void> updateEmployee(
    Employee updated, {
    required String actorUid,
    required String actorRole,
  }) async {
    if (!EmployeeDataRepository.isPrivilegedRole(actorRole)) {
      throw AppException.permissionDenied('Denied');
    }
    if (updated.uid.trim().isEmpty) {
      throw AppException.validation('Missing UID');
    }
    lastUpdatedUid = updated.uid;
    lastUpdatedActorRole = actorRole;
  }

  @override
  Future<void> toggleEmployeeStatus({
    required String uid,
    required bool makeActive,
    required String actorUid,
    required String actorRole,
  }) async {
    if (uid.trim().isEmpty) throw AppException.validation('Missing UID');
    lastToggledUid = uid;
    lastToggleValue = makeActive;
  }

  @override
  Future<void> deleteEmployee({
    required String uid,
    required String actorUid,
    required String actorRole,
  }) async {
    if (!EmployeeDataRepository.isAdminRole(actorRole)) {
      throw AppException.permissionDenied('Only admin can delete');
    }
    if (uid.trim().isEmpty) throw AppException.validation('Missing UID');
    lastDeletedUid = uid;
  }
}

Employee _emp({
  required String uid,
  required String id,
  required String name,
  String dept = 'Development',
  String status = 'Active',
  DateTime? createdAt,
}) =>
    Employee(
      uid: uid,
      id: id,
      name: name,
      initials: Employee.generateInitials(name),
      email: '${id.toLowerCase()}@dotshot.example',
      phoneNumber: '+91 90000 00000',
      department: dept,
      designation: 'Engineer',
      faceIdStatus: 'Registered',
      status: status,
      createdAt: createdAt,
    );

void main() {
  setUp(Get.reset);
  tearDown(Get.reset);

  group('EmployeeBinding & Lifecycle', () {
    test('registers and disposes EmployeeDataRepository and EmployeeController cleanly', () {
      final repo = _FakeEmployeeDataRepository();
      final ctrl = EmployeeController(repository: repo, autoStartStreams: false);

      EmployeeBinding(repositoryOverride: repo, controllerOverride: ctrl).dependencies();

      expect(Get.isRegistered<EmployeeDataRepository>(), isTrue);
      expect(Get.isRegistered<EmployeeController>(), isTrue);

      EmployeeBinding.dispose();

      expect(Get.isRegistered<EmployeeController>(), isFalse);
      expect(Get.isRegistered<EmployeeDataRepository>(), isFalse);
    });
  });

  group('EmployeeController Search, Filter, Sort & UID Security', () {
    test('filters by search/department and sorts accurately', () {
      final ctrl = EmployeeController(
        repository: _FakeEmployeeDataRepository(),
        autoStartStreams: false,
        currentUserUidProvider: () => 'adm-1',
        currentUserRoleProvider: () => 'admin',
      );
      ctrl.onInit();
      ctrl.seedForTesting(
        employees: [
          _emp(uid: 'u1', id: 'DD-02', name: 'Zoya Khan', dept: 'Design', createdAt: DateTime(2026, 2, 1)),
          _emp(uid: 'u2', id: 'DD-01', name: 'Aarav Patel', dept: 'Development', createdAt: DateTime(2026, 3, 1)),
          _emp(uid: 'u3', id: 'DD-03', name: 'Meera Nair', dept: 'Development', status: 'Inactive', createdAt: DateTime(2026, 1, 1)),
        ],
      );

      expect(ctrl.totalCount, 3);
      expect(ctrl.activeCount, 2);
      expect(ctrl.inactiveCount, 1);

      // Default nameAsc
      expect(ctrl.filteredEmployees.map((e) => e.id).toList(), ['DD-01', 'DD-03', 'DD-02']);

      // Sort by newest
      ctrl.setSortOption(EmployeeSortOption.newest);
      expect(ctrl.filteredEmployees.map((e) => e.id).toList(), ['DD-01', 'DD-02', 'DD-03']);

      // Filter department + search
      ctrl.setSelectedDepartment('Development');
      ctrl.setSearchQuery('meera');
      expect(ctrl.filteredEmployees.map((e) => e.uid).toList(), ['u3']);

      ctrl.clearFilters();
      expect(ctrl.filteredEmployees.length, 3);
    });

    test('uses employee.uid (NOT employee.id) for toggle and delete and blocks empty uid', () async {
      final repo = _FakeEmployeeDataRepository();
      final ctrl = EmployeeController(
        repository: repo,
        autoStartStreams: false,
        currentUserUidProvider: () => 'adm-1',
        currentUserRoleProvider: () => 'admin',
      );

      final empWithUid = _emp(uid: 'auth-uid-999', id: 'DDVP203', name: 'Vikas');
      final empNoUid = _emp(uid: '', id: 'DDVP999', name: 'Broken');

      final t1 = await ctrl.toggleEmployeeStatus(empWithUid, false);
      expect(t1.ok, isTrue);
      expect(repo.lastToggledUid, 'auth-uid-999');
      expect(repo.lastToggleValue, isFalse);

      final t2 = await ctrl.toggleEmployeeStatus(empNoUid, true);
      expect(t2.ok, isFalse);
      expect(t2.message, contains('missing account UID'));

      final d1 = await ctrl.deleteEmployee(empWithUid);
      expect(d1.ok, isTrue);
      expect(repo.lastDeletedUid, 'auth-uid-999');

      final d2 = await ctrl.deleteEmployee(empNoUid);
      expect(d2.ok, isFalse);
    });

    test('prevents non-admin role from deleting employees or managing roles', () async {
      final repo = _FakeEmployeeDataRepository();
      final managerCtrl = EmployeeController(
        repository: repo,
        autoStartStreams: false,
        currentUserUidProvider: () => 'mgr-1',
        currentUserRoleProvider: () => 'manager',
      );

      expect(managerCtrl.canManageRoles, isFalse);
      expect(managerCtrl.canDeleteEmployees, isFalse);
      expect(managerCtrl.canEditEmployees, isTrue);

      final target = _emp(uid: 'emp-1', id: 'DD101', name: 'Riya');
      final del = await managerCtrl.deleteEmployee(target);
      expect(del.ok, isFalse);
      expect(repo.lastDeletedUid, isNull);
    });

    test('repository rejects client-side privileged role escalation on addEmployee', () async {
      final repo = _FakeEmployeeDataRepository();
      final ctrl = EmployeeController(
        repository: repo,
        autoStartStreams: false,
        currentUserUidProvider: () => 'adm-1',
        currentUserRoleProvider: () => 'admin',
      );

      final requestedAdmin = _emp(uid: '', id: 'DD999', name: 'Test').copyWith(role: 'admin');
      final res = await ctrl.addEmployee(requestedAdmin);
      expect(res.ok, isTrue);
      expect(repo.lastAddedRole, 'employee');
      expect(ctrl.allEmployees.first.role, 'employee');
    });
  });

  group('EmployeesScreen & Profile Dialog UI', () {
    testWidgets('Desktop renders EmployeeTable and Mobile renders EmployeeCard', (tester) async {
      final ctrl = EmployeeController(
        repository: _FakeEmployeeDataRepository(),
        autoStartStreams: false,
        currentUserUidProvider: () => 'adm-1',
        currentUserRoleProvider: () => 'admin',
      );
      ctrl.onInit();
      ctrl.seedForTesting(
        employees: [_emp(uid: 'u1', id: 'DD01', name: 'Anjali Sharma')],
      );

      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        MaterialApp(home: Scaffold(body: EmployeesScreen(controller: ctrl))),
      );
      await tester.pumpAndSettle();
      expect(find.byType(EmployeeTable), findsOneWidget);

      tester.view.physicalSize = const Size(390, 844);
      await tester.pumpWidget(
        MaterialApp(home: Scaffold(body: EmployeesScreen(controller: ctrl))),
      );
      await tester.pumpAndSettle();
      expect(find.byType(EmployeeCard), findsOneWidget);
    });

    testWidgets('EmployeesScreen renders retryable error state', (tester) async {
      final ctrl = EmployeeController(
        repository: _FakeEmployeeDataRepository(),
        autoStartStreams: false,
      );
      ctrl.seedForTesting(employees: [], error: 'Permission denied');

      await tester.pumpWidget(
        MaterialApp(home: Scaffold(body: EmployeesScreen(controller: ctrl))),
      );
      await tester.pumpAndSettle();

      expect(find.text('Failed to load employees'), findsOneWidget);
      expect(find.text('Permission denied'), findsOneWidget);
      expect(find.text('Retry'), findsOneWidget);
    });

    testWidgets('EmployeeProfileDialog renders Deactivate button and invokes onToggleStatus', (tester) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      bool toggled = false;
      final emp = _emp(uid: 'u1', id: 'DD01', name: 'Riya Verma');

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: EmployeeProfileDialog(
              employee: emp,
              onUpdate: (_) {},
              onToggleStatus: () => toggled = true,
              onDelete: () {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Deactivate'), findsOneWidget);
      expect(find.textContaining('AES-256'), findsNothing);
      await tester.tap(find.text('Deactivate'));
      expect(toggled, isTrue);
    });
  });
}
