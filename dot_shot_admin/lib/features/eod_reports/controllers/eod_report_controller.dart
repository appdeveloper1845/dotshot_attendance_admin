import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/exceptions/app_exception.dart';
import '../../../core/services/auth_service.dart';
import '../../../core/services/logger_service.dart';
import '../../../core/utils/string_utils.dart';
import '../../../data/providers/shared_firestore_streams.dart';
import '../../../data/repositories/eod_data_repository.dart';
import '../../../models/eod_report.dart';

/// Pure GetX controller for the EOD Reports module.
///
/// Reuses [SharedFirestoreStreams.usersSnapshot] for employee name/photo
/// resolution and maintains a SINGLE month-scoped listener on `eod_reports`
/// that re-subscribes whenever [selectedMonth] changes — fixing the previously
/// non-functional month filter while bounding Firestore reads.
class EodReportController extends GetxController {
  final EodDataRepository repository;
  final SharedFirestoreStreams? sharedStreams;
  final String Function()? currentUserUidProvider;
  final String Function()? currentUserNameProvider;
  final String Function()? currentUserRoleProvider;
  final bool autoStartStreams;
  final DateTime? initialMonth;

  EodReportController({
    required this.repository,
    this.sharedStreams,
    this.currentUserUidProvider,
    this.currentUserNameProvider,
    this.currentUserRoleProvider,
    this.autoStartStreams = true,
    this.initialMonth,
  }) {
    final seed = initialMonth ?? DateTime.now();
    selectedMonth.value = DateTime(seed.year, seed.month);
  }

  static EodReportController get to => Get.find<EodReportController>();

  final RxBool isLoading = true.obs;
  final RxnString errorMessage = RxnString();

  final RxList<EodReport> allReports = <EodReport>[].obs;
  final RxString searchQuery = ''.obs;
  final Rx<DateTime> selectedMonth = DateTime(DateTime.now().year, DateTime.now().month).obs;
  final RxnString selectedDateFilter = RxnString(); // Optional YYYY-MM-DD
  final RxString sortBy = 'Newest'.obs;
  final RxSet<String> reviewingIds = <String>{}.obs;

  final Map<String, String> _employeeNameMap = <String, String>{};
  final Map<String, String> _employeePhotoMap = <String, String>{};
  final Set<String> _excludedAdminIds = <String>{};
  final Set<String> _excludedAdminNames = <String>{};

  QuerySnapshot<Map<String, dynamic>>? _latestSnapshot;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _reportsSubscription;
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

  bool get canReviewReports => EodDataRepository.canReviewReports(_actorRole);

  /// `YYYY-MM` key for the active month filter.
  String get selectedMonthKey =>
      DateFormat('yyyy-MM').format(selectedMonth.value);

  /// Display label (e.g., `December 2026`).
  String get selectedMonthLabel =>
      DateFormat('MMMM yyyy').format(selectedMonth.value);

  /// Dropdown month options (always includes the active month + past 12 months).
  List<DateTime> get availableMonths {
    final now = DateTime.now();
    final set = <String, DateTime>{};
    for (int i = 0; i < 12; i++) {
      final d = DateTime(now.year, now.month - i);
      set[DateFormat('yyyy-MM').format(d)] = d;
    }
    set[selectedMonthKey] = selectedMonth.value;
    final list = set.values.toList();
    list.sort((a, b) => b.compareTo(a));
    return list;
  }

  bool get isCurrentMonthSelected {
    final now = DateTime.now();
    return selectedMonth.value.year == now.year &&
        selectedMonth.value.month == now.month;
  }

  int get reviewedCount =>
      filteredReports.where((r) => r.isReviewed).length;

