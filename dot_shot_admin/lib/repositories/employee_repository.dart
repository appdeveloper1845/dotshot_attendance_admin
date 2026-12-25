import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import '../core/constants/app_constants.dart';
import '../models/employee.dart';

class EmployeeRepository extends ChangeNotifier {
  final FirebaseFirestore? _customFirestore;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _subscription;

  List<Employee> _employees = [];
  Set<String> _adminUids = {};
  Set<String> _adminEmpIds = {};
  Set<String> _adminNames = {};
  bool _isLoading = true;
  String? _errorMessage;
  String _searchQuery = '';
  String _selectedDepartment = 'All Departments';

  EmployeeRepository({FirebaseFirestore? firestore}) : _customFirestore = firestore {
    initStream();
  }

  FirebaseFirestore? get firestore =>
      _customFirestore ?? (Firebase.apps.isNotEmpty ? FirebaseFirestore.instance : null);

  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  String get searchQuery => _searchQuery;
  String get selectedDepartment => _selectedDepartment;

  Set<String> get adminUids => Set.unmodifiable(_adminUids);
  Set<String> get adminEmpIds => Set.unmodifiable(_adminEmpIds);
  Set<String> get adminNames => Set.unmodifiable(_adminNames);
  Set<String> get validEmployeeUids => _employees.map((e) => e.uid).where((u) => u.isNotEmpty).toSet();
  Set<String> get validEmployeeIds => _employees.map((e) => e.id).where((i) => i.isNotEmpty).toSet();

  List<Employee> get allEmployees => List.unmodifiable(_employees);

  List<Employee> get employees {
    return _employees.where((emp) {
      final matchesSearch = _searchQuery.isEmpty ||
          emp.name.toLowerCase().contains(_searchQuery.toLowerCase()) ||
          emp.email.toLowerCase().contains(_searchQuery.toLowerCase()) ||
          emp.id.toLowerCase().contains(_searchQuery.toLowerCase());

      final matchesDept = _selectedDepartment == 'All Departments' ||
          emp.department.toLowerCase() == _selectedDepartment.toLowerCase();

      return matchesSearch && matchesDept;
    }).toList();
  }

  int get totalEmployeesCount => _employees.length;
  int get activeEmployeesCount => _employees.where((e) => e.isActive).length;
  int get currentListCount => employees.length;

  final Map<String, String> _fetchedNameCache = {};

  /// Map of Employee ID / UID -> Clean Full Name for cross-repository resolution
  Map<String, String> get employeeNameMap {
    final map = <String, String>{};
    for (final emp in _employees) {
      final clean = emp.cleanName;
      if (emp.id.isNotEmpty) {
        map[emp.id] = clean;
        map[emp.id.toLowerCase()] = clean;
      }
      if (emp.uid.isNotEmpty) {
        map[emp.uid] = clean;
        map[emp.uid.toLowerCase()] = clean;
      }
      if (emp.name.isNotEmpty) {
        map[emp.name] = clean;
        map[emp.name.toLowerCase()] = clean;
      }
    }
    map.addAll(_fetchedNameCache);
    return map;
  }

  /// Asynchronously resolve or fetch employee name from Firestore if missing from cache
  Future<String?> resolveOrFetchEmployeeName(String? idOrUid) async {
    if (idOrUid == null || idOrUid.trim().isEmpty) return null;
    final key = idOrUid.trim();
    if (employeeNameMap.containsKey(key)) return employeeNameMap[key];
    if (employeeNameMap.containsKey(key.toLowerCase())) return employeeNameMap[key.toLowerCase()];
    if (_fetchedNameCache.containsKey(key)) return _fetchedNameCache[key];

    final fs = firestore;
    if (fs == null || Firebase.apps.isEmpty) return null;

    try {
      // 1. Try direct doc lookup
      final docSnap = await fs.collection(AppConstants.colUsers).doc(key).get();
      if (docSnap.exists && docSnap.data() != null) {
        final data = docSnap.data()!;
        final name = Employee.extractDisplayName(data, defaultName: '');
        if (name.isNotEmpty) {
          final clean = Employee.cleanNameOf(name);
          _fetchedNameCache[key] = clean;
          _fetchedNameCache[key.toLowerCase()] = clean;
          notifyListeners();
          return clean;
        }
      }

      // 2. Try query by empId
      final querySnap = await fs
          .collection(AppConstants.colUsers)
          .where('empId', isEqualTo: key)
          .limit(1)
          .get();
      if (querySnap.docs.isNotEmpty) {
        final data = querySnap.docs.first.data();
        final name = Employee.extractDisplayName(data, defaultName: '');
        if (name.isNotEmpty) {
          final clean = Employee.cleanNameOf(name);
          _fetchedNameCache[key] = clean;
          _fetchedNameCache[key.toLowerCase()] = clean;
          notifyListeners();
          return clean;
        }
      }
    } catch (e) {
      debugPrint('[EmployeeRepository] Error fetching user profile for $key: $e');
    }
    return null;
  }

