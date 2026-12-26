import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:get/get.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/exceptions/app_exception.dart';
import '../../../core/services/auth_service.dart';
import '../../../core/utils/string_utils.dart';
import '../../../data/providers/shared_firestore_streams.dart';
import '../../../data/repositories/employee_data_repository.dart';
import '../../../models/employee.dart';

enum EmployeeSortOption { nameAsc, nameDesc, idAsc, newest }

/// Dedicated GetX controller for the Employees module.
///
/// Consumes [SharedFirestoreStreams.usersSnapshot] directly (zero duplicate
/// listeners on `users`) and enforces `employee.uid` identity and role-based
/// authorization checks for every mutation.
class EmployeeController extends GetxController {
  final EmployeeDataRepository repository;
  final SharedFirestoreStreams? sharedStreams;
  final String Function()? currentUserUidProvider;
  final String Function()? currentUserRoleProvider;
  final bool autoStartStreams;

  EmployeeController({
    required this.repository,
    this.sharedStreams,
    this.currentUserUidProvider,
    this.currentUserRoleProvider,
    this.autoStartStreams = true,
  });

  static EmployeeController get to => Get.find<EmployeeController>();

  final RxBool isLoading = true.obs;
  final RxBool isBusy = false.obs;
  final RxnString errorMessage = RxnString();

  final RxList<Employee> allEmployees = <Employee>[].obs;
  final RxString searchQuery = ''.obs;
  final RxString selectedDepartment = 'All Departments'.obs;
  final Rx<EmployeeSortOption> sortOption = EmployeeSortOption.nameAsc.obs;

  final List<Worker> _workers = <Worker>[];

  String get _actorUid {
    if (currentUserUidProvider != null) return currentUserUidProvider!();
    if (Get.isRegistered<AuthService>()) {
      return AuthService.to.currentUser?.id ?? '';
    }
    return '';
  }

  String get _actorRole {
    if (currentUserRoleProvider != null) return currentUserRoleProvider!();
    if (Get.isRegistered<AuthService>()) {
      return AuthService.to.currentUser?.role ?? AppConstants.roleEmployee;
    }
    return AppConstants.roleEmployee;
  }

  bool get canManageRoles => EmployeeDataRepository.isAdminRole(_actorRole);
  bool get canDeleteEmployees => EmployeeDataRepository.isAdminRole(_actorRole);
  bool get canEditEmployees =>
      EmployeeDataRepository.isPrivilegedRole(_actorRole);

  List<String> get availableDepartments {
    final set = <String>{
      ...AppConstants.departments,
      ...allEmployees
          .map((e) => e.department.trim())
          .where((d) => d.isNotEmpty),
    };
    return set.toList();
  }

  List<Employee> get filteredEmployees {
    final q = searchQuery.value.trim().toLowerCase();
    final dept = selectedDepartment.value.trim().toLowerCase();

    final list = allEmployees.where((emp) {
      final matchesSearch = q.isEmpty ||
          emp.name.toLowerCase().contains(q) ||
          emp.cleanName.toLowerCase().contains(q) ||
          emp.email.toLowerCase().contains(q) ||
          emp.id.toLowerCase().contains(q);

      final matchesDept = dept == 'all departments' ||
          emp.department.toLowerCase().trim() == dept;

      return matchesSearch && matchesDept;
    }).toList();

    list.sort((a, b) {
      switch (sortOption.value) {
        case EmployeeSortOption.nameAsc:
          return a.cleanName.toLowerCase().compareTo(b.cleanName.toLowerCase());
        case EmployeeSortOption.nameDesc:
          return b.cleanName.toLowerCase().compareTo(a.cleanName.toLowerCase());
        case EmployeeSortOption.idAsc:
          return a.id.toLowerCase().compareTo(b.id.toLowerCase());
        case EmployeeSortOption.newest:
          final aDate = a.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
          final bDate = b.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
          return bDate.compareTo(aDate);
      }
    });

    return list;
  }

  int get totalCount => allEmployees.length;
  int get activeCount => allEmployees.where((e) => e.isActive).length;
  int get inactiveCount => totalCount - activeCount;

  @override
  void onInit() {
    super.onInit();
    if (autoStartStreams) {
      _attachSharedWorkers();
    }
  }

  void _attachSharedWorkers() {
    final shared = sharedStreams;
    if (shared == null) {
      isLoading.value = false;
      return;
    }

    shared.start();

    if (shared.usersSnapshot.value != null) {
      _processUsersSnapshot(shared.usersSnapshot.value!);
    }

    _workers.add(
      ever<QuerySnapshot<Map<String, dynamic>>?>(
        shared.usersSnapshot,
        (snap) {
          if (snap != null) _processUsersSnapshot(snap);
        },
      ),
    );
    _workers.add(
      ever<String?>(shared.usersError, (err) {
        if (err != null && err.isNotEmpty) {
          errorMessage.value = 'Failed to load employees: $err';
          isLoading.value = false;
        }
      }),
    );
  }

