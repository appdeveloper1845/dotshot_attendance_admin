import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/services/auth_service.dart';
import '../../../core/services/firestore_service.dart';
import '../../../core/services/logger_service.dart';
import '../../../core/utils/string_utils.dart';
import '../../../data/providers/shared_firestore_streams.dart';
import '../../../data/repositories/attendance_data_repository.dart';
import '../../../models/admin_leave.dart';
import '../../../models/attendance_record.dart';
import '../../../models/employee.dart';
import '../../../models/leave_request.dart';
import '../../../models/user_model.dart';

enum AttendanceDayStatus {
  present,
  halfDay,
  absent,
  forgotCheckout,
  weekOff,
  future,
  leave,
  pendingLeave,
  officeLeave,
  publicHoliday,
  emergencyLeave,
  customLeave,
}

/// Pure GetX controller for the Attendance module.
///
/// Consumes [SharedFirestoreStreams] (`users`, `leave_requests`, `admin_leaves`)
/// and a single bounded month-range stream from [AttendanceDataRepository].
/// Contains zero legacy ChangeNotifier dependencies.
class AttendanceController extends GetxController {
  final AttendanceDataRepository repository;
  final SharedFirestoreStreams? sharedStreams;
  final DateTime Function() _nowProvider;
  final String Function()? currentUserUidProvider;
  final String Function()? currentUserRoleProvider;
  final bool autoStartStreams;

  AttendanceController({
    required this.repository,
    this.sharedStreams,
    DateTime Function()? nowProvider,
    this.currentUserUidProvider,
    this.currentUserRoleProvider,
    this.autoStartStreams = true,
  }) : _nowProvider = nowProvider ?? (() => FirestoreService.nowIst);

  static AttendanceController get to => Get.find<AttendanceController>();

  // Reactive UI state
  final RxBool isLoading = true.obs;
  final RxnString errorMessage = RxnString();
  final Rx<DateTime> selectedDateRx = DateTime.now().obs;
  final RxString selectedMonthRx = ''.obs;
  final RxString searchQueryRx = ''.obs;
  final RxString selectedStatusFilterRx = 'All'.obs;
  final RxnString selectedEmployeeIdRx = RxnString('all');

  // Datasets
  final RxList<Employee> employees = <Employee>[].obs;
  final RxList<AttendanceRecord> monthRecords = <AttendanceRecord>[].obs;
  final RxList<LeaveRequest> leaveRequests = <LeaveRequest>[].obs;
  final RxList<AdminLeave> adminLeaves = <AdminLeave>[].obs;

  final Set<String> _excludedAdminIds = <String>{};
  final Set<String> _companyCalendarDocIds = <String>{};

  final List<Worker> _workers = <Worker>[];
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _monthSub;

  // Convenient getters matching AttendanceScreen API cleanly
  DateTime get selectedDate => selectedDateRx.value;
  String get selectedMonth => selectedMonthRx.value;
  String get searchQuery => searchQueryRx.value;
  String get selectedStatusFilter => selectedStatusFilterRx.value;
  String? get selectedEmployeeId => selectedEmployeeIdRx.value;
  List<AttendanceRecord> get allRecords => monthRecords;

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

  String get selectedDateKey => FirestoreService.formatDateKey(selectedDateRx.value);

  String get selectedEmployee {
    final id = selectedEmployeeIdRx.value;
    if (id == null || id == 'all') return 'All Employees';
    final match = employees.firstWhereOrNull((e) => e.uid == id || e.id == id);
    return match?.cleanName ?? id;
  }

  @override
  void onInit() {
    super.onInit();
    final now = _nowProvider();
    selectedDateRx.value = DateTime(now.year, now.month, now.day);
    selectedMonthRx.value = DateFormat('MMMM yyyy').format(now);

    if (autoStartStreams) {
      _attachSharedWorkers();
      _subscribeMonth(selectedMonthRx.value);
    }
  }

