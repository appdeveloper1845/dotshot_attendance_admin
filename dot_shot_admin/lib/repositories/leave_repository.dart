import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import '../core/constants/app_constants.dart';
import '../core/services/firestore_service.dart';
import '../models/leave_request.dart';

class LeaveRepository extends ChangeNotifier {
  final FirebaseFirestore? _customFirestore;
  final FirestoreService _firestoreService;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _subscription;

  List<LeaveRequest> _requests = [];
  bool _isLoading = true;
  String? _errorMessage;
  String _searchQuery = '';
  String _statusFilter = 'All';
  String _typeFilter = 'All';
  Map<String, String> _employeeNameMap = {};
  Map<String, String> _employeePhotoMap = {};
  Set<String> _excludedAdminIds = {};
  Set<String> _excludedAdminNames = {};

  LeaveRepository({
    FirebaseFirestore? firestore,
    FirestoreService? firestoreService,
  }) : _customFirestore = firestore,
       _firestoreService = firestoreService ?? FirestoreService() {
    initStream();
  }

  FirebaseFirestore? get firestore =>
      _customFirestore ?? (Firebase.apps.isNotEmpty ? FirebaseFirestore.instance : null);

  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  String get searchQuery => _searchQuery;
  String get statusFilter => _statusFilter;
  String get typeFilter => _typeFilter;
  Map<String, String> get employeePhotoMap => Map.unmodifiable(_employeePhotoMap);

  bool _isExcludedRequest(LeaveRequest req) {
    if (_excludedAdminIds.contains(req.employeeId)) return true;
    if (req.userId != null && _excludedAdminIds.contains(req.userId)) return true;
    final lowerName = req.employeeName.toLowerCase().trim();
    if (lowerName == 'admin' ||
        lowerName == 'super admin' ||
        lowerName == 'administrator' ||
        _excludedAdminNames.contains(lowerName)) {
      return true;
    }
    return false;
  }

  bool _isExcludedRaw({String? empId, String? uid, String? name, String? role}) {
    if (role != null) {
      final r = role.toLowerCase().trim();
      if (r == 'admin' || r == 'super_admin' || r == 'administrator') return true;
    }
    if (empId != null && empId.isNotEmpty && _excludedAdminIds.contains(empId)) return true;
    if (uid != null && uid.isNotEmpty && _excludedAdminIds.contains(uid)) return true;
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

    _requests = _requests
        .where((r) => !_isExcludedRequest(r))
        .map((request) {
          final name =
              map[request.employeeId] ??
              (request.userId == null ? null : map[request.userId]) ??
              request.employeeName;
          final photo =
              _employeePhotoMap[request.employeeId] ??
              (request.userId == null ? null : _employeePhotoMap[request.userId]) ??
              _employeePhotoMap[name] ??
              request.photoUrl;
          return request.copyWith(
            employeeName: name,
            initials: LeaveRequest.generateInitials(name),
            photoUrl: photo,
          );
        }).toList();
    notifyListeners();
  }

  List<LeaveRequest> get allRequests =>
      _requests.where((r) => !_isExcludedRequest(r)).toList();

  List<LeaveRequest> get requests {
    return _requests.where((req) {
      if (_isExcludedRequest(req)) return false;

      final matchesSearch =
          _searchQuery.isEmpty ||
          req.employeeName.toLowerCase().contains(_searchQuery.toLowerCase()) ||
          req.employeeId.toLowerCase().contains(_searchQuery.toLowerCase()) ||
          req.reason.toLowerCase().contains(_searchQuery.toLowerCase());

      final matchesStatus =
          _statusFilter == 'All' ||
          req.status.toLowerCase() == _statusFilter.toLowerCase();

      final matchesType =
          _typeFilter == 'All' ||
          req.leaveType.toLowerCase() == _typeFilter.toLowerCase();

      return matchesSearch && matchesStatus && matchesType;
    }).toList();
  }

  int get pendingCount =>
      requests.where((r) => r.status.toLowerCase() == 'pending').length;

