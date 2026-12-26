import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/services/firestore_service.dart';
import '../../../core/services/logger_service.dart';
import '../../../core/utils/string_utils.dart';
import '../../../data/providers/shared_firestore_streams.dart';
import '../../../data/repositories/dashboard_repository.dart';
import '../../../models/admin_leave.dart';
import '../../../models/app_notification.dart';
import '../../../models/attendance_record.dart';
import '../../../models/employee.dart';
import '../../../models/eod_report.dart';
import '../../../models/leave_request.dart';
import '../../../models/task_item.dart';

/// Dedicated GetX controller for the Dashboard module.
///
/// Consumes shared Firestore streams for `users`, `leave_requests`, and
/// `admin_leaves` and owns only Dashboard-specific bounded streams via
/// [DashboardRepository]. Contains zero ChangeNotifier dependencies.
class DashboardController extends GetxController {
  final DashboardRepository repository;
  final SharedFirestoreStreams? sharedStreams;
  final DateTime Function() _nowProvider;
  final bool autoStartStreams;

  DashboardController({
    required this.repository,
    this.sharedStreams,
    DateTime Function()? nowProvider,
    this.autoStartStreams = true,
  }) : _nowProvider = nowProvider ?? (() => FirestoreService.nowIst);

  static DashboardController get to => Get.find<DashboardController>();

  // Reactive UI state
  final RxBool isLoading = true.obs;
  final RxBool isRefreshing = false.obs;
  final RxBool isChartLoading = false.obs;
  final RxnString errorMessage = RxnString();
  final RxString selectedMonth = ''.obs;

  // Raw reactive datasets
  final RxList<Employee> employees = <Employee>[].obs;
  final RxList<AttendanceRecord> todayRecords = <AttendanceRecord>[].obs;
  final RxList<AttendanceRecord> chartRecords = <AttendanceRecord>[].obs;
  final RxList<LeaveRequest> leaveRequests = <LeaveRequest>[].obs;
  final RxList<AdminLeave> adminLeaves = <AdminLeave>[].obs;
  final RxList<TaskItem> tasks = <TaskItem>[].obs;
  final RxList<EodReport> eodReports = <EodReport>[].obs;
  final RxList<AppNotification> notifications = <AppNotification>[].obs;

  // Derived lookup maps & KPIs
  final RxMap<String, String> employeeNameMap = <String, String>{}.obs;
  final RxMap<String, String> employeePhotoMap = <String, String>{}.obs;
  final RxMap<String, int> daySummary = <String, int>{}.obs;
  final RxList<Map<String, dynamic>> weekOverviewData =
      <Map<String, dynamic>>[].obs;

  final RxInt totalEmployeesCount = 0.obs;
  final RxInt activeEmployeesCount = 0.obs;
  final RxInt pendingLeavesCount = 0.obs;
  final RxInt pendingTasksCount = 0.obs;
  final RxInt dueTodayTasksCount = 0.obs;
  final RxInt eodSubmittedTodayCount = 0.obs;
  final RxInt unreadNotificationsCount = 0.obs;

  final Set<String> _excludedAdminIds = <String>{};
  final Set<String> _excludedAdminNames = <String>{};
  final Set<String> _companyCalendarDocIds = <String>{};

  // Managed resources (always cancelled in onClose)
  final List<Worker> _workers = <Worker>[];
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _todayAttSub;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _monthAttSub;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _tasksSub;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _eodSub;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _notifsSub;

  bool get hasAnyData =>
      employees.isNotEmpty ||
      todayRecords.isNotEmpty ||
      tasks.isNotEmpty ||
      notifications.isNotEmpty;

  List<AppNotification> get validNotifications =>
      notifications.where((n) => !n.isExcluded).toList();