  void _attachSharedWorkers() {
    final shared = sharedStreams;
    if (shared == null) return;

    shared.start();
    if (shared.usersSnapshot.value != null) {
      _processUsersSnapshot(shared.usersSnapshot.value!);
    }
    if (shared.leaveRequestsSnapshot.value != null) {
      _processLeavesSnapshot(shared.leaveRequestsSnapshot.value!);
    }
    if (shared.adminLeavesSnapshot.value != null) {
      _processAdminLeavesSnapshot(shared.adminLeavesSnapshot.value!);
    }

    _workers.add(
      ever<QuerySnapshot<Map<String, dynamic>>?>(shared.usersSnapshot, (snap) {
        if (snap != null) _processUsersSnapshot(snap);
      }),
    );
    _workers.add(
      ever<QuerySnapshot<Map<String, dynamic>>?>(
        shared.leaveRequestsSnapshot,
        (snap) {
          if (snap != null) _processLeavesSnapshot(snap);
        },
      ),
    );
    _workers.add(
      ever<QuerySnapshot<Map<String, dynamic>>?>(
        shared.adminLeavesSnapshot,
        (snap) {
          if (snap != null) _processAdminLeavesSnapshot(snap);
        },
      ),
    );
  }

  void _processUsersSnapshot(QuerySnapshot<Map<String, dynamic>> snap) {
    _excludedAdminIds.clear();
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
        _excludedAdminIds.add(doc.id);
        final empId = (data['empId'] ?? data['employeeId'] ?? '').toString().trim();
        if (empId.isNotEmpty) _excludedAdminIds.add(empId);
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

      list.add(emp.uid.isNotEmpty ? emp : emp.copyWith(uid: doc.id));
    }