  /// Map of Employee ID / UID / Name -> Profile Photo URL
  Map<String, String> get employeePhotoMap {
    final map = <String, String>{};
    for (final emp in _employees) {
      final photo = emp.photoUrl?.trim();
      if (photo != null && photo.isNotEmpty) {
        map[emp.id] = photo;
        if (emp.uid.isNotEmpty) {
          map[emp.uid] = photo;
        }
        if (emp.name.isNotEmpty) {
          map[emp.name] = photo;
        }
      }
    }
    return map;
  }

  /// Helper to lookup an employee's photo by ID, UID, or full name
  String? getPhotoForEmployee({String? id, String? uid, String? name}) {
    if (id != null && id.isNotEmpty) {
      final p = employeePhotoMap[id];
      if (p != null && p.isNotEmpty) return p;
    }
    if (uid != null && uid.isNotEmpty) {
      final p = employeePhotoMap[uid];
      if (p != null && p.isNotEmpty) return p;
    }
    if (name != null && name.isNotEmpty) {
      final p = employeePhotoMap[name];
      if (p != null && p.isNotEmpty) return p;
    }
    return null;
  }

  /// Helper to check if a user is an excluded administrator
  bool isExcludedAdmin({String? id, String? uid, String? name}) {
    if (uid != null && _adminUids.contains(uid)) return true;
    if (id != null && (_adminEmpIds.contains(id) || _adminUids.contains(id))) return true;
    if (name != null && _adminNames.contains(name.trim().toLowerCase())) return true;
    return false;
  }

  /// Initialize or re-attach the Firestore collection listener
  void initStream({bool force = false}) {
    final fs = firestore;
    if (Firebase.apps.isEmpty || fs == null) {
      _isLoading = false;
      notifyListeners();
      return;
    }

    if (_subscription != null && !force && _employees.isNotEmpty) {
      return;
    }

    _subscription?.cancel();
    _isLoading = _employees.isEmpty;
    _errorMessage = null;
    notifyListeners();

    _subscription = fs.collection(AppConstants.colUsers).snapshots().listen(
      (snapshot) {
        final list = <Employee>[];
        final adminUids = <String>{};
        final adminEmpIds = <String>{};
        final adminNames = <String>{};

        for (final doc in snapshot.docs) {
          try {
            final data = doc.data();
            final rawRole = (data['role'] ?? data['userRole'] ?? 'employee')
                .toString()
                .toLowerCase()
                .trim();
            final bool isAdminRole = rawRole == 'admin' ||
                rawRole == 'super_admin' ||
                rawRole == 'administrator';
            
            if (isAdminRole) {
              final docId = doc.id;
              final empId = (data['empId'] ?? data['employeeId'] ?? docId).toString().trim();
              final name = (data['Username'] ?? data['username'] ?? data['name'] ?? '').toString().trim();
              adminUids.add(docId);
              if (empId.isNotEmpty) adminEmpIds.add(empId);
              if (name.isNotEmpty) adminNames.add(name.toLowerCase());
              continue; 
            }

            final emp = Employee.fromFirestore(doc);
            if (!emp.isAdmin && emp.isEmployee) {
              list.add(emp);
            }
          } catch (e) {
            debugPrint('[EmployeeRepository] Error parsing user doc ${doc.id}: $e');
          }
        }
        list.sort((a, b) {
          if (a.createdAt != null && b.createdAt != null) {
            return b.createdAt!.compareTo(a.createdAt!);
          }
          return a.name.toLowerCase().compareTo(b.name.toLowerCase());
        });
        _adminUids = adminUids;
        _adminEmpIds = adminEmpIds;
        _adminNames = adminNames;
        _employees = list;
        _isLoading = false;
        _errorMessage = null;
        notifyListeners();
      },
      onError: (err) {
        debugPrint('[EmployeeRepository] Stream error: $err');
        _errorMessage = 'Failed to load employees: $err';
        _isLoading = false;
        notifyListeners();
      },
    );
  }