  /// Month-scoped + optional daily-date + search filtered + sorted reports.
  List<EodReport> get filteredReports {
    final monthPrefix = selectedMonthKey;
    final dayFilter = selectedDateFilter.value?.trim();
    final q = searchQuery.value.trim().toLowerCase();

    final list = allReports.where((r) {
      if (!r.date.startsWith(monthPrefix)) return false;
      if (dayFilter != null && dayFilter.isNotEmpty && r.date != dayFilter) {
        return false;
      }
      if (q.isEmpty) return true;
      return r.employeeName.toLowerCase().contains(q) ||
          r.employeeId.toLowerCase().contains(q) ||
          r.project.toLowerCase().contains(q) ||
          r.description.toLowerCase().contains(q) ||
          r.remark.toLowerCase().contains(q) ||
          r.tasksCompleted.any((t) => t.toLowerCase().contains(q));
    }).toList();

    switch (sortBy.value) {
      case 'Oldest':
        list.sort((a, b) => a.date.compareTo(b.date));
        break;
      case 'Employee':
        list.sort(
          (a, b) => a.employeeName
              .toLowerCase()
              .compareTo(b.employeeName.toLowerCase()),
        );
        break;
      case 'Newest':
      default:
        list.sort((a, b) {
          final dateCmp = b.date.compareTo(a.date);
          if (dateCmp != 0) return dateCmp;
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
      _subscribeMonth(selectedMonthKey);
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

  void _subscribeMonth(String monthKey) {
    if (!repository.hasFirestore) {
      isLoading.value = false;
      return;
    }

    _reportsSubscription?.cancel();
    isLoading.value = true;
    errorMessage.value = null;

    _reportsSubscription = repository.streamReportsForMonth(monthKey).listen(
      (snapshot) {
        _latestSnapshot = snapshot;
        _processReportsSnapshot(snapshot);
      },
      onError: (Object err) {
        LoggerService.error('EodReportController', 'EOD stream error', err);
        errorMessage.value = 'Failed to load EOD reports. Please try again.';
        isLoading.value = false;
      },
    );
  }

  void _processUsersSnapshot(QuerySnapshot<Map<String, dynamic>> snap) {
    _excludedAdminIds.clear();
    _excludedAdminNames.clear();
    _employeeNameMap.clear();
    _employeePhotoMap.clear();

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

      if (name.isNotEmpty) {
        _employeeNameMap[doc.id] = name;
        if (empId.isNotEmpty) _employeeNameMap[empId] = name;
      }
      if (photo.isNotEmpty) {
        _employeePhotoMap[doc.id] = photo;
        if (empId.isNotEmpty) _employeePhotoMap[empId] = photo;
      }
    }

    if (_latestSnapshot != null) {
      _processReportsSnapshot(_latestSnapshot!);
    }
  }

  void _processReportsSnapshot(QuerySnapshot<Map<String, dynamic>> snapshot) {
    final list = <EodReport>[];

    for (final doc in snapshot.docs) {
      final data = doc.data();
      final role = (data['role'] ?? data['userRole'] ?? '').toString();
      final uid = (data['userId'] ?? data['uid'] ?? '').toString().trim();
      final empId = (data['employeeId'] ?? data['empId'] ?? data['employee_id'] ?? '')
          .toString()
          .trim();
      final resolvedName = _employeeNameMap[uid] ??
          (empId.isNotEmpty ? _employeeNameMap[empId] : null) ??
          data['employeeName']?.toString() ??
          data['name']?.toString();

      if (_isExcludedRaw(
        empId: empId,
        uid: uid,
        name: resolvedName,
        role: role,
      )) {
        continue;
      }

      if (StringUtils.isExcludedEmployee(
        uid: uid,
        employeeId: empId,
        name: resolvedName,
      )) {
        continue;
      }

      final resolvedPhoto = data['photoUrl']?.toString() ??
          _employeePhotoMap[uid] ??
          (empId.isNotEmpty ? _employeePhotoMap[empId] : null) ??
          (resolvedName != null ? _employeePhotoMap[resolvedName] : null);

      list.add(EodReport.fromFirestore(doc, resolvedName, resolvedPhoto));
    }

    allReports.assignAll(list);
    errorMessage.value = null;
    isLoading.value = false;
  }

  bool _isExcludedRaw({
    String? empId,
    String? uid,
    String? name,
    String? role,
  }) {
    if (role != null) {
      final r = role.toLowerCase().trim();
      if (r == 'admin' || r == 'super_admin' || r == 'administrator') {
        return true;
      }
    }
    if (empId != null && empId.isNotEmpty && _excludedAdminIds.contains(empId)) {
      return true;
    }
    if (uid != null && uid.isNotEmpty && _excludedAdminIds.contains(uid)) {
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
  void setSortBy(String value) => sortBy.value = value;

  void setDailyDateFilter(String? dateKey) {
    final trimmed = dateKey?.trim();
    if (trimmed == null || trimmed.isEmpty) {
      selectedDateFilter.value = null;
      return;
    }
    // Keep month synced if user picked a date in another month.
    final parsed = DateTime.tryParse(trimmed);
    if (parsed != null) {
      final targetMonth = DateTime(parsed.year, parsed.month);
      if (targetMonth.year != selectedMonth.value.year ||
          targetMonth.month != selectedMonth.value.month) {
        selectMonth(targetMonth);
      }
    }
    selectedDateFilter.value = trimmed;
  }

  void selectMonth(DateTime month) {
    final normalized = DateTime(month.year, month.month);
    if (normalized.year == selectedMonth.value.year &&
        normalized.month == selectedMonth.value.month) {
      return;
    }
    selectedMonth.value = normalized;
    selectedDateFilter.value = null;
    if (repository.hasFirestore) {
      _subscribeMonth(DateFormat('yyyy-MM').format(normalized));
    }
  }

  void previousMonth() => selectMonth(
        DateTime(selectedMonth.value.year, selectedMonth.value.month - 1),
      );

  void nextMonth() => selectMonth(
        DateTime(selectedMonth.value.year, selectedMonth.value.month + 1),
      );

  void clearFilters() {
    searchQuery.value = '';
    selectedDateFilter.value = null;
    sortBy.value = 'Newest';
  }

  Future<void> refreshReports() async {
    errorMessage.value = null;
    if (repository.hasFirestore) {
      _subscribeMonth(selectedMonthKey);
    }
  }

  Future<({bool ok, String message})> reviewReport(EodReport report) async {
    if (reviewingIds.contains(report.id)) {
      return (ok: false, message: 'This report is already being reviewed.');
    }
    if (!canReviewReports) {
      return (
        ok: false,
        message: 'Only authorized administrators or managers can review reports.',
      );
    }
    if (report.isReviewed) {
      return (ok: false, message: 'This report has already been reviewed.');
    }

    reviewingIds.add(report.id);
    try {
      await repository.reviewReport(
        docId: report.id,
        actorUid: _actorUid,
        actorName: _actorName,
        actorRole: _actorRole,
      );

      if (!repository.hasFirestore) {
        final idx = allReports.indexWhere((r) => r.id == report.id);
        if (idx >= 0) {
          allReports[idx] = allReports[idx].copyWith(
            reviewedBy: _actorName.isNotEmpty ? _actorName : _actorUid,
            updatedAt: DateTime.now(),
          );
        }
      }

      return (
        ok: true,
        message: 'Marked ${report.employeeName}\'s report as reviewed.',
      );
    } on AppException catch (e) {
      return (ok: false, message: e.message);
    } catch (e) {
      return (ok: false, message: 'Failed to mark report as reviewed: $e');
    } finally {
      reviewingIds.remove(report.id);
    }
  }

  void seedForTesting({
    List<EodReport>? reports,
    DateTime? month,
    bool loading = false,
    String? error,
  }) {
    if (month != null) {
      selectedMonth.value = DateTime(month.year, month.month);
    }
    if (reports != null) allReports.assignAll(reports);
    isLoading.value = loading;
    errorMessage.value = error;
  }

  @override
  void onClose() {
    _reportsSubscription?.cancel();
    for (final w in _workers) {
      w.dispose();
    }
    _workers.clear();
    super.onClose();
  }
}