  @override
  void onInit() {
    super.onInit();
    selectedMonth.value = DashboardRepository.formatMonthLabel(_nowProvider());

    if (autoStartStreams) {
      _attachSharedWorkers();
      _startDashboardStreams();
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
      ever<QuerySnapshot<Map<String, dynamic>>?>(
        shared.usersSnapshot,
        (snap) {
          if (snap != null) _processUsersSnapshot(snap);
        },
      ),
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
    _workers.add(
      ever<String?>(shared.usersError, (err) {
        if (err != null) errorMessage.value = 'Unable to sync employees: $err';
      }),
    );
  }

  void _startDashboardStreams() {
    if (!repository.hasFirestore) {
      isLoading.value = false;
      recomputeMetrics();
      return;
    }

    final now = _nowProvider();
    final todayKey = FirestoreService.formatDateKey(now);
    final monthKey =
        '${now.year.toString().padLeft(4, '0')}-${now.month.toString().padLeft(2, '0')}';

    _todayAttSub?.cancel();
    _todayAttSub = repository.streamAttendanceForDate(todayKey)?.listen(
      (snap) {
        final parsed = <AttendanceRecord>[];
        for (final doc in snap.docs) {
          final raw = doc.data();
          if (raw['isWeekOff'] == true || raw['isCompanyLeave'] == true) {
            _companyCalendarDocIds.add(doc.id);
          }
          final rec = AttendanceRecord.fromFirestore(doc);
          if (!_isExcludedAttendance(rec)) {
            parsed.add(rec);
          }
        }
        todayRecords.assignAll(parsed);
        isLoading.value = false;
        recomputeMetrics();
      },
      onError: (err) {
        LoggerService.error('DashboardCtrl', 'today attendance error', err);
        errorMessage.value = 'Unable to load today attendance.';
        isLoading.value = false;
      },
    );

    _subscribeChartMonth(selectedMonth.value);

    _tasksSub?.cancel();
    _tasksSub = repository.streamTasks()?.listen(
      (snap) {
        final parsed = snap.docs
            .map((d) => TaskItem.fromFirestore(d))
            .where(
              (t) => !StringUtils.isExcludedEmployee(
                employeeId: t.assignedEmployeeId,
                name: t.assignedEmployeeName,
              ),
            )
            .toList();
        tasks.assignAll(parsed);
        recomputeMetrics();
      },
      onError: (err) {
        LoggerService.error('DashboardCtrl', 'tasks stream error', err);
      },
    );

    _eodSub?.cancel();
    _eodSub = repository.streamEodReportsForMonth(monthKey)?.listen(
      (snap) {
        final parsed = snap.docs
            .map((d) => EodReport.fromFirestore(d))
            .where(
              (r) => !StringUtils.isExcludedEmployee(
                uid: r.userId,
                employeeId: r.employeeId,
                name: r.employeeName,
              ),
            )
            .toList();
        eodReports.assignAll(parsed);
        recomputeMetrics();
      },
      onError: (err) {
        LoggerService.error('DashboardCtrl', 'eod stream error', err);
      },
    );

    _notifsSub?.cancel();
    _notifsSub = repository.streamRecentNotifications()?.listen(
      (snap) {
        final parsed =
            snap.docs.map((d) => AppNotification.fromFirestore(d)).toList();
        notifications.assignAll(parsed);
        unreadNotificationsCount.value =
            parsed.where((n) => !n.isExcluded && !n.isRead).length;
      },
      onError: (err) {
        LoggerService.error('DashboardCtrl', 'notifications stream error', err);
      },
    );
  }

  void _subscribeChartMonth(String monthLabel) {
    _monthAttSub?.cancel();
    if (!repository.hasFirestore) {
      isChartLoading.value = false;
      recomputeMetrics();
      return;
    }

    isChartLoading.value = true;
    final range = DashboardRepository.chartDateRangeForMonth(monthLabel);
    _monthAttSub = repository
        .streamAttendanceRange(
          startDateKey: range.start,
          endDateKey: range.end,
        )
        ?.listen(
          (snap) {
            final parsed = <AttendanceRecord>[];
            for (final doc in snap.docs) {
              final raw = doc.data();
              if (raw['isWeekOff'] == true || raw['isCompanyLeave'] == true) {
                _companyCalendarDocIds.add(doc.id);
              }
              final rec = AttendanceRecord.fromFirestore(doc);
              if (!_isExcludedAttendance(rec)) {
                parsed.add(rec);
              }
            }
            chartRecords.assignAll(parsed);
            isChartLoading.value = false;
            recomputeMetrics();
          },
          onError: (err) {
            LoggerService.error('DashboardCtrl', 'chart attendance error', err);
            isChartLoading.value = false;
          },
        );
  }

  void _processUsersSnapshot(QuerySnapshot<Map<String, dynamic>> snap) {
    _excludedAdminIds.clear();
    _excludedAdminNames.clear();
    final nameMap = <String, String>{};
    final photoMap = <String, String>{};
    final activeList = <Employee>[];

    for (final doc in snap.docs) {
      final data = doc.data();
      final emp = Employee.fromFirestore(doc);
      final role = (data['role'] ?? AppConstants.roleEmployee)
          .toString()
          .toLowerCase()
          .trim();

      if (role == AppConstants.roleAdmin ||
          role == AppConstants.roleManager ||
          role == 'super_admin') {
        _excludedAdminIds.add(doc.id);
        if (emp.id.isNotEmpty) _excludedAdminIds.add(emp.id);
        if (emp.name.isNotEmpty) {
          _excludedAdminNames.add(emp.name.toLowerCase());
        }
        continue;
      }

      if (StringUtils.isExcludedEmployee(
        uid: doc.id,
        employeeId: emp.id,
        name: emp.name,
      )) {
        continue;
      }

      if (emp.name.isNotEmpty) {
        nameMap[doc.id] = emp.name;
        if (emp.id.isNotEmpty) nameMap[emp.id] = emp.name;
      }
      final photo = emp.photoUrl;
      if (photo != null && photo.isNotEmpty) {
        photoMap[doc.id] = photo;
        if (emp.id.isNotEmpty) photoMap[emp.id] = photo;
      }

      activeList.add(emp);
    }

    employeeNameMap.assignAll(nameMap);
    employeePhotoMap.assignAll(photoMap);
    employees.assignAll(activeList);
    isLoading.value = false;
    recomputeMetrics();
  }

  void _processLeavesSnapshot(QuerySnapshot<Map<String, dynamic>> snap) {
    final parsed = snap.docs
        .map((d) => LeaveRequest.fromFirestore(d))
        .where(
          (l) => !StringUtils.isExcludedEmployee(
            uid: l.userId,
            employeeId: l.employeeId,
            name: l.employeeName,
          ),
        )
        .toList();
    leaveRequests.assignAll(parsed);
    recomputeMetrics();
  }

  void _processAdminLeavesSnapshot(QuerySnapshot<Map<String, dynamic>> snap) {
    final parsed = snap.docs.map((d) => AdminLeave.fromFirestore(d)).toList();
    adminLeaves.assignAll(parsed);
    recomputeMetrics();
  }

  bool _isExcludedAttendance(AttendanceRecord r) {
    if (StringUtils.isExcludedEmployee(
      uid: r.uid,
      employeeId: r.employeeId,
      docId: r.id,
      name: r.employeeName,
    )) {
      return true;
    }
    if ((r.uid != null && _excludedAdminIds.contains(r.uid)) ||
        _excludedAdminIds.contains(r.employeeId)) {
      return true;
    }
    if (_excludedAdminNames.contains(r.employeeName.toLowerCase())) {
      return true;
    }
    return false;
  }

  /// Changes the chart month and re-subscribes ONLY the attendance range stream.
  void selectMonth(String monthLabel) {
    final cleaned = monthLabel.trim();
    if (cleaned.isEmpty || cleaned == selectedMonth.value) return;
    selectedMonth.value = cleaned;
    _subscribeChartMonth(cleaned);
    recomputeMetrics();
  }

  void previousMonth() {
    final current = DashboardRepository.parseMonthLabel(selectedMonth.value);
    final prev = DateTime(current.year, current.month - 1, 1);
    selectMonth(DashboardRepository.formatMonthLabel(prev));
  }

  void nextMonth() {
    final current = DashboardRepository.parseMonthLabel(selectedMonth.value);
    final next = DateTime(current.year, current.month + 1, 1);
    selectMonth(DashboardRepository.formatMonthLabel(next));
  }

  /// Refreshes dashboard streams cleanly without tearing down shared listeners.
  Future<void> refreshDashboard() async {
    if (isRefreshing.value) return;
    isRefreshing.value = true;
    errorMessage.value = null;
    try {
      _startDashboardStreams();
      await Future<void>.delayed(const Duration(milliseconds: 250));
    } finally {
      isRefreshing.value = false;
    }
  }

  Future<void> markNotificationRead(String notificationId) =>
      repository.markNotificationRead(notificationId);

  /// Allows unit/widget tests to seed deterministic Dashboard state directly.
  void seedForTesting({
    List<Employee>? employees,
    List<AttendanceRecord>? todayRecords,
    List<AttendanceRecord>? chartRecords,
    List<LeaveRequest>? leaveRequests,
    List<AdminLeave>? adminLeaves,
    List<TaskItem>? tasks,
    List<EodReport>? eodReports,
    List<AppNotification>? notifications,
    String? month,
    bool loading = false,
    String? error,
  }) {
    if (month != null) selectedMonth.value = month;
    if (employees != null) {
      this.employees.assignAll(employees);
      employeeNameMap.assignAll({
        for (final e in employees) ...{
          if (e.uid.isNotEmpty) e.uid: e.name,
          if (e.id.isNotEmpty) e.id: e.name,
        },
      });
      employeePhotoMap.assignAll({
        for (final e in employees)
          if (e.photoUrl != null && e.photoUrl!.isNotEmpty) ...{
            if (e.uid.isNotEmpty) e.uid: e.photoUrl!,
            if (e.id.isNotEmpty) e.id: e.photoUrl!,
          },
      });
    }
    if (todayRecords != null) this.todayRecords.assignAll(todayRecords);
    if (chartRecords != null) this.chartRecords.assignAll(chartRecords);
    if (leaveRequests != null) this.leaveRequests.assignAll(leaveRequests);
    if (adminLeaves != null) this.adminLeaves.assignAll(adminLeaves);
    if (tasks != null) this.tasks.assignAll(tasks);
    if (eodReports != null) this.eodReports.assignAll(eodReports);
    if (notifications != null) {
      this.notifications.assignAll(notifications);
      unreadNotificationsCount.value =
          notifications.where((n) => !n.isExcluded && !n.isRead).length;
    }
    isLoading.value = loading;
    errorMessage.value = error;
    recomputeMetrics();
  }

  /// Recomputes all KPI counters, today's summary breakdown (keeping company
  /// holidays separate from employee leaves), and the 7-day cross-month chart.
  void recomputeMetrics() {
    final now = _nowProvider();
    final todayKey = FirestoreService.formatDateKey(now);

    // 1. Employees
    totalEmployeesCount.value = employees.length;
    activeEmployeesCount.value = employees
        .where((e) => e.status.toLowerCase().trim() == 'active')
        .length;

    // 2. Leaves
    pendingLeavesCount.value =
        leaveRequests.where((l) => l.isPending).length;

    // 3. Tasks (handle YYYY-MM-DD, "today", and dd MMM yyyy dueDate formats)
    final pendingTasks = tasks
        .where((t) =>
            !t.isCompleted && t.status.toLowerCase().trim() != 'completed')
        .toList();
    pendingTasksCount.value = pendingTasks.length;
    dueTodayTasksCount.value =
        pendingTasks.where((t) => _isDueToday(t.dueDate, now, todayKey)).length;

    // 4. EOD reports submitted today
    eodSubmittedTodayCount.value =
        eodReports.where((r) => r.date.trim() == todayKey).length;

    // 5. Today's attendance summary (company holidays tracked separately!)
    int present = 0;
    int working = 0;
    int onBreak = 0;
    int halfDay = 0;
    int empLeave = 0;
    int companyLeave = 0;
    final accountedIds = <String>{};

    for (final rec in todayRecords) {
      if (_isCompanyCalendarRecord(rec)) {
        companyLeave++;
        continue;
      }

      final idKey = rec.employeeId.isNotEmpty ? rec.employeeId : (rec.uid ?? '');
      if (idKey.isNotEmpty && !accountedIds.add(idKey)) continue;

      final s = rec.status.toLowerCase().trim();
      if (s == 'leave' || s == 'approved leave') {
        empLeave++;
      } else if (s == 'on break') {
        onBreak++;
        present++;
      } else if (s == 'working') {
        working++;
        present++;
      } else if (s == 'half day') {
        halfDay++;
        present++;
      } else if (s == 'full day' || s == 'present' || s == 'checked out') {
        present++;
      } else if (s != 'absent' && s != 'not checked in' && rec.checkIn != '--') {
        present++;
      }
    }

    // Include approved employee leaves covering today if no punch doc exists
    for (final lr in leaveRequests) {
      if (!lr.isApproved) continue;
      if (!lr.dates.contains(todayKey)) continue;
      final idKey = lr.employeeId.isNotEmpty ? lr.employeeId : (lr.userId ?? '');
      if (idKey.isNotEmpty && accountedIds.add(idKey)) {
        empLeave++;
      }
    }

    final total = employees.length;
    final absent = total > present + empLeave ? total - present - empLeave : 0;

    daySummary.assignAll({
      'Present': present,
      'Working': working,
      'On Break': onBreak,
      'Half Day': halfDay,
      'Leave': empLeave,
      'CompanyLeave': companyLeave,
      'Absent': absent,
    });

    // 6. 7-day cross-month chart series
    weekOverviewData.assignAll(_computeWeekOverview(now, selectedMonth.value));
  }

  List<Map<String, dynamic>> _computeWeekOverview(
    DateTime now,
    String monthLabel,
  ) {
    final range = DashboardRepository.chartDateRangeForMonth(monthLabel);
    final isCurrentMonth =
        range.monthStart.year == now.year && range.monthStart.month == now.month;
    final anchorDay = isCurrentMonth
        ? DateTime(now.year, now.month, now.day)
        : DateTime(range.monthEnd.year, range.monthEnd.month, range.monthEnd.day);

    final byDate = <String, List<AttendanceRecord>>{};
    for (final rec in chartRecords) {
      final key = rec.dateKey.trim();
      if (key.isNotEmpty) byDate.putIfAbsent(key, () => []).add(rec);
    }

    final total = employees.length;
    final series = <Map<String, dynamic>>[];

    for (int offset = 6; offset >= 0; offset--) {
      final d = anchorDay.subtract(Duration(days: offset));
      final dateKey = FirestoreService.formatDateKey(d);
      final dayRecords = byDate[dateKey] ?? const <AttendanceRecord>[];

      int pres = 0;
      int work = 0;
      int leave = 0;
      final seen = <String>{};

      for (final rec in dayRecords) {
        if (_isCompanyCalendarRecord(rec)) continue;
        final idKey =
            rec.employeeId.isNotEmpty ? rec.employeeId : (rec.uid ?? '');
        if (idKey.isNotEmpty && !seen.add(idKey)) continue;

        final s = rec.status.toLowerCase().trim();
        if (s == 'leave' || s == 'approved leave') {
          leave++;
        } else if (s == 'working' || s == 'on break') {
          work++;
          pres++;
        } else if (s == 'full day' ||
            s == 'half day' ||
            s == 'present' ||
            s == 'checked out') {
          pres++;
        }
      }

      for (final lr in leaveRequests) {
        if (!lr.isApproved) continue;
        if (!lr.dates.contains(dateKey)) continue;
        final idKey =
            lr.employeeId.isNotEmpty ? lr.employeeId : (lr.userId ?? '');
        if (idKey.isNotEmpty && seen.add(idKey)) {
          leave++;
        }
      }

      final abs = total > pres + leave ? total - pres - leave : 0;

      series.add({
        'day': DateFormat('EEE').format(d),
        'date': dateKey,
        'dayNum': d.day,
        'present': pres,
        'working': work,
        'leave': leave,
        'absent': abs,
      });
    }

    return series;
  }

  bool _isCompanyCalendarRecord(AttendanceRecord rec) {
    if (_companyCalendarDocIds.contains(rec.id)) return true;
    final s = rec.status.toLowerCase().trim();
    return s == 'week off' ||
        s == 'office leave' ||
        s == 'public holiday' ||
        s == 'emergency leave' ||
        s == 'custom leave';
  }

  static bool _isDueToday(String rawDueDate, DateTime now, String todayKey) {
    final cleaned = rawDueDate.trim().toLowerCase();
    if (cleaned.isEmpty) return false;
    if (cleaned == todayKey || cleaned.startsWith('today')) return true;
    final parsed = DateTime.tryParse(cleaned);
    if (parsed != null) {
      return parsed.year == now.year &&
          parsed.month == now.month &&
          parsed.day == now.day;
    }
    final shortFmt = DateFormat('dd MMM yyyy').format(now).toLowerCase();
    final shortNoYear = DateFormat('dd MMM').format(now).toLowerCase();
    return cleaned.contains(shortFmt) || cleaned.contains(shortNoYear);
  }

  @override
  void onClose() {
    for (final w in _workers) {
      w.dispose();
    }
    _workers.clear();
    _todayAttSub?.cancel();
    _monthAttSub?.cancel();
    _tasksSub?.cancel();
    _eodSub?.cancel();
    _notifsSub?.cancel();
    super.onClose();
  }
}