  /// For unit/widget testing: manually populate employees with admin filtering
  void setEmployeesForTesting(List<Employee> emps, {Set<String>? adminUids, Set<String>? adminEmpIds}) {
    _adminUids = adminUids ?? emps.where((e) => e.isAdmin).map((e) => e.uid).toSet();
    _adminEmpIds = adminEmpIds ?? emps.where((e) => e.isAdmin).map((e) => e.id).toSet();
    _adminNames = emps.where((e) => e.isAdmin).map((e) => e.name.toLowerCase()).toSet();
    _employees = emps.where((e) => !e.isAdmin && e.isEmployee).toList();
    _isLoading = false;
    notifyListeners();
  }

  Future<void> refresh() async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();
    initStream(force: true);
  }

  void setSearchQuery(String query) {
    _searchQuery = query;
    notifyListeners();
  }

  void setSelectedDepartment(String dept) {
    _selectedDepartment = dept;
    notifyListeners();
  }

  /// Add new employee record in Firestore
  Future<void> addEmployee(Employee employee, {String? tempPassword}) async {
    final fs = firestore;
    if (fs == null || Firebase.apps.isEmpty) return;

    final docId = employee.uid.isNotEmpty
        ? employee.uid
        : fs.collection(AppConstants.colUsers).doc().id;
    final newEmp = employee.copyWith(uid: docId, role: 'employee');

    try {
      await fs
          .collection(AppConstants.colUsers)
          .doc(docId)
          .set(newEmp.toFirestore(), SetOptions(merge: true));
      debugPrint('[EmployeeRepository] Created employee document: $docId');
    } catch (e) {
      debugPrint('[EmployeeRepository] Error adding employee: $e');
      rethrow;
    }
  }

  /// Update an existing employee profile in Firestore
  Future<void> updateEmployee(Employee updated, {String updatedByRole = 'admin', String updatedBy = 'admin'}) async {
    final fs = firestore;
    if (fs == null || Firebase.apps.isEmpty) return;
    try {
      final targetDocId = updated.uid.isNotEmpty ? updated.uid : updated.id;
      final data = updated.toFirestore();
      data['updatedBy'] = updatedBy;
      data['updatedByRole'] = updatedByRole;
      data['lastUpdatedBy'] = updatedBy;
      data['lastUpdatedByRole'] = updatedByRole;

      await fs
          .collection(AppConstants.colUsers)
          .doc(targetDocId)
          .set(data, SetOptions(merge: true));
      debugPrint('[EmployeeRepository] Updated employee document: $targetDocId (by $updatedByRole)');
    } catch (e) {
      debugPrint('[EmployeeRepository] Error updating employee: $e');
      rethrow;
    }
  }

  /// Toggle employee active status (Active / Inactive)
  Future<void> toggleEmployeeStatus(String docId, bool makeActive, {String updatedByRole = 'admin', String updatedBy = 'admin'}) async {
    final fs = firestore;
    if (fs == null || Firebase.apps.isEmpty) return;
    try {
      await fs
          .collection(AppConstants.colUsers)
          .doc(docId)
          .update({
            'status': makeActive ? 'Active' : 'Inactive',
            'updatedBy': updatedBy,
            'updatedByRole': updatedByRole,
            'lastUpdatedBy': updatedBy,
            'lastUpdatedByRole': updatedByRole,
            'updatedAt': FieldValue.serverTimestamp(),
          });
    } catch (e) {
      debugPrint('[EmployeeRepository] Error toggling status: $e');
      rethrow;
    }
  }

  /// Delete employee from Firestore
  Future<void> deleteEmployee(String id) async {
    final fs = firestore;
    if (fs == null || Firebase.apps.isEmpty) return;

    try {
      await fs.collection(AppConstants.colUsers).doc(id).delete();
      debugPrint('[EmployeeRepository] Deleted employee: $id');
    } catch (e) {
      debugPrint('[EmployeeRepository] Error deleting employee: $e');
      rethrow;
    }
  }

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }
}