    employees.assignAll(list);
  }

  void _processLeavesSnapshot(QuerySnapshot<Map<String, dynamic>> snap) {
    leaveRequests.assignAll(
      snap.docs
          .map((d) => LeaveRequest.fromFirestore(d))
          .where(
            (l) => !StringUtils.isExcludedEmployee(
              uid: l.userId,
              employeeId: l.employeeId,
              name: l.employeeName,
            ),
          )
          .toList(),
    );
  }

  void _processAdminLeavesSnapshot(QuerySnapshot<Map<String, dynamic>> snap) {
    adminLeaves.assignAll(
      snap.docs.map((d) => AdminLeave.fromFirestore(d)).toList(),
    );
  }

  void _subscribeMonth(String monthLabel) {
    _monthSub?.cancel();
    if (!repository.hasFirestore) {
      isLoading.value = false;
      return;
    }

    isLoading.value = monthRecords.isEmpty;
    DateTime start;
    try {
      start = DateFormat('MMMM yyyy').parse(monthLabel.trim());
    } catch (_) {
      final now = _nowProvider();
      start = DateTime(now.year, now.month, 1);
    }
    final monthKey =
        '${start.year.toString().padLeft(4, '0')}-${start.month.toString().padLeft(2, '0')}';

    _monthSub = repository
        .streamAttendanceRange(
          startDateKey: '$monthKey-01',
          endDateKey: '$monthKey-31',
        )
        ?.listen(
          (snap) {
            final list = <AttendanceRecord>[];
            final calIds = <String>{};
            for (final doc in snap.docs) {
              final raw = doc.data();
              if (raw['isWeekOff'] == true || raw['isCompanyLeave'] == true) {
                calIds.add(doc.id);
                continue;
              }
              final rec = AttendanceRecord.fromFirestore(doc);
              if (StringUtils.isExcludedEmployee(
                uid: rec.uid,
                employeeId: rec.employeeId,
                docId: rec.id,
                name: rec.employeeName,
              )) {
                continue;
              }
              if ((rec.uid != null && _excludedAdminIds.contains(rec.uid)) ||
                  _excludedAdminIds.contains(rec.employeeId)) {
                continue;
              }
              list.add(rec);
            }
            _companyCalendarDocIds
              ..clear()
              ..addAll(calIds);
            monthRecords.assignAll(list);
            errorMessage.value = null;
            isLoading.value = false;
          },
          onError: (err) {
            LoggerService.error('AttendanceCtrl', 'month stream error', err);
            errorMessage.value = 'Failed to load attendance records: $err';
            isLoading.value = false;
          },
        );
  }

  /// Resolves today's/selected date's attendance rows merged with active employees
  /// and approved leaves (case-insensitive status check).
  List<AttendanceRecord> get todayRecords {
    final dateKey = selectedDateKey;
    final dayDocs = monthRecords
        .where((r) => r.dateKey == dateKey && !_companyCalendarDocIds.contains(r.id))
        .toList();

    final seenKeys = <String>{};
    final result = <AttendanceRecord>[];

    for (final rec in dayDocs) {
      final k = rec.uid?.isNotEmpty == true ? rec.uid! : rec.employeeId;
      if (k.isNotEmpty && !seenKeys.add(k)) continue;
      result.add(rec);
    }

    final companyLeave = findAdminLeaveForDate(dateKey);

    for (final emp in employees) {
      if (!emp.isActive) continue;
      final alreadyIncluded = result.any(
        (r) =>
            (emp.uid.isNotEmpty && r.uid == emp.uid) ||
            (emp.id.isNotEmpty && r.employeeId == emp.id),
      );
      if (alreadyIncluded) continue;

      if (companyLeave != null) {
        result.add(
          AttendanceRecord(
            id: '${emp.id}_$dateKey',
            uid: emp.uid,
            employeeId: emp.id,
            employeeName: emp.cleanName,
            initials: emp.initials,
            dateKey: dateKey,
            date: selectedDate,
            checkIn: '-- : --',
            checkOut: '-- : --',
            workTime: '00h 00m',
            status: companyLeave.leaveType,
            leaveType: companyLeave.leaveType,
            leaveReason: companyLeave.title,
            photoUrl: emp.photoUrl,
            faceVerified: false,
          ),
        );
        continue;
      }

      final approvedLeave = _findApprovedLeaveForEmployee(emp, dateKey);
      if (approvedLeave != null) {
        result.add(
          AttendanceRecord(
            id: '${emp.id}_$dateKey',
            uid: emp.uid,
            employeeId: emp.id,
            employeeName: emp.cleanName,
            initials: emp.initials,
            dateKey: dateKey,
            date: selectedDate,
            checkIn: '-- : --',
            checkOut: '-- : --',
            workTime: '00h 00m',
            status: 'Leave',
            leaveType: approvedLeave.leaveType,
            leaveReason: approvedLeave.reason,
            leaveStatus: 'Approved',
            photoUrl: emp.photoUrl,
            faceVerified: false,
          ),
        );
        continue;
      }

      final isSunday = selectedDate.weekday == DateTime.sunday;
      final isFuture = dateKey.compareTo(_todayIstKey) > 0;
      result.add(
        AttendanceRecord(
          id: '${emp.id}_$dateKey',
          uid: emp.uid,
          employeeId: emp.id,
          employeeName: emp.cleanName,
          initials: emp.initials,
          dateKey: dateKey,
          date: selectedDate,
          checkIn: '-- : --',
          checkOut: '-- : --',
          workTime: '00h 00m',
          status: isSunday ? 'Week Off' : (isFuture ? 'Upcoming' : 'Absent'),
          photoUrl: emp.photoUrl,
          faceVerified: false,
        ),
      );
    }

    return result;
  }

  String get _todayIstKey => FirestoreService.formatDateKey(_nowProvider());

  bool _recordMatchesEmployeeId(AttendanceRecord r, String? empFilter) {
    if (empFilter == null || empFilter == 'all') return true;
    final selectedEmp = employees.firstWhereOrNull(
      (e) => e.uid == empFilter || e.id == empFilter,
    );
    if (selectedEmp != null) {
      final matchesUid =
          selectedEmp.uid.isNotEmpty && r.uid == selectedEmp.uid;
      final matchesEmpId =
          selectedEmp.id.isNotEmpty && r.employeeId == selectedEmp.id;
      if (matchesUid || matchesEmpId) return true;
    }
    return r.uid == empFilter ||
        r.employeeId == empFilter ||
        r.id == empFilter;
  }

  List<AttendanceRecord> get filteredTodayRecords {
    final q = searchQueryRx.value.trim().toLowerCase();
    final filter = selectedStatusFilterRx.value.toLowerCase().trim();
    final empFilter = selectedEmployeeIdRx.value;
    final todayKey = _todayIstKey;

    return todayRecords.where((r) {
      if (!_recordMatchesEmployeeId(r, empFilter)) return false;
      if (q.isNotEmpty) {
        final matchQ = r.employeeName.toLowerCase().contains(q) ||
            r.employeeId.toLowerCase().contains(q) ||
            r.status.toLowerCase().contains(q);
        if (!matchQ) return false;
      }
      if (filter != 'all' && filter.isNotEmpty) {
        final isForgot = r.isMissedCheckoutBefore(todayKey);
        if (filter == 'present' && !r.isPresent && !r.isWorking) return false;
        if (filter == 'half day' && !r.isHalfDay) return false;
        if (filter == 'leave' && !r.isOnLeave) return false;
        if (filter == 'absent' && !r.isAbsent) return false;
        if ((filter == 'forgot checkout' || filter == 'forgot') && !isForgot) {
          return false;
        }
      }
      return true;
    }).toList();
  }

  AttendanceRecord? get selectedEmployeeRecord {
    final id = selectedEmployeeIdRx.value;
    if (id == null || id == 'all') return null;
    return todayRecords.firstWhereOrNull(
      (r) => _recordMatchesEmployeeId(r, id),
    );
  }

  Map<String, dynamic> get selectedDayStats {
    final recs = todayRecords;
    final todayKey = _todayIstKey;
    final total = recs.length;
    final present = recs.where((r) => r.isPresent || r.isWorking).length;
    final halfDay = recs.where((r) => r.isHalfDay).length;
    final leave = recs.where((r) => r.isOnLeave).length;
    final absent = recs.where((r) => r.isAbsent).length;
    final forgotCheckout =
        recs.where((r) => r.isMissedCheckoutBefore(todayKey)).length;

    String pct(int count) =>
        total > 0 ? '${((count / total) * 100).toStringAsFixed(0)}%' : '0%';

    return {
      // Title-case keys
      'Present': present,
      'Half Day': halfDay,
      'Leave': leave,
      'Absent': absent,
      'Forgot Checkout': forgotCheckout,
      // UI StatCard keys matching AttendanceScreen
      'present': present,
      'halfDay': halfDay,
      'leave': leave,
      'absent': absent,
      'forgotCheckout': forgotCheckout,
      'presentRate': pct(present),
      'halfDayRate': pct(halfDay),
      'leaveRate': '$leave approved',
      'absentRate': '$absent logged',
    };
  }

  Map<String, int> get daySummary {
    final recs = todayRecords;
    final todayKey = _todayIstKey;
    return {
      'Present': recs.where((r) => r.isPresent || r.isWorking).length,
      'Working': recs.where((r) => r.isWorking).length,
      'On Break': recs.where((r) => r.isOnBreak).length,
      'Half Day': recs.where((r) => r.isHalfDay).length,
      'Leave': recs.where((r) => r.isOnLeave).length,
      'Forgot Checkout':
          recs.where((r) => r.isMissedCheckoutBefore(todayKey)).length,
      'Absent': recs.where((r) => r.isAbsent).length,
    };
  }

  AdminLeave? findAdminLeaveForDate(String dateKey) {
    return adminLeaves.firstWhereOrNull((l) => l.dates.contains(dateKey));
  }

  AdminLeave? getLeaveForDate(String dateKey) => findAdminLeaveForDate(dateKey);

  List<AttendanceRecord> getRecordsForMonth(String monthLabel) {
    DateTime target;
    try {
      target = DateFormat('MMMM yyyy').parse(monthLabel.trim());
    } catch (_) {
      target = selectedDateRx.value;
    }
    final prefix =
        '${target.year.toString().padLeft(4, '0')}-${target.month.toString().padLeft(2, '0')}';
    return monthRecords.where((r) => r.dateKey.startsWith(prefix)).toList();
  }

  Map<String, int> get monthStats {
    final recs = getRecordsForMonth(selectedMonthRx.value);
    return {
      'Present': recs.where((r) => r.isPresent || r.isWorking).length,
      'Half Day': recs.where((r) => r.isHalfDay).length,
      'Leave': recs.where((r) => r.isOnLeave).length,
      'Absent': recs.where((r) => r.isAbsent).length,
    };
  }

  AttendanceDayStatus getStatusForDay(int dayOfMonth) {
    DateTime monthDate;
    try {
      monthDate = DateFormat('MMMM yyyy').parse(selectedMonthRx.value);
    } catch (_) {
      monthDate = selectedDateRx.value;
    }
    final d = DateTime(monthDate.year, monthDate.month, dayOfMonth);
    final dateKey = FirestoreService.formatDateKey(d);
    final adminLeave = findAdminLeaveForDate(dateKey);
    if (adminLeave != null) {
      if (adminLeave.isOfficeLeave) return AttendanceDayStatus.officeLeave;
      if (adminLeave.isPublicHoliday) return AttendanceDayStatus.publicHoliday;
      if (adminLeave.isWeekOff) return AttendanceDayStatus.weekOff;
      if (adminLeave.isEmergencyLeave) return AttendanceDayStatus.emergencyLeave;
      return AttendanceDayStatus.customLeave;
    }
    if (d.weekday == DateTime.sunday) return AttendanceDayStatus.weekOff;

    final empId = selectedEmployeeIdRx.value;
    final todayKey = _todayIstKey;
    final matches = monthRecords.where((r) {
      if (r.dateKey != dateKey) return false;
      return _recordMatchesEmployeeId(r, empId);
    }).toList();

    if (matches.isEmpty) {
      return dateKey.compareTo(todayKey) > 0
          ? AttendanceDayStatus.future
          : AttendanceDayStatus.absent;
    }
    if (matches.any((r) => r.isMissedCheckoutBefore(todayKey))) {
      return AttendanceDayStatus.forgotCheckout;
    }
    if (matches.any((r) => r.isWorking || r.isPresent)) {
      return AttendanceDayStatus.present;
    }
    if (matches.any((r) => r.isHalfDay)) return AttendanceDayStatus.halfDay;
    if (matches.any((r) => r.isOnLeave)) return AttendanceDayStatus.leave;
    return AttendanceDayStatus.absent;
  }

  LeaveRequest? _findApprovedLeaveForEmployee(Employee emp, String dateKey) {
    return leaveRequests.firstWhereOrNull((lr) {
      if (lr.status.toLowerCase().trim() != 'approved') return false;
      if (!lr.dates.contains(dateKey)) return false;
      final matchUid = emp.uid.isNotEmpty && lr.userId == emp.uid;
      final matchId = emp.id.isNotEmpty && lr.employeeId == emp.id;
      return matchUid || matchId;
    });
  }

  // Navigation & filter actions
  void selectDate(DateTime date) {
    final normalized = DateTime(date.year, date.month, date.day);
    selectedDateRx.value = normalized;
    final newMonth = DateFormat('MMMM yyyy').format(normalized);
    if (newMonth != selectedMonthRx.value) {
      selectedMonthRx.value = newMonth;
      _subscribeMonth(newMonth);
    }
  }

  void selectMonth(String monthLabel) {
    final cleaned = monthLabel.trim();
    if (cleaned.isEmpty || cleaned == selectedMonthRx.value) return;
    selectedMonthRx.value = cleaned;
    _subscribeMonth(cleaned);
  }

  void previousMonth() {
    final current = DateFormat('MMMM yyyy').parse(selectedMonthRx.value);
    selectMonth(DateFormat('MMMM yyyy').format(DateTime(current.year, current.month - 1, 1)));
  }

  void nextMonth() {
    final current = DateFormat('MMMM yyyy').parse(selectedMonthRx.value);
    selectMonth(DateFormat('MMMM yyyy').format(DateTime(current.year, current.month + 1, 1)));
  }

  void setSearchQuery(String query) => searchQueryRx.value = query;
  void setStatusFilter(String status) => selectedStatusFilterRx.value = status;

  /// Selects an employee filter strictly — NO silent fallback to `.first`.
  void selectEmployeeId(String? id) {
    if (id == null || id.trim().isEmpty || id == 'all') {
      selectedEmployeeIdRx.value = 'all';
      return;
    }
    selectedEmployeeIdRx.value = id.trim();
  }

  Future<void> saveAttendanceCorrection(AttendanceRecord corrected) async {
    await repository.saveAttendanceCorrection(
      corrected,
      actorUid: _actorUid,
      actorRole: _actorRole,
    );
    _upsertLocalRecord(corrected);
  }

  Future<AttendanceRecord> updateAttendanceTimes({
    required AttendanceRecord record,
    String? newCheckIn,
    String? newCheckOut,
  }) async {
    final updated = await repository.updateAttendanceTimes(
      record: record,
      newCheckIn: newCheckIn,
      newCheckOut: newCheckOut,
    );
    _upsertLocalRecord(updated);
    return updated;
  }

  /// Updates local list matching BOTH employee AND exact `dateKey`.
  void _upsertLocalRecord(AttendanceRecord updated) {
    final idx = monthRecords.indexWhere(
      (r) =>
          r.dateKey == updated.dateKey &&
          ((updated.uid != null &&
                  updated.uid!.isNotEmpty &&
                  r.uid == updated.uid) ||
              r.employeeId == updated.employeeId ||
              r.id == updated.id),
    );
    if (idx >= 0) {
      monthRecords[idx] = updated;
    } else {
      monthRecords.add(updated);
    }
  }

  Future<void> createAdminLeave({
    required List<String> dates,
    required String leaveType,
    required String message,
    required String title,
    String? customLeaveName,
    UserModel? adminUser,
  }) =>
      repository.createAdminLeave(
        title: title,
        leaveType: leaveType,
        message: message,
        dates: dates,
        customLeaveName: customLeaveName,
        createdByUid: adminUser?.id ?? _actorUid,
        createdByName: adminUser?.name ?? 'Admin',
        createdByEmail: adminUser?.email,
      );

  Future<void> updateAdminLeave({
    required AdminLeave existingLeave,
    required List<String> updatedDates,
    required String updatedLeaveType,
    required String updatedMessage,
    required String updatedTitle,
    String? updatedCustomLeaveName,
    UserModel? adminUser,
  }) =>
      repository.updateAdminLeave(
        existing: existingLeave,
        title: updatedTitle,
        leaveType: updatedLeaveType,
        message: updatedMessage,
        dates: updatedDates,
        customLeaveName: updatedCustomLeaveName,
      );

  Future<void> deleteAdminLeave(AdminLeave leave) =>
      repository.deleteAdminLeave(leave);

  void seedForTesting({
    List<Employee>? employees,
    List<AttendanceRecord>? records,
    List<LeaveRequest>? leaves,
    List<AdminLeave>? adminLeaves,
    DateTime? selectedDate,
    bool loading = false,
    String? error,
  }) {
    if (selectedDate != null) {
      selectedDateRx.value =
          DateTime(selectedDate.year, selectedDate.month, selectedDate.day);
      selectedMonthRx.value = DateFormat('MMMM yyyy').format(selectedDate);
    }
    if (employees != null) this.employees.assignAll(employees);
    if (records != null) monthRecords.assignAll(records);
    if (leaves != null) leaveRequests.assignAll(leaves);
    if (adminLeaves != null) this.adminLeaves.assignAll(adminLeaves);
    isLoading.value = loading;
    errorMessage.value = error;
  }

  @override
  void onClose() {
    for (final w in _workers) {
      w.dispose();
    }
    _workers.clear();
    _monthSub?.cancel();
    _monthSub = null;
    super.onClose();
  }
}
