import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../core/constants/app_constants.dart';
import '../models/eod_report.dart';

class EodRepository extends ChangeNotifier {
  final FirebaseFirestore? _firestore;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _subscription;

  List<EodReport> _reports = [];
  bool _isLoading = true;
  String? _errorMessage;
  String _searchQuery = '';
  String _selectedMonth = DateFormat('MMMM yyyy').format(DateTime.now());
  Map<String, String> _employeeNameMap = {};
  Map<String, String> _employeePhotoMap = {};
  Set<String> _excludedAdminIds = {};
  Set<String> _excludedAdminNames = {};

  EodRepository({FirebaseFirestore? firestore})
      : _firestore =
            firestore ?? (Firebase.apps.isNotEmpty ? FirebaseFirestore.instance : null) {
    if (Firebase.apps.isEmpty || _firestore == null) {
      _isLoading = false;
    } else {
      _initStream();
    }
  }

  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  String get searchQuery => _searchQuery;
  String get selectedMonth => _selectedMonth;
  Map<String, String> get employeePhotoMap => Map.unmodifiable(_employeePhotoMap);

  bool _isExcludedReport(EodReport r) {
    if (_excludedAdminIds.contains(r.employeeId)) return true;
    if (r.userId != null && _excludedAdminIds.contains(r.userId)) return true;
    final lowerName = r.employeeName.toLowerCase().trim();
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

    _reports = _reports                                                                                           
        .where((r) => !_isExcludedReport(r))
        .map((r) {
          final name = map[r.employeeId] ?? (r.userId != null ? map[r.userId] : null) ?? r.employeeName;
          final photo = _employeePhotoMap[r.employeeId] ??
              (r.userId != null ? _employeePhotoMap[r.userId] : null) ??
              _employeePhotoMap[name] ??
              r.photoUrl;
          return r.copyWith(
            employeeName: name,
            initials: EodReport.generateInitials(name),
            photoUrl: photo,
          );
        }).toList();
    notifyListeners();
  }

  List<EodReport> get allReports =>
      _reports.where((r) => !_isExcludedReport(r)).toList();

  List<EodReport> get reports {
    return _reports.where((r) {
      if (_isExcludedReport(r)) return false;

      final matchesSearch = _searchQuery.isEmpty ||
          r.employeeName.toLowerCase().contains(_searchQuery.toLowerCase()) ||
          r.employeeId.toLowerCase().contains(_searchQuery.toLowerCase()) ||
          r.project.toLowerCase().contains(_searchQuery.toLowerCase()) ||
          r.description.toLowerCase().contains(_searchQuery.toLowerCase()) ||
          r.tasksCompleted
              .any((t) => t.toLowerCase().contains(_searchQuery.toLowerCase()));
      return matchesSearch;
    }).toList();
  }

  void _initStream() {
    final fs = _firestore;
    if (Firebase.apps.isEmpty || fs == null) {
      _isLoading = false;
      notifyListeners();
      return;
    }

    _subscription?.cancel();
    _subscription =
        fs.collection(AppConstants.colEodReports).snapshots().listen(
      (snapshot) {
        final list = <EodReport>[];
        for (final doc in snapshot.docs) {
          final data = doc.data();
          final role = (data['role'] ?? data['userRole'] ?? '').toString();
          final uid = (data['userId'] ?? data['uid'] ?? '').toString();
          final empId = (data['employeeId'] ?? data['empId'] ?? '').toString();
          final resolvedName =
              _employeeNameMap[uid] ??
              (empId.isNotEmpty ? _employeeNameMap[empId] : null) ??
              data['employeeName']?.toString();

          if (_isExcludedRaw(empId: empId, uid: uid, name: resolvedName, role: role)) {
            continue;
          }

          final resolvedPhoto = data['photoUrl']?.toString() ??
              _employeePhotoMap[uid] ??
              (empId.isNotEmpty ? _employeePhotoMap[empId] : null) ??
              (resolvedName != null ? _employeePhotoMap[resolvedName] : null);

          final report = EodReport.fromFirestore(doc, resolvedName, resolvedPhoto);
          if (!_isExcludedReport(report)) {
            list.add(report);
          }
        }

        list.sort((a, b) => b.date.compareTo(a.date));
        _reports = list;
        _isLoading = false;
        _errorMessage = null;
        notifyListeners();
      },
      onError: (err) {
        debugPrint('[EodRepository] Stream error: $err');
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

  void setSelectedMonth(String m) {
    _selectedMonth = m;
    notifyListeners();
  }

  /// Add new EOD report to Firestore
  Future<void> addReport(EodReport report) async {
    final fs = _firestore;
    if (fs == null || Firebase.apps.isEmpty) return;

    try {
      final docId = report.id.isNotEmpty
          ? report.id
          : '${report.userId ?? report.employeeId}_${report.date}';

      await fs
          .collection(AppConstants.colEodReports)
          .doc(docId)
          .set(report.toFirestore(), SetOptions(merge: true));
    } catch (e) {
      debugPrint('[EodRepository] Error adding report: $e');
      rethrow;
    }
  }

  /// Mark report as reviewed by admin
  Future<void> reviewReport(String docId, String adminUid) async {
    final fs = _firestore;
    if (fs == null || Firebase.apps.isEmpty) return;

    try {
      await fs.collection(AppConstants.colEodReports).doc(docId).update({
        'reviewedBy': adminUid,
        'reviewedAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      debugPrint('[EodRepository] Error reviewing report: $e');
      rethrow;
    }
  }

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }
}