  void _processUsersSnapshot(QuerySnapshot<Map<String, dynamic>> snap) {
    final list = <Employee>[];
    for (final doc in snap.docs) {
      final data = doc.data();
      final role = (data['role'] ?? data['userRole'] ?? AppConstants.roleEmployee)
          .toString()
          .toLowerCase()
          .trim();

      if (role == AppConstants.roleAdmin ||
          role == AppConstants.roleManager ||
          role == 'super_admin' ||
          role == 'administrator') {
        continue;
      }

      final emp = Employee.fromFirestore(doc);
      if (StringUtils.isExcludedEmployee(
        uid: emp.uid.isNotEmpty ? emp.uid : doc.id,
        employeeId: emp.id,
        name: emp.name,
      )) {
        continue;
      }

      // Guarantee uid always holds the real Firestore document ID.
      final safeEmp = emp.uid.trim().isNotEmpty ? emp : emp.copyWith(uid: doc.id);
      list.add(safeEmp);
    }

    allEmployees.assignAll(list);
    errorMessage.value = null;
    isLoading.value = false;
  }

  void setSearchQuery(String query) => searchQuery.value = query;
  void setSelectedDepartment(String dept) => selectedDepartment.value = dept;
  void setSortOption(EmployeeSortOption option) => sortOption.value = option;

  void clearFilters() {
    searchQuery.value = '';
    selectedDepartment.value = 'All Departments';
  }

  Future<void> refreshEmployees() async {
    errorMessage.value = null;
    final shared = sharedStreams;
    if (shared != null && !shared.isActive.value) {
      shared.start();
    } else if (shared?.usersSnapshot.value != null) {
      _processUsersSnapshot(shared!.usersSnapshot.value!);
    }
  }

  Future<({bool ok, String message})> addEmployee(Employee employee) async {
    if (isBusy.value) {
      return (ok: false, message: 'Another action is in progress.');
    }
    isBusy.value = true;
    try {
      final created = await repository.addEmployee(
        employee,
        actorUid: _actorUid,
        actorRole: _actorRole,
      );
      if (!repository.hasFirestore) {
        allEmployees.add(created);
      }
      return (
        ok: true,
        message:
            'Directory profile created for ${created.name} (${created.id}). Note: login credentials must be provisioned separately.',
      );
    } on AppException catch (e) {
      return (ok: false, message: e.message);
    } catch (e) {
      return (ok: false, message: 'Failed to add employee: $e');
    } finally {
      isBusy.value = false;
    }
  }

  Future<({bool ok, String message})> updateEmployee(Employee updated) async {
    if (isBusy.value) {
      return (ok: false, message: 'Another action is in progress.');
    }
    isBusy.value = true;
    try {
      await repository.updateEmployee(
        updated,
        actorUid: _actorUid,
        actorRole: _actorRole,
      );
      return (ok: true, message: 'Profile for ${updated.name} updated.');
    } on AppException catch (e) {
      return (ok: false, message: e.message);
    } catch (e) {
      return (ok: false, message: 'Failed to update profile: $e');
    } finally {
      isBusy.value = false;
    }
  }

  /// Toggles active/inactive strictly using `employee.uid` (never `employee.id`).
  Future<({bool ok, String message})> toggleEmployeeStatus(
    Employee employee,
    bool makeActive,
  ) async {
    if (isBusy.value) {
      return (ok: false, message: 'Another action is in progress.');
    }
    final targetUid = employee.uid.trim();
    if (targetUid.isEmpty) {
      return (
        ok: false,
        message: 'Cannot update status: missing account UID for ${employee.name}.',
      );
    }

    isBusy.value = true;
    try {
      await repository.toggleEmployeeStatus(
        uid: targetUid,
        makeActive: makeActive,
        actorUid: _actorUid,
        actorRole: _actorRole,
      );
      return (
        ok: true,
        message:
            'Employee ${employee.name} is now ${makeActive ? "Active" : "Inactive"}.',
      );
    } on AppException catch (e) {
      return (ok: false, message: e.message);
    } catch (e) {
      return (ok: false, message: 'Failed to update status: $e');
    } finally {
      isBusy.value = false;
    }
  }

  /// Deletes an employee strictly using `employee.uid` (never `employee.id`).
  Future<({bool ok, String message})> deleteEmployee(Employee employee) async {
    if (isBusy.value) {
      return (ok: false, message: 'Another action is in progress.');
    }
    final targetUid = employee.uid.trim();
    if (targetUid.isEmpty) {
      return (
        ok: false,
        message: 'Cannot delete: missing account UID for ${employee.name}.',
      );
    }

    isBusy.value = true;
    try {
      await repository.deleteEmployee(
        uid: targetUid,
        actorUid: _actorUid,
        actorRole: _actorRole,
      );
      return (
        ok: true,
        message: 'Employee ${employee.name} removed from directory.',
      );
    } on AppException catch (e) {
      return (ok: false, message: e.message);
    } catch (e) {
      return (ok: false, message: 'Failed to delete employee: $e');
    } finally {
      isBusy.value = false;
    }
  }

  /// Seeds deterministic employee state for unit and widget tests.
  void seedForTesting({
    List<Employee>? employees,
    bool loading = false,
    String? error,
  }) {
    if (employees != null) {
      allEmployees.assignAll(employees);
    }
    isLoading.value = loading;
    errorMessage.value = error;
  }

  @override
  void onClose() {
    for (final w in _workers) {
      w.dispose();
    }
    _workers.clear();
    super.onClose();
  }
}