  /// Initialize or re-attach the Firestore collection listener
  void initStream({bool force = false}) {
    final fs = firestore;
    if (Firebase.apps.isEmpty || fs == null) {
      _isLoading = false;
      notifyListeners();
      return;
    }

    if (_subscription != null && !force && _requests.isNotEmpty) {
      return;
    }

    _subscription?.cancel();
    _isLoading = _requests.isEmpty;
    _errorMessage = null;
    notifyListeners();

    _subscription = fs
        .collection(AppConstants.colLeaveRequests)
        .snapshots()
        .listen(
          (snapshot) {
            final list = <LeaveRequest>[];
            for (final doc in snapshot.docs) {
              try {
                final data = doc.data();
                final role = (data['role'] ?? data['userRole'] ?? '').toString();
                final empId = (data['employeeId'] ?? data['empId'] ?? data['employee_id'] ?? data['id'] ?? '')
                    .toString();
                final uid = (data['userId'] ?? data['uid'] ?? '').toString();
                final resolvedName =
                    _employeeNameMap[empId] ??
                    (uid.isNotEmpty ? _employeeNameMap[uid] : null) ??
                    data['employeeName']?.toString() ??
                    data['name']?.toString() ??
                    data['Username']?.toString();

                if (_isExcludedRaw(empId: empId, uid: uid, name: resolvedName, role: role)) {
                  continue;
                }

                final resolvedPhoto = data['photoUrl']?.toString() ??
                    _employeePhotoMap[empId] ??
                    (uid.isNotEmpty ? _employeePhotoMap[uid] : null) ??
                    (resolvedName != null ? _employeePhotoMap[resolvedName] : null);

                final req = LeaveRequest.fromFirestore(doc, resolvedName, resolvedPhoto);
                if (!_isExcludedRequest(req)) {
                  list.add(req);
                }
              } catch (e) {
                debugPrint('[LeaveRepository] Error parsing leave doc ${doc.id}: $e');
              }
            }

            list.sort((a, b) => b.appliedAt.compareTo(a.appliedAt));
            _requests = list;
            _isLoading = false;
            _errorMessage = null;
            notifyListeners();
          },
          onError: (err) {
            debugPrint('[LeaveRepository] Stream error: $err');
            _errorMessage = 'Failed to load leave requests: $err';
            _isLoading = false;
            notifyListeners();
          },
        );
  }

  Future<void> refresh() async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();
    initStream(force: true);
  }

  void setSearchQuery(String q) {
    _searchQuery = q;
    notifyListeners();
  }

  void setStatusFilter(String s) {
    _statusFilter = s;
    notifyListeners();
  }

  void setTypeFilter(String t) {
    _typeFilter = t;
    notifyListeners();
  }

  /// Approve leave request with atomic attendance synchronization
  Future<void> approveRequest(
    String id, {
    String? adminRemarks,
    String? adminUid,
    String? adminName,
  }) async {
    if (Firebase.apps.isEmpty || firestore == null) return;

    final req = _requests.firstWhere(
      (r) => r.id == id,
      orElse: () => throw Exception('Leave request not found'),
    );

    if (req.status.toLowerCase() != 'pending') {
      debugPrint('[LeaveRepository] Skipping approval: request $id is already ${req.status}');
      return;
    }

    try {
      await _firestoreService.processLeaveDecision(
        requestId: id,
        userId: req.userId ?? '',
        employeeId: req.employeeId,
        employeeName: req.employeeName,
        dates: req.dates,
        decision: 'Approved',
        adminUid: adminUid ?? 'admin',
        adminName: adminName ?? 'Administrator',
        adminRemarks: adminRemarks ?? 'Approved by Admin',
        leaveType: req.leaveType,
      );
    } catch (e) {
      debugPrint('[LeaveRepository] Error approving request: $e');
      rethrow;
    }
  }

  /// Reject leave request with admin feedback
  Future<void> rejectRequest(
    String id, {
    String? adminRemarks,
    String? adminUid,
    String? adminName,
  }) async {
    if (Firebase.apps.isEmpty || firestore == null) return;

    final req = _requests.firstWhere(
      (r) => r.id == id,
      orElse: () => throw Exception('Leave request not found'),
    );

    if (req.status.toLowerCase() != 'pending') {
      debugPrint('[LeaveRepository] Skipping rejection: request $id is already ${req.status}');
      return;
    }

    try {
      await _firestoreService.processLeaveDecision(
        requestId: id,
        userId: req.userId ?? '',
        employeeId: req.employeeId,
        employeeName: req.employeeName,
        dates: req.dates,
        decision: 'Rejected',
        adminUid: adminUid ?? 'admin',
        adminName: adminName ?? 'Administrator',
        adminRemarks: adminRemarks ?? 'Declined by Admin',
        leaveType: req.leaveType,
      );
    } catch (e) {
      debugPrint('[LeaveRepository] Error rejecting request: $e');
      rethrow;
    }
  }

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }
}
