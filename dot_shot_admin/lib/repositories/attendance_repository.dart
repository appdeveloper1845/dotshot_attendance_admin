import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../core/constants/app_constants.dart';
import '../core/services/firestore_service.dart';
import '../models/attendance_record.dart';
import '../models/employee.dart';
import '../models/leave_request.dart';
import '../models/admin_leave.dart';

enum AttendanceDayStatus { present, halfDay, absent, weekOff, leave, pendingLeave, officeLeave, publicHoliday, emergencyLeave, customLeave }

class AttendanceRepository extends ChangeNotifier {
  final FirebaseFirestore? _firestore;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _todaySubscription;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _monthSubscription;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _recentActivitySubscription;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _leaveSubscription;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _adminLeaveSubscription;

  List<AttendanceRecord> _todayRecords = [];
  List<AttendanceRecord> _monthRecords = [];
  List<AttendanceRecord> _recentRecords = [];
  List<LeaveRequest> _approvedLeaves = [];
  List<AdminLeave> _adminLeaves = [];
  List<Employee> _activeEmployees = [];

  bool _isLoadingToday = true;
  bool _isLoadingMonth = true;
  String? _errorMessage;

  static DateTime getLatestValidAttendanceDate([DateTime? baseDate]) {
    final nowIst = baseDate ?? FirestoreService.nowIst;
    DateTime date = DateTime(nowIst.year, nowIst.month, nowIst.day);
    final today = FirestoreService.nowIst;
    final todayMidnight = DateTime(today.year, today.month, today.day);
    if (date.isAfter(todayMidnight)) {
      date = todayMidnight;
    }
    // Skip Sundays
    while (date.weekday == DateTime.sunday) {
      date = date.subtract(const Duration(days: 1));
    }
    return date;
  }

  DateTime _selectedDate = getLatestValidAttendanceDate();
  String _selectedMonth = DateFormat('MMMM yyyy').format(getLatestValidAttendanceDate());
  String _selectedEmployee = 'All Employees';
  String? _selectedEmployeeId;
  String _searchQuery = '';
  String _selectedStatusFilter = 'All';

  Map<String, String> _employeeNameMap = {};
  Map<String, String> _employeePhotoMap = {};
  Set<String> _excludedAdminIds = {};
  Set<String> _excludedAdminNames = {};

  AttendanceRepository({FirebaseFirestore? firestore})
      : _firestore =
            firestore ??
            (Firebase.apps.isNotEmpty ? FirebaseFirestore.instance : null) {
    if (Firebase.apps.isEmpty || _firestore == null) {
      _isLoadingToday = false;
      _isLoadingMonth = false;
    } else {
      _initTodayStream();
      _initMonthStream();
      _initRecentActivityStream();
      _initApprovedLeaveStream();
      _initAdminLeaveStream();
    }
  }

  bool get isLoading => _isLoadingToday || _isLoadingMonth;
  String? get errorMessage => _errorMessage;
  DateTime get selectedDate => _selectedDate;
  String get selectedMonth => _selectedMonth;
  String get selectedEmployee => _selectedEmployee;
  String? get selectedEmployeeId => _selectedEmployeeId;
  String get searchQuery => _searchQuery;
  String get selectedStatusFilter => _selectedStatusFilter;
  Map<String, String> get employeePhotoMap => Map.unmodifiable(_employeePhotoMap);
  List<Employee> get activeEmployees => List.unmodifiable(_activeEmployees);
  List<AdminLeave> get adminLeaves => List.unmodifiable(_adminLeaves);

  bool _isExcludedRecord(AttendanceRecord record) {
    if (_excludedAdminIds.contains(record.employeeId)) return true;
    if (record.uid != null && _excludedAdminIds.contains(record.uid)) return true;
    final lowerName = record.employeeName.toLowerCase().trim();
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

  /// Check if an employee is on approved leave for a specific date (YYYY-MM-DD in IST).
  /// Matches primarily by Firebase UID (fallback to employeeId).
  LeaveRequest? _findApprovedLeaveForEmployee(Employee emp, String targetDateKey) {
    for (final req in _approvedLeaves) {
      if (req.status.toLowerCase().trim() != 'approved') continue;

      bool match = false;
      if (emp.uid.isNotEmpty && req.userId == emp.uid) {
        match = true;
      } else if (emp.id.isNotEmpty && (req.employeeId == emp.id || req.employeeId == emp.uid)) {
        match = true;
      }

      if (match) {
        if (req.dates.contains(targetDateKey) ||
            req.selectedDates.contains(targetDateKey) ||
            req.date == targetDateKey) {
          return req;
        }
      }
    }
    return null;
  }

  /// Calculates Attendance list for ALL active employees on [_selectedDate].
  /// Status resolution priority for the specific date:
  /// 1. If checked in -> 'Present' / 'Working' / 'Half Day' / 'On Break' (MUST NOT be Leave or Absent)
  /// 2. If NOT checked in & has approved leave -> 'Leave' (neither Present nor Absent)
  /// 3. If NOT checked in & NO approved leave -> 'Absent' (or 'Week Off' on Sundays)
  /// Calculates Attendance list for ALL active employees on [_selectedDate].
  /// Status resolution priority for the specific date:
  /// 1. If checked in -> 'Present' / 'Working' / 'Half Day' / 'On Break' (MUST NOT be Leave or Absent)
  /// 2. If NOT checked in & has approved leave -> 'Leave' (neither Present nor Absent)
  /// 3. If NOT checked in & NO approved leave -> 'Absent'
  /// Note: Future dates and Sundays return an empty list (no attendance data shown).
  List<AttendanceRecord> get todayRecords {
    final nowIst = FirestoreService.nowIst;
    final todayMidnight = DateTime(nowIst.year, nowIst.month, nowIst.day);
    final selMidnight = DateTime(_selectedDate.year, _selectedDate.month, _selectedDate.day);

    // If selected date is in the future or is Sunday, return no attendance data
    if (_selectedDate.weekday == DateTime.sunday || selMidnight.isAfter(todayMidnight)) {
      return [];
    }

    final todayKey = FirestoreService.formatDateKey(_selectedDate);
    final cleanTodayRecords = _todayRecords.where((r) => !_isExcludedRecord(r)).toList();

    // Also consider matching records in _monthRecords for this exact date
    final monthMatching = _monthRecords.where((r) => r.dateKey == todayKey && !_isExcludedRecord(r)).toList();

    // Map existing attendance records by UID (primary) and Employee ID (secondary)
    final uidRecordMap = <String, AttendanceRecord>{};
    final empIdRecordMap = <String, AttendanceRecord>{};

    for (final r in [...monthMatching, ...cleanTodayRecords]) {
      if (r.uid != null && r.uid!.isNotEmpty) {
        uidRecordMap[r.uid!] = r;
      }
      if (r.employeeId.isNotEmpty) {
        empIdRecordMap[r.employeeId] = r;
      }
    }

    final result = <AttendanceRecord>[];
    final accountedUids = <String>{};
    final accountedEmpIds = <String>{};

    // 1. Process all active roster employees
    for (final emp in _activeEmployees) {
      if (emp.isAdmin || !emp.isEmployee) continue;

      final resolvedName = Employee.cleanNameOf(
        _employeeNameMap[emp.id] ??
            (emp.uid.isNotEmpty ? _employeeNameMap[emp.uid] : null) ??
            emp.name,
      );
      final resolvedPhoto = _employeePhotoMap[emp.id] ??
          (emp.uid.isNotEmpty ? _employeePhotoMap[emp.uid] : null) ??
          emp.photoUrl;

      // Check if an existing attendance record exists for today in Firebase
      final AttendanceRecord? match = (emp.uid.isNotEmpty ? uidRecordMap[emp.uid] : null) ??
          empIdRecordMap[emp.id] ??
          (emp.uid.isNotEmpty ? empIdRecordMap[emp.uid] : null);

      final bool hasValidCheckIn = match != null &&
          !match.isAbsent &&
          match.status.toLowerCase().trim() != 'absent' &&
          !match.isOnLeave &&
          match.status.toLowerCase().trim() != 'leave' &&
          (match.checkInTime != null ||
              (match.checkIn != '-- : --' && match.checkIn.isNotEmpty && match.checkIn != '--') ||
              match.isPresent ||
              match.isWorking ||
              match.isHalfDay ||
              match.isOnBreak ||
              match.status.toLowerCase().trim() == 'present' ||
              match.status.toLowerCase().trim() == 'working' ||
              match.status.toLowerCase().trim() == 'full day' ||
              match.status.toLowerCase().trim() == 'half day' ||
              match.status.toLowerCase().trim() == 'half-day' ||
              match.status.toLowerCase().trim() == 'on break');

      // Check for Approved Leave for the EXACT date
      final approvedLeave = _findApprovedLeaveForEmployee(emp, todayKey);

      if (hasValidCheckIn) {
        // Priority 1: Successfully checked in today -> Present / Working / Half Day / On Break
        result.add(match.copyWith(
          employeeId: emp.id.isNotEmpty ? emp.id : match.employeeId,
          uid: emp.uid.isNotEmpty ? emp.uid : match.uid,
          employeeName: resolvedName,
          initials: emp.initials,
          photoUrl: resolvedPhoto ?? match.photoUrl,
        ));
      } else if (approvedLeave != null) {
        // Priority 2: No check-in today, but approved leave applies to today -> Leave
        result.add(
          AttendanceRecord(
            id: 'leave_${emp.id}_$todayKey',
            uid: emp.uid.isNotEmpty ? emp.uid : null,
            employeeId: emp.id,
            employeeName: resolvedName,
            initials: emp.initials,
            dateKey: todayKey,
            date: _selectedDate,
            checkIn: '--',
            checkOut: '--',
            workTime: '--',
            status: 'Leave',
            leaveType: approvedLeave.leaveType,
            leaveReason: approvedLeave.reason,
            leaveStatus: 'Approved',
            locationVerified: true,
            faceVerified: false,
            photoUrl: resolvedPhoto,
          ),
        );
      } else if (findAdminLeaveForDate(todayKey) != null && findAdminLeaveForDate(todayKey)!.doesNotCountAsAbsence) {
        // Priority 3: Office Leave, Public Holiday, or Week Off declared by Admin -> Not counted as absence!
        final adminLeave = findAdminLeaveForDate(todayKey)!;
        result.add(
          AttendanceRecord(
            id: 'admin_leave_${emp.id}_$todayKey',
            uid: emp.uid.isNotEmpty ? emp.uid : null,
            employeeId: emp.id,
            employeeName: resolvedName,
            initials: emp.initials,
            dateKey: todayKey,
            date: _selectedDate,
            checkIn: '--',
            checkOut: '--',
            workTime: '--',
            status: adminLeave.leaveType,
            leaveType: adminLeave.leaveType,
            leaveReason: adminLeave.message,
            leaveStatus: adminLeave.leaveType,
            locationVerified: true,
            faceVerified: false,
            photoUrl: resolvedPhoto,
          ),
        );
      } else {
        // Priority 4: No check-in and no approved leave -> Absent
        result.add(
          AttendanceRecord(
            id: 'absent_${emp.id}_$todayKey',
            uid: emp.uid.isNotEmpty ? emp.uid : null,
            employeeId: emp.id,
            employeeName: resolvedName,
            initials: emp.initials,
            dateKey: todayKey,
            date: _selectedDate,
            checkIn: '--',
            checkOut: '--',
            workTime: '--',
            status: 'Absent',
            locationVerified: false,
            faceVerified: false,
            photoUrl: resolvedPhoto,
          ),
        );
      }

      if (emp.uid.isNotEmpty) accountedUids.add(emp.uid);
      if (emp.id.isNotEmpty) accountedEmpIds.add(emp.id);
    }

    // 2. Include any non-admin check-in record not in _activeEmployees
    for (final r in cleanTodayRecords) {
      final isAccounted = (r.uid != null && accountedUids.contains(r.uid)) ||
          accountedEmpIds.contains(r.employeeId);
      if (!isAccounted) {
        result.add(r);
        if (r.uid != null && r.uid!.isNotEmpty) accountedUids.add(r.uid!);
        if (r.employeeId.isNotEmpty) accountedEmpIds.add(r.employeeId);
      }
    }

    // Sort order: Working/On Break first, then Present/Full Day, then Half Day, then Leave, then Absent
    int statusPriority(AttendanceRecord r) {
      if (r.isWorking || r.status.toLowerCase().trim() == 'on break') return 0;
      if (r.isPresent || r.isFullDay) return 1;
      if (r.isHalfDay) return 2;
      if (r.isOnLeave) return 3;
      return 4; // Absent
    }

    result.sort((a, b) {
      final pA = statusPriority(a);
      final pB = statusPriority(b);
      if (pA != pB) return pA.compareTo(pB);
      return a.employeeName.toLowerCase().compareTo(b.employeeName.toLowerCase());
    });

    return result;
  }

  /// Raw attendance records for today from Firestore (excluding synthesized absent/leave)
  List<AttendanceRecord> get rawTodayRecords {
    final nowIst = FirestoreService.nowIst;
    final todayMidnight = DateTime(nowIst.year, nowIst.month, nowIst.day);
    final selMidnight = DateTime(_selectedDate.year, _selectedDate.month, _selectedDate.day);
    if (_selectedDate.weekday == DateTime.sunday || selMidnight.isAfter(todayMidnight)) {
      return [];
    }
    return _todayRecords.where((r) => !_isExcludedRecord(r)).toList();
  }

  /// Attendance records based on selected employee filter
  List<AttendanceRecord> get allRecords => _selectedEmployee == 'All Employees'
      ? rawTodayRecords
      : _selectedEmployee == 'Today'
      ? todayRecords
      : rawTodayRecords
            .where(
              (r) =>
                  r.employeeName == _selectedEmployee ||
                  r.employeeId == _selectedEmployee ||
                  (r.uid != null && r.uid == _selectedEmployee),
            )
            .toList();

  /// Attendance records for recent activity feed
  List<AttendanceRecord> get allActivityRecords {
    final seen = <String>{};
    final result = <AttendanceRecord>[];

    for (final r in rawTodayRecords) {
      if (_isExcludedRecord(r)) continue;
      final key = '${r.dateKey}_${(r.uid != null && r.uid!.isNotEmpty) ? r.uid : r.employeeId}';
      if (seen.add(key)) {
        result.add(r);
      }
    }

    for (final r in _recentRecords) {
      if (_isExcludedRecord(r)) continue;
      final key = '${r.dateKey}_${(r.uid != null && r.uid!.isNotEmpty) ? r.uid : r.employeeId}';
      if (seen.add(key)) {
        result.add(r);
      }
    }

    result.sort((a, b) => b.date.compareTo(a.date));
    return result;
  }

  /// Filtered today records for the Attendance Table / List
  List<AttendanceRecord> get filteredTodayRecords {
    var list = todayRecords;

    // 1. Filter by Selected Employee ID / Name if active
    if (_selectedEmployeeId != null &&
        _selectedEmployeeId!.isNotEmpty &&
        _selectedEmployeeId != 'all') {
      list = list.where((r) {
        return r.uid == _selectedEmployeeId ||
            r.employeeId == _selectedEmployeeId ||
            r.id == _selectedEmployeeId;
      }).toList();
    } else if (_selectedEmployee != 'All Employees' && _selectedEmployee != 'Today') {
      list = list.where((r) {
        return r.employeeName == _selectedEmployee ||
            r.employeeId == _selectedEmployee ||
            (r.uid != null && r.uid == _selectedEmployee);
      }).toList();
    }

    // 2. Search query filter
    if (_searchQuery.trim().isNotEmpty) {
      final q = _searchQuery.trim().toLowerCase();
      list = list.where((r) {
        return r.employeeName.toLowerCase().contains(q) ||
            r.employeeId.toLowerCase().contains(q) ||
            (r.uid != null && r.uid!.toLowerCase().contains(q)) ||
            r.status.toLowerCase().contains(q);
      }).toList();
    }

    // 3. Status filter tab
    if (_selectedStatusFilter != 'All' && _selectedStatusFilter.isNotEmpty) {
      final sf = _selectedStatusFilter.toLowerCase().trim();
      list = list.where((r) {
        final st = r.status.toLowerCase().trim();
        if (sf == 'present') {
          return r.isPresent || st == 'working' || st == 'full day' || st == 'present';
        } else if (sf == 'half day') {
          return r.isHalfDay || st == 'half day' || st == 'half-day';
        } else if (sf == 'leave') {
          return r.isOnLeave || st == 'leave';
        } else if (sf == 'absent') {
          return r.isAbsent || st == 'absent';
        }
        return st == sf;
      }).toList();
    }

    return list;
  }

  /// Returns the currently selected employee's attendance record on [_selectedDate].
  /// If none selected, defaults to the first available record.
  AttendanceRecord? get selectedEmployeeRecord {
    final all = todayRecords;
    if (all.isEmpty) return null;

    if (_selectedEmployeeId != null &&
        _selectedEmployeeId!.isNotEmpty &&
        _selectedEmployeeId != 'all') {
      final match = all.firstWhere(
        (r) =>
            r.uid == _selectedEmployeeId ||
            r.employeeId == _selectedEmployeeId ||
            r.id == _selectedEmployeeId,
        orElse: () => all.first,
      );
      return match;
    }

    if (_selectedEmployee != 'All Employees' && _selectedEmployee != 'Today') {
      final match = all.firstWhere(
        (r) =>
            r.employeeName == _selectedEmployee ||
            r.employeeId == _selectedEmployee ||
            (r.uid != null && r.uid == _selectedEmployee),
        orElse: () => all.first,
      );
      return match;
    }

    return all.first;
  }

  List<AttendanceRecord> get monthRecords {
    final nowIst = FirestoreService.nowIst;
    final todayMidnight = DateTime(nowIst.year, nowIst.month, nowIst.day);
    return _monthRecords.where((r) {
      if (_isExcludedRecord(r)) return false;
      if (r.date.weekday == DateTime.sunday) return false;
      final rMidnight = DateTime(r.date.year, r.date.month, r.date.day);
      if (rMidnight.isAfter(todayMidnight)) return false;
      return true;
    }).toList();
  }

  /// Updates employee name/photo lookups, active employees roster, and approved leaves
  void updateEmployeeNames(
    Map<String, String> map, [
    Map<String, String>? photoMap,
    Set<String>? excludedAdminIds,
    Set<String>? excludedAdminNames,
    List<Employee>? activeEmployees,
    List<LeaveRequest>? leaveRequests,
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
    if (activeEmployees != null) {
      _activeEmployees = activeEmployees.where((e) => !e.isAdmin && e.isEmployee).toList();
    }
    if (leaveRequests != null) {
      _approvedLeaves = leaveRequests
          .where((l) => l.status.toLowerCase().trim() == 'approved')
          .toList();
    }

    AttendanceRecord resolveNameAndPhoto(AttendanceRecord record) {
      final name =
          map[record.employeeId] ??
          (record.uid == null ? null : map[record.uid]) ??
          map[record.employeeId.toLowerCase()] ??
          (record.uid == null ? null : map[record.uid!.toLowerCase()]) ??
          record.employeeName;
      final clean = Employee.cleanNameOf(name);
      final photo =
          _employeePhotoMap[record.employeeId] ??
          (record.uid == null ? null : _employeePhotoMap[record.uid]) ??
          _employeePhotoMap[clean] ??
          _employeePhotoMap[record.employeeName] ??
          record.photoUrl;
      return record.copyWith(
        employeeName: clean,
        initials: AttendanceRecord.generateInitials(clean),
        photoUrl: photo,
      );
    }

    _todayRecords = _todayRecords
        .where((r) => !_isExcludedRecord(r))
        .map(resolveNameAndPhoto)
        .toList();
    _monthRecords = _monthRecords
        .where((r) => !_isExcludedRecord(r))
        .map(resolveNameAndPhoto)
        .toList();
    _recentRecords = _recentRecords
        .where((r) => !_isExcludedRecord(r))
        .map(resolveNameAndPhoto)
        .toList();
    notifyListeners();
  }

  String? _resolveEmployeeName(Map<String, dynamic> data, String docId) {
    final empId = (data['employeeId'] ?? data['empId'] ?? '').toString().trim();
    final uid = (data['uid'] ?? data['userId'] ?? '').toString().trim();
    final docParts = docId.split('_');
    final docUid = docParts.length > 1 ? docParts.sublist(1).join('_') : '';

    if (empId.isNotEmpty && _employeeNameMap.containsKey(empId)) {
      return _employeeNameMap[empId];
    }
    if (uid.isNotEmpty && _employeeNameMap.containsKey(uid)) {
      return _employeeNameMap[uid];
    }
    if (docUid.isNotEmpty && _employeeNameMap.containsKey(docUid)) {
      return _employeeNameMap[docUid];
    }
    if (empId.isNotEmpty && _employeeNameMap.containsKey(empId.toLowerCase())) {
      return _employeeNameMap[empId.toLowerCase()];
    }
    if (uid.isNotEmpty && _employeeNameMap.containsKey(uid.toLowerCase())) {
      return _employeeNameMap[uid.toLowerCase()];
    }
    final docName = data['employeeName'] ??
        data['Username'] ??
        data['userName'] ??
        data['displayName'] ??
        data['fullName'] ??
        data['name'] ??
        data['empName'];
    if (docName != null && docName.toString().trim().isNotEmpty) {
      return Employee.cleanNameOf(docName.toString().trim());
    }
    return null;
  }

  void updateApprovedLeaves(List<LeaveRequest> requests) {
    _approvedLeaves = requests
        .where((l) => l.status.toLowerCase().trim() == 'approved')
        .toList();
    notifyListeners();
  }

  /// For unit & widget testing
  void setTestingData({
    List<AttendanceRecord>? todayRecords,
    List<Employee>? activeEmployees,
    List<LeaveRequest>? approvedLeaves,
    Set<String>? excludedAdminIds,
    Set<String>? excludedAdminNames,
  }) {
    if (todayRecords != null) _todayRecords = List.from(todayRecords);
    if (activeEmployees != null) {
      _activeEmployees = activeEmployees.where((e) => !e.isAdmin && e.isEmployee).toList();
    }
    if (approvedLeaves != null) {
      _approvedLeaves = approvedLeaves
          .where((l) => l.status.toLowerCase().trim() == 'approved')
          .toList();
    }
    if (excludedAdminIds != null) _excludedAdminIds = Set.from(excludedAdminIds);
    if (excludedAdminNames != null) _excludedAdminNames = Set.from(excludedAdminNames);
    _isLoadingToday = false;
    _isLoadingMonth = false;
    notifyListeners();
  }

  void _initApprovedLeaveStream() {
    final fs = _firestore;
    if (Firebase.apps.isEmpty || fs == null) return;

    _leaveSubscription?.cancel();
    _leaveSubscription = fs
        .collection(AppConstants.colLeaveRequests)
        .where('status', isEqualTo: 'Approved')
        .snapshots()
        .listen(
          (snapshot) {
            final list = <LeaveRequest>[];
            for (final doc in snapshot.docs) {
              final data = doc.data();
              final role = (data['role'] ?? data['userRole'] ?? '').toString();
              final empId = (data['employeeId'] ?? data['empId'] ?? '').toString();
              final uid = data['userId']?.toString() ?? data['uid']?.toString();
              final resolvedName =
                  _employeeNameMap[empId] ?? (uid != null ? _employeeNameMap[uid] : null);

              if (_isExcludedRaw(empId: empId, uid: uid, name: resolvedName, role: role)) {
                continue;
              }

              final resolvedPhoto = data['photoUrl']?.toString() ??
                  _employeePhotoMap[empId] ??
                  (uid != null ? _employeePhotoMap[uid] : null) ??
                  (resolvedName != null ? _employeePhotoMap[resolvedName] : null);
              final req = LeaveRequest.fromFirestore(doc, resolvedName, resolvedPhoto);
              if (req.status.toLowerCase().trim() == 'approved') {
                list.add(req);
              }
            }
            _approvedLeaves = list;
            notifyListeners();
          },
          onError: (err) {
            debugPrint('[AttendanceRepository] Approved leave stream error: $err');
          },
        );
  }

  void _initAdminLeaveStream() {
    final fs = _firestore;
    if (Firebase.apps.isEmpty || fs == null) return;

    _adminLeaveSubscription?.cancel();
    _adminLeaveSubscription = fs
        .collection(AppConstants.colAdminLeaves)
        .snapshots()
        .listen(
          (snapshot) {
            final list = <AdminLeave>[];
            for (final doc in snapshot.docs) {
              try {
                list.add(AdminLeave.fromFirestore(doc));
              } catch (e) {
                debugPrint('[AttendanceRepository] Error parsing admin leave doc ${doc.id}: $e');
              }
            }
            _adminLeaves = list;
            notifyListeners();
          },
          onError: (e) {
            debugPrint('[AttendanceRepository] Error listening to admin leaves: $e');
          },
        );
  }

  void updateAdminLeaves(List<AdminLeave> leaves) {
    _adminLeaves = leaves;
    notifyListeners();
  }

  AdminLeave? findAdminLeaveForDate(String dateKey) {
    for (final l in _adminLeaves) {
      if (l.isActive && l.dates.contains(dateKey)) {
        return l;
      }
    }
    return null;
  }

  void _initTodayStream() {
    final fs = _firestore;
    if (Firebase.apps.isEmpty || fs == null) {
      _isLoadingToday = false;
      notifyListeners();
      return;
    }

    final todayKey = FirestoreService.formatDateKey(_selectedDate);

    _todaySubscription?.cancel();
    _todaySubscription = fs
        .collection(AppConstants.colAttendance)
        .where('date', isEqualTo: todayKey)
        .snapshots()
        .listen(
          (snapshot) {
            final list = <AttendanceRecord>[];
            for (final doc in snapshot.docs) {
              final data = doc.data();
              final role = (data['role'] ?? data['userRole'] ?? '').toString();
              final empId = (data['employeeId'] ?? data['empId'] ?? '').toString();
              final uid = data['uid']?.toString();
              final resolvedName = _resolveEmployeeName(data, doc.id);

              if (_isExcludedRaw(empId: empId, uid: uid, name: resolvedName, role: role)) {
                continue;
              }

              final resolvedPhoto = data['photoUrl']?.toString() ??
                  _employeePhotoMap[empId] ??
                  (uid != null ? _employeePhotoMap[uid] : null) ??
                  (resolvedName != null ? _employeePhotoMap[resolvedName] : null);
              final rec = AttendanceRecord.fromFirestore(doc, resolvedName, resolvedPhoto);
              if (!_isExcludedRecord(rec)) {
                list.add(rec);
              }
            }
            _todayRecords = list;
            _isLoadingToday = false;
            notifyListeners();
          },
          onError: (err) {
            debugPrint('[AttendanceRepository] Today stream error: $err');
            _errorMessage = err.toString();
            _isLoadingToday = false;
            notifyListeners();
          },
        );
  }

  void _initRecentActivityStream() {
    final fs = _firestore;
    if (Firebase.apps.isEmpty || fs == null) return;

    _recentActivitySubscription?.cancel();
    _recentActivitySubscription = fs
        .collection(AppConstants.colAttendance)
        .orderBy('date', descending: true)
        .limit(20)
        .snapshots()
        .listen(
          (snapshot) {
            final list = <AttendanceRecord>[];
            for (final doc in snapshot.docs) {
              final data = doc.data();
              final role = (data['role'] ?? data['userRole'] ?? '').toString();
              final empId = (data['employeeId'] ?? data['empId'] ?? '').toString();
              final uid = data['uid']?.toString();
              final resolvedName = _resolveEmployeeName(data, doc.id);

              if (_isExcludedRaw(empId: empId, uid: uid, name: resolvedName, role: role)) {
                continue;
              }

              final resolvedPhoto = data['photoUrl']?.toString() ??
                  _employeePhotoMap[empId] ??
                  (uid != null ? _employeePhotoMap[uid] : null) ??
                  (resolvedName != null ? _employeePhotoMap[resolvedName] : null);
              final rec = AttendanceRecord.fromFirestore(doc, resolvedName, resolvedPhoto);
              if (!_isExcludedRecord(rec)) {
                list.add(rec);
              }
            }
            _recentRecords = list;
            notifyListeners();
          },
          onError: (err) {
            debugPrint('[AttendanceRepository] Recent stream error: $err');
          },
        );
  }

  void _initMonthStream() {
    final fs = _firestore;
    if (Firebase.apps.isEmpty || fs == null) {
      _isLoadingMonth = false;
      notifyListeners();
      return;
    }

    DateTime parsedMonth;
    try {
      parsedMonth = DateFormat('MMMM yyyy').parse(_selectedMonth);
    } catch (_) {
      parsedMonth = _selectedDate;
    }

    final startKey =
        '${parsedMonth.year}-${parsedMonth.month.toString().padLeft(2, '0')}-01';
    final lastDay = DateTime(parsedMonth.year, parsedMonth.month + 1, 0).day;
    final endKey =
        '${parsedMonth.year}-${parsedMonth.month.toString().padLeft(2, '0')}-${lastDay.toString().padLeft(2, '0')}';

    _monthSubscription?.cancel();
    _monthSubscription = fs
        .collection(AppConstants.colAttendance)
        .where('date', isGreaterThanOrEqualTo: startKey)
        .where('date', isLessThanOrEqualTo: endKey)
        .snapshots()
        .listen(
          (snapshot) {
            final list = <AttendanceRecord>[];
            for (final doc in snapshot.docs) {
              final data = doc.data();
              final role = (data['role'] ?? data['userRole'] ?? '').toString();
              final empId = (data['employeeId'] ?? data['empId'] ?? '').toString();
              final uid = data['uid']?.toString();
              final resolvedName = _resolveEmployeeName(data, doc.id);

              if (_isExcludedRaw(empId: empId, uid: uid, name: resolvedName, role: role)) {
                continue;
              }

              final resolvedPhoto = data['photoUrl']?.toString() ??
                  _employeePhotoMap[empId] ??
                  (uid != null ? _employeePhotoMap[uid] : null) ??
                  (resolvedName != null ? _employeePhotoMap[resolvedName] : null);
              final rec = AttendanceRecord.fromFirestore(doc, resolvedName, resolvedPhoto);
              if (!_isExcludedRecord(rec)) {
                list.add(rec);
              }
            }
            _monthRecords = list;
            _isLoadingMonth = false;
            notifyListeners();
          },
          onError: (err) {
            debugPrint('[AttendanceRepository] Month stream error: $err');
            _errorMessage = err.toString();
            _isLoadingMonth = false;
            notifyListeners();
          },
        );
  }

  void selectDate(DateTime date) {
    _selectedDate = date;
    final newMonth = DateFormat('MMMM yyyy').format(date);
    final monthChanged = newMonth != _selectedMonth;
    _selectedMonth = newMonth;
    _initTodayStream();
    if (monthChanged) {
      _initMonthStream();
    }
    notifyListeners();
  }

  void previousMonth() {
    try {
      final parsed = DateFormat('MMMM yyyy').parse(_selectedMonth);
      final prev = DateTime(parsed.year, parsed.month - 1, 1);
      selectMonth(DateFormat('MMMM yyyy').format(prev));
    } catch (_) {}
  }

  void nextMonth() {
    try {
      final parsed = DateFormat('MMMM yyyy').parse(_selectedMonth);
      final next = DateTime(parsed.year, parsed.month + 1, 1);
      selectMonth(DateFormat('MMMM yyyy').format(next));
    } catch (_) {}
  }

  void selectMonth(String month) {
    _selectedMonth = month;
    try {
      final parsed = DateFormat('MMMM yyyy').parse(month);
      final lastDay = DateTime(parsed.year, parsed.month + 1, 0).day;
      final targetDay = _selectedDate.day.clamp(1, lastDay);
      _selectedDate = DateTime(parsed.year, parsed.month, targetDay);
    } catch (_) {}
    _initTodayStream();
    _initMonthStream();
    notifyListeners();
  }

  void selectEmployee(String emp) {
    _selectedEmployee = emp;
    if (emp == 'All Employees' || emp == 'Today') {
      _selectedEmployeeId = null;
    } else {
      final cleanTarget = Employee.cleanNameOf(emp).toLowerCase();
      final match = _activeEmployees.firstWhere(
        (e) =>
            e.cleanName.toLowerCase() == cleanTarget ||
            e.name.toLowerCase() == cleanTarget ||
            e.name == emp ||
            e.id == emp ||
            e.uid == emp,
        orElse: () => _activeEmployees.isNotEmpty
            ? _activeEmployees.first
            : const Employee(
                id: '',
                name: '',
                email: '',
                department: '',
                faceIdStatus: '',
                initials: '',
              ),
      );
      if (match.id.isNotEmpty) {
        _selectedEmployeeId = match.uid.isNotEmpty ? match.uid : match.id;
      }
    }
    notifyListeners();
  }

  void selectEmployeeId(String? idOrUid) {
    _selectedEmployeeId = (idOrUid == null || idOrUid == 'all') ? null : idOrUid;
    if (_selectedEmployeeId == null) {
      _selectedEmployee = 'All Employees';
    } else {
      final match = _activeEmployees.firstWhere(
        (e) => e.uid == _selectedEmployeeId || e.id == _selectedEmployeeId,
        orElse: () => _activeEmployees.isNotEmpty
            ? _activeEmployees.first
            : const Employee(
                id: '',
                name: '',
                email: '',
                department: '',
                faceIdStatus: '',
                initials: '',
              ),
      );
      if (match.name.isNotEmpty) {
        _selectedEmployee = match.cleanName;
      }
    }
    notifyListeners();
  }

  void setSearchQuery(String query) {
    _searchQuery = query;
    notifyListeners();
  }

  void setStatusFilter(String filter) {
    _selectedStatusFilter = filter;
    notifyListeners();
  }

  /// Calendar Day Status for the active month
  AttendanceDayStatus? getStatusForDay(int day) {
    DateTime parsed;
    try {
      parsed = DateFormat('MMMM yyyy').parse(_selectedMonth);
    } catch (_) {
      parsed = _selectedDate;
    }
    final targetDate = DateTime(parsed.year, parsed.month, day);
    final nowIst = FirestoreService.nowIst;
    final todayMidnight = DateTime(nowIst.year, nowIst.month, nowIst.day);

    final key =
        '${parsed.year}-${parsed.month.toString().padLeft(2, '0')}-${day.toString().padLeft(2, '0')}';

    // 1. Check for Admin Declared Leave (displays even on future dates or past dates)
    final adminLeave = findAdminLeaveForDate(key);
    if (adminLeave != null) {
      switch (adminLeave.leaveType) {
        case AppConstants.leaveTypeOfficeLeave:
          return AttendanceDayStatus.officeLeave;
        case AppConstants.leaveTypePublicHoliday:
          return AttendanceDayStatus.publicHoliday;
        case AppConstants.leaveTypeWeekOff:
          return AttendanceDayStatus.weekOff;
        case AppConstants.leaveTypeEmergencyLeave:
          return AttendanceDayStatus.emergencyLeave;
        case AppConstants.leaveTypeCustomLeave:
          return AttendanceDayStatus.customLeave;
      }
    }

    // Sundays do not show attendance status unless marked with admin leave
    if (targetDate.weekday == DateTime.sunday) {
      return null;
    }

    final dayRecords = monthRecords.where((r) => r.dateKey == key).toList();

    // If an individual employee is selected:
    if (_selectedEmployeeId != null &&
        _selectedEmployeeId!.isNotEmpty &&
        _selectedEmployeeId != 'all') {
      final empRecord = dayRecords.where((r) {
        return r.uid == _selectedEmployeeId ||
            r.employeeId == _selectedEmployeeId ||
            r.employeeName == _selectedEmployee;
      }).firstOrNull;

      if (empRecord != null) {
        if (empRecord.isHalfDay) return AttendanceDayStatus.halfDay;
        if (empRecord.isOnLeave) return AttendanceDayStatus.leave;
        if (empRecord.isPresent || empRecord.isWorking) return AttendanceDayStatus.present;
        return AttendanceDayStatus.absent;
      }

      // Check if employee had approved leave for that day
      final emp = _activeEmployees.where((e) {
        return e.uid == _selectedEmployeeId || e.id == _selectedEmployeeId;
      }).firstOrNull;

      if (emp != null) {
        final leave = _findApprovedLeaveForEmployee(emp, key);
        if (leave != null) return AttendanceDayStatus.leave;
      }

      if (targetDate.isBefore(todayMidnight)) {
        return AttendanceDayStatus.absent;
      }
      return null;
    }

    // All employees view:
    if (dayRecords.isEmpty) {
      if (targetDate.isBefore(todayMidnight)) {
        return AttendanceDayStatus.absent;
      }
      return null;
    }

    if (dayRecords.any((r) => r.isPresent || r.isWorking)) {
      return AttendanceDayStatus.present;
    }
    if (dayRecords.any((r) => r.isHalfDay)) return AttendanceDayStatus.halfDay;
    if (dayRecords.any((r) => r.isOnLeave)) return AttendanceDayStatus.leave;
    return AttendanceDayStatus.absent;
  }

  /// Summary statistics for the selected day across all active roster employees.
  /// Categorizes every active employee dynamically into: Present, Half Day, Leave, Absent.
  Map<String, int> get daySummary {
    int present = 0;
    int halfDay = 0;
    int leave = 0;
    int working = 0;
    int late = 0;
    int onBreak = 0;
    int absent = 0;
    int gpsViolations = 0;

    for (final r in todayRecords) {
      final statusLower = r.status.toLowerCase().trim();

      if (r.isOnLeave ||
          statusLower == 'leave' ||
          statusLower == 'approved leave' ||
          statusLower == 'office leave' ||
          statusLower == 'public holiday' ||
          statusLower == 'week off' ||
          statusLower == 'emergency leave' ||
          statusLower == 'custom leave') {
        leave++;
      } else if (r.isAbsent || statusLower == 'absent') {
        absent++;
      } else if (r.isHalfDay || statusLower == 'half day' || statusLower == 'half-day') {
        halfDay++;
      } else {
        present++;
        if (r.isWorking || statusLower == 'working') {
          working++;
        }
      }

      if (r.isOnBreak || statusLower == 'on break') onBreak++;

      if (r.checkInTime != null) {
        if (r.checkInTime!.hour > AppConstants.lateCutoffHour ||
            (r.checkInTime!.hour == AppConstants.lateCutoffHour &&
                r.checkInTime!.minute > AppConstants.lateCutoffMinute)) {
          late++;
        }
      }

      if (r.checkInTime != null && !r.locationVerified) gpsViolations++;
    }

    return {
      'Present': present,
      'Half Day': halfDay,
      'Working': working,
      'On Break': onBreak,
      'Leave': leave,
      'Absent': absent,
      'Late Check-in': late,
      'GPS Violations': gpsViolations,
    };
  }

  /// Daily statistics for Attendance Screen Top Stat Cards for [_selectedDate].
  /// Accurately reflects dynamic status counts for the selected date.
  Map<String, dynamic> get selectedDayStats {
    final summary = daySummary;
    final total = _activeEmployees.where((e) => !e.isAdmin && e.isEmployee).length;
    final effectiveTotal = total > 0 ? total : todayRecords.length;

    final present = summary['Present'] ?? 0;
    final halfDay = summary['Half Day'] ?? 0;
    final leave = summary['Leave'] ?? 0;
    final absent = summary['Absent'] ?? 0;

    final presentPct = effectiveTotal > 0
        ? '${((present / effectiveTotal) * 100).toStringAsFixed(0)}%'
        : '0%';

    return {
      'total': effectiveTotal,
      'present': present,
      'presentRate': '$presentPct of staff',
      'halfDay': halfDay,
      'halfDayRate': '$halfDay employees',
      'leave': leave,
      'leaveRate': '$leave approved',
      'absent': absent,
      'absentRate': '$absent employees',
    };
  }

  /// Monthly stats for Attendance screen stat cards
  Map<String, dynamic> get monthStats {
    int present = 0;
    int halfDay = 0;
    int leave = 0;
    int absent = 0;

    final records = monthRecords;
    for (final r in records) {
      if (r.isHalfDay) {
        halfDay++;
      } else if (r.isPresent || r.isWorking) {
        present++;
      } else if (r.isOnLeave) {
        leave++;
      } else if (r.isAbsent) {
        absent++;
      }
    }

    final totalLogs = records.length;
    final presentPct = totalLogs > 0
        ? '${((present / totalLogs) * 100).toStringAsFixed(1)}%'
        : '0%';
    final halfDayPct = totalLogs > 0
        ? '${((halfDay / totalLogs) * 100).toStringAsFixed(1)}%'
        : '0%';

    return {
      'present': present,
      'presentRate': '$presentPct rate',
      'halfDay': halfDay,
      'halfDayRate': halfDayPct,
      'leave': leave,
      'leaveRate': '$leave approved',
      'absent': absent,
      'absentRate': '$absent logged',
    };
  }

  /// Dynamic 7-day attendance overview data for Sun-Sat of the selected week/month
  List<Map<String, dynamic>> getWeekOverviewData([String? targetMonth]) {
    final monthStr = targetMonth ?? _selectedMonth;
    DateTime parsedMonth;
    try {
      parsedMonth = DateFormat('MMMM yyyy').parse(monthStr);
    } catch (_) {
      parsedMonth = FirestoreService.nowIst;
    }

    final now = FirestoreService.nowIst;
    final isCurrentMonth = parsedMonth.year == now.year && parsedMonth.month == now.month;

    // Determine starting Sunday for the 7-day display
    DateTime startSunday;
    if (isCurrentMonth) {
      final today = DateTime(now.year, now.month, now.day);
      startSunday = today.subtract(Duration(days: today.weekday % 7));
    } else {
      final firstDay = DateTime(parsedMonth.year, parsedMonth.month, 1);
      final firstSunday = firstDay.subtract(Duration(days: firstDay.weekday % 7));
      startSunday = firstDay.weekday == DateTime.sunday ? firstDay : firstSunday.add(const Duration(days: 7));
    }

    final List<Map<String, dynamic>> data = [];
    final records = monthRecords;
    final activeCount = _activeEmployees.where((e) => !e.isAdmin && e.isEmployee).length;

    for (int i = 0; i < 7; i++) {
      final dayDate = startSunday.add(Duration(days: i));
      final dayKey = FirestoreService.formatDateKey(dayDate);
      final dayName = DateFormat('E').format(dayDate);

      final matching = records.where((r) => r.dateKey == dayKey && !_isExcludedRecord(r)).toList();

      int presentCount = 0;
      int workingCount = 0;
      int leaveCount = 0;
      int absentCount = 0;

      for (final r in matching) {
        if (r.isOnLeave || r.status.toLowerCase().trim() == 'leave') {
          leaveCount++;
        } else if (r.isAbsent || r.status.toLowerCase().trim() == 'absent') {
          // Explicit absent record
        } else {
          presentCount++;
          if (r.isWorking || r.status.toLowerCase().trim() == 'working') {
            workingCount++;
          }
        }
      }

      for (final emp in _activeEmployees) {
        if (emp.isAdmin || !emp.isEmployee) continue;
        final alreadyLogged = matching.any((r) => r.employeeId == emp.id || (emp.uid.isNotEmpty && r.uid == emp.uid));
        if (!alreadyLogged) {
          final approvedLeave = _findApprovedLeaveForEmployee(emp, dayKey);
          if (approvedLeave != null) {
            leaveCount++;
          }
        }
      }

      final isSunday = dayDate.weekday == DateTime.sunday;
      final isFuture = dayDate.isAfter(DateTime(now.year, now.month, now.day));

      if (isSunday || isFuture) {
        absentCount = 0;
      } else {
        absentCount = activeCount > (presentCount + leaveCount) ? (activeCount - presentCount - leaveCount) : 0;
      }

      data.add({
        'day': dayName,
        'date': dayDate,
        'dateKey': dayKey,
        'present': presentCount,
        'working': workingCount,
        'leave': leaveCount,
        'absent': absentCount,
      });
    }

    return data;
  }

  List<Map<String, dynamic>> get chartData {
    final now = FirestoreService.nowIst;
    final List<Map<String, dynamic>> data = [];
    final records = monthRecords;

    for (int i = 6; i >= 0; i--) {
      final day = now.subtract(Duration(days: i));
      final dayKey = FirestoreService.formatDateKey(day);
      final dayName = DateFormat('E').format(day);

      final matching = records.where((r) => r.dateKey == dayKey).toList();
      final presentCount = matching
          .where((r) => r.isPresent || r.isWorking)
          .length;
      final halfCount = matching.where((r) => r.isHalfDay).length;

      data.add({'day': dayName, 'present': presentCount, 'halfDay': halfCount});
    }

    return data;
  }

  /// Updates Check-In and/or Check-Out times in Firebase Firestore and recalculates working duration.
  /// Preserves all other existing fields in the document.
  Future<AttendanceRecord> updateAttendanceTimes({
    required AttendanceRecord record,
    String? newCheckIn,
    String? newCheckOut,
  }) async {
    final checkIn = (newCheckIn ?? record.checkIn).trim();
    final checkOut = (newCheckOut ?? record.checkOut).trim();

    final checkInDt = FirestoreService.parseDateTime(checkIn) ??
        _parseTimeOnDate(record.date, checkIn);
    final checkOutDt = FirestoreService.parseDateTime(checkOut) ??
        _parseTimeOnDate(record.date, checkOut);

    // Recalculate working duration
    String workingHours = record.workTime;
    final totalBreakMins = record.totalBreakMinutes > 0 ? record.totalBreakMinutes : record.breakMinutes;

    if (checkInDt != null && checkOutDt != null) {
      final totalMins = checkOutDt.difference(checkInDt).inMinutes;
      final netMins = (totalMins - totalBreakMins).clamp(0, 1440);
      final h = (netMins ~/ 60).toString().padLeft(2, '0');
      final m = (netMins % 60).toString().padLeft(2, '0');
      workingHours = '${h}h ${m}m';
    } else if (checkInDt != null && (checkOut == '--' || checkOut.isEmpty || checkOut == '-- : --')) {
      workingHours = '00h 00m';
    }

    // Determine normalized status if appropriate
    String newStatus = record.status;
    if (!record.isOnLeave && !record.isWeekOff) {
      if (checkInDt != null && checkOutDt != null) {
        final netMins = checkOutDt.difference(checkInDt).inMinutes - totalBreakMins;
        if (netMins >= 300) { // >= 5 hours
          newStatus = 'FULL DAY';
        } else if (netMins >= 60) { // >= 1 hour
          newStatus = 'HALF DAY';
        } else {
          newStatus = 'FULL DAY';
        }
      } else if (checkInDt != null) {
        newStatus = 'Working';
      }
    }

    final updatedRecord = record.copyWith(
      checkIn: checkIn,
      checkOut: checkOut,
      checkInTime: checkInDt ?? record.checkInTime,
      checkOutTime: checkOutDt ?? record.checkOutTime,
      workTime: workingHours,
      status: newStatus,
      updatedAt: DateTime.now(),
    );

    final fs = _firestore;
    if (fs != null && Firebase.apps.isNotEmpty) {
      try {
        final docId = record.id.isNotEmpty
            ? record.id
            : FirestoreService.getAttendanceId(record.employeeId, record.dateKey);

        final updateData = <String, dynamic>{
          'checkIn': checkIn,
          'checkOut': checkOut,
          'workTime': workingHours,
          'workingHours': workingHours,
          'status': newStatus,
          'updatedAt': FieldValue.serverTimestamp(),
        };
        if (checkInDt != null) {
          updateData['checkInTime'] = Timestamp.fromDate(checkInDt);
        }
        if (checkOutDt != null) {
          updateData['checkOutTime'] = Timestamp.fromDate(checkOutDt);
        }

        // Base identifiers
        updateData['employeeId'] = record.employeeId;
        if (record.uid != null && record.uid!.isNotEmpty) {
          updateData['uid'] = record.uid;
        }
        updateData['date'] = record.dateKey;

        await fs
            .collection(AppConstants.colAttendance)
            .doc(docId)
            .set(updateData, SetOptions(merge: true));

        debugPrint('[AttendanceRepository] Updated check-in/out for: $docId');
      } catch (e) {
        debugPrint('[AttendanceRepository] Error updating check-in/out: $e');
        rethrow;
      }
    }

    _updateLocalRecord(updatedRecord);
    notifyListeners();
    return updatedRecord;
  }

  static DateTime? _parseTimeOnDate(DateTime baseDate, String timeStr) {
    if (timeStr.isEmpty || timeStr == '--' || timeStr == '-- : --') return null;
    try {
      final format12 = DateFormat('hh:mm a');
      final parsed = format12.parse(timeStr.trim().toUpperCase());
      return DateTime(
        baseDate.year,
        baseDate.month,
        baseDate.day,
        parsed.hour,
        parsed.minute,
      );
    } catch (_) {
      try {
        final format24 = DateFormat('HH:mm');
        final parsed = format24.parse(timeStr.trim());
        return DateTime(
          baseDate.year,
          baseDate.month,
          baseDate.day,
          parsed.hour,
          parsed.minute,
        );
      } catch (_) {
        return null;
      }
    }
  }

  void _updateLocalRecord(AttendanceRecord updated) {
    final idxToday = _todayRecords.indexWhere((r) =>
        (r.uid != null && r.uid == updated.uid) ||
        r.employeeId == updated.employeeId ||
        r.id == updated.id);
    if (idxToday >= 0) {
      _todayRecords[idxToday] = updated;
    } else {
      _todayRecords.add(updated);
    }

    final idxMonth = _monthRecords.indexWhere((r) =>
        r.dateKey == updated.dateKey &&
        ((r.uid != null && r.uid == updated.uid) ||
            r.employeeId == updated.employeeId ||
            r.id == updated.id));
    if (idxMonth >= 0) {
      _monthRecords[idxMonth] = updated;
    } else {
      _monthRecords.add(updated);
    }
  }

  /// Manual correction / override of attendance record
  Future<void> saveAttendanceCorrection(AttendanceRecord record) async {
    final fs = _firestore;
    if (fs == null || Firebase.apps.isEmpty) return;

    try {
      final docId = record.id.isNotEmpty
          ? record.id
          : FirestoreService.getAttendanceId(record.employeeId, record.dateKey);

      await fs
          .collection(AppConstants.colAttendance)
          .doc(docId)
          .set(record.toFirestore(), SetOptions(merge: true));

      _updateLocalRecord(record);
      notifyListeners();
      debugPrint('[AttendanceRepository] Saved attendance correction: $docId');
    } catch (e) {
      debugPrint('[AttendanceRepository] Error correcting attendance: $e');
      rethrow;
    }
  }

  /// Fetches and returns all attendance records for a specific month (e.g. "October 2026").
  Future<List<AttendanceRecord>> getRecordsForMonth(String monthYear) async {
    DateTime parsedMonth;
    try {
      parsedMonth = DateFormat('MMMM yyyy').parse(monthYear);
    } catch (_) {
      parsedMonth = _selectedDate;
    }

    final nowIst = FirestoreService.nowIst;
    final todayMidnight = DateTime(nowIst.year, nowIst.month, nowIst.day);

    final startKey =
        '${parsedMonth.year}-${parsedMonth.month.toString().padLeft(2, '0')}-01';
    final lastDay = DateTime(parsedMonth.year, parsedMonth.month + 1, 0).day;
    final endKey =
        '${parsedMonth.year}-${parsedMonth.month.toString().padLeft(2, '0')}-${lastDay.toString().padLeft(2, '0')}';

    bool isValidRecord(AttendanceRecord r) {
      if (_isExcludedRecord(r)) return false;
      if (r.date.weekday == DateTime.sunday) return false;
      final rMidnight = DateTime(r.date.year, r.date.month, r.date.day);
      if (rMidnight.isAfter(todayMidnight)) return false;
      return true;
    }

    // If requesting the currently loaded month, return cached _monthRecords
    if (monthYear == _selectedMonth && _monthRecords.isNotEmpty) {
      final list = _monthRecords.where(isValidRecord).toList();
      list.sort((a, b) {
        final dateComp = a.dateKey.compareTo(b.dateKey);
        if (dateComp != 0) return dateComp;
        return a.employeeName.toLowerCase().compareTo(b.employeeName.toLowerCase());
      });
      return list;
    }

    final fs = _firestore;
    if (fs == null || Firebase.apps.isEmpty) {
      final list = _monthRecords
          .where((r) =>
              r.dateKey.compareTo(startKey) >= 0 &&
              r.dateKey.compareTo(endKey) <= 0 &&
              isValidRecord(r))
          .toList();
      list.sort((a, b) {
        final dateComp = a.dateKey.compareTo(b.dateKey);
        if (dateComp != 0) return dateComp;
        return a.employeeName.toLowerCase().compareTo(b.employeeName.toLowerCase());
      });
      return list;
    }

    try {
      final snapshot = await fs
          .collection(AppConstants.colAttendance)
          .where('date', isGreaterThanOrEqualTo: startKey)
          .where('date', isLessThanOrEqualTo: endKey)
          .get();

      final list = <AttendanceRecord>[];
      for (final doc in snapshot.docs) {
        final data = doc.data();
        final role = (data['role'] ?? data['userRole'] ?? '').toString();
        final empId = (data['employeeId'] ?? data['empId'] ?? '').toString();
        final uid = data['uid']?.toString();
        final resolvedName =
            _employeeNameMap[empId] ?? (uid != null ? _employeeNameMap[uid] : null);

        if (_isExcludedRaw(empId: empId, uid: uid, name: resolvedName, role: role)) {
          continue;
        }

        final resolvedPhoto = data['photoUrl']?.toString() ??
            _employeePhotoMap[empId] ??
            (uid != null ? _employeePhotoMap[uid] : null) ??
            (resolvedName != null ? _employeePhotoMap[resolvedName] : null);

        final rec = AttendanceRecord.fromFirestore(doc, resolvedName, resolvedPhoto);
        if (isValidRecord(rec)) {
          list.add(rec);
        }
      }

      list.sort((a, b) {
        final dateComp = a.dateKey.compareTo(b.dateKey);
        if (dateComp != 0) return dateComp;
        return a.employeeName.toLowerCase().compareTo(b.employeeName.toLowerCase());
      });

      return list;
    } catch (e) {
      debugPrint('[AttendanceRepository] Error fetching records for $monthYear: $e');
      return [];
    }
  }

  @override
  void dispose() {
    _todaySubscription?.cancel();
    _monthSubscription?.cancel();
    _recentActivitySubscription?.cancel();
    _leaveSubscription?.cancel();
    _adminLeaveSubscription?.cancel();
    super.dispose();
  }
}
