import 'dart:async';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/services/auth_service.dart';
import '../../../core/services/firestore_service.dart';
import '../../../core/services/logger_service.dart';
import '../../../data/repositories/salary_data_repository.dart';
import '../../../models/employee.dart';
import '../models/salary_calculation.dart';
import '../models/salary_record.dart';
import 'attendance_controller.dart';

/// Pure GetX controller for Monthly Employee Salary Calculation & Payroll.
///
/// Reuses [AttendanceController]'s already-active streams (`employees`,
/// `monthRecords`, `leaveRequests`, `adminLeaves`) — opening ZERO duplicate
/// attendance/user/leave listeners. Maintains only one document subscription
/// for the currently selected `{employeeUid}_{YYYY_MM}` payroll record and
/// cancels it cleanly on employee/month switch or controller disposal.
class SalaryController extends GetxController {
  final SalaryDataRepository repository;
  final AttendanceController? attendanceController;
  final String Function()? currentUserRoleProvider;
  final DateTime Function() _nowProvider;

  SalaryController({
    required this.repository,
    this.attendanceController,
    this.currentUserRoleProvider,
    DateTime Function()? nowProvider,
  }) : _nowProvider = nowProvider ?? (() => FirestoreService.nowIst);

  static SalaryController get to => Get.find<SalaryController>();

  // Reactive state
  final Rxn<Employee> selectedEmployeeRx = Rxn<Employee>();
  final RxString selectedMonthLabelRx = ''.obs;
  final RxString monthlySalaryInputRx = ''.obs;
  final RxnString inputErrorRx = RxnString();
  final RxnString errorMessageRx = RxnString();
  final RxnString successMessageRx = RxnString();
  final RxBool isLoadingRecord = false.obs;
  final RxBool isSaving = false.obs;
  final Rxn<SalaryRecord> savedRecordRx = Rxn<SalaryRecord>();
  final Rxn<SalaryCalculationResult> calculationRx =
      Rxn<SalaryCalculationResult>();
  final RxMap<String, SalaryDayResolution> forgotCheckoutResolutions =
      <String, SalaryDayResolution>{}.obs;

  /// Optional per-employee weekly off override (defaults to Sunday matching
  /// existing `AttendanceController` policy; never hardcoded inside the math).
  final RxSet<int> weeklyOffWeekdays = <int>{DateTime.sunday}.obs;

  StreamSubscription<SalaryRecord?>? _recordSub;
  final List<Worker> _workers = <Worker>[];
  String _activeDocId = '';
  int _streamGeneration = 0;

  String get _actorRole {
    if (currentUserRoleProvider != null) return currentUserRoleProvider!();
    if (Get.isRegistered<AuthService>()) {
      return AuthService.to.currentUserRx.value?.role ??
          AppConstants.roleEmployee;
    }
    return AppConstants.roleEmployee;
  }

  bool get isAuthorizedAdmin => SalaryDataRepository.canManagePayroll(_actorRole);

  AttendanceController? get _attCtrl =>
      attendanceController ??
      (Get.isRegistered<AttendanceController>()
          ? AttendanceController.to
          : null);

  bool get hasActiveRecordSubscription => _recordSub != null;

  @override
  void onInit() {
    super.onInit();
    final att = _attCtrl;
    if (att != null) {
      _syncFromAttendance(att);
      _workers.add(
        ever<String?>(att.selectedEmployeeIdRx, (_) => _syncFromAttendance(att)),
      );
      _workers.add(
        ever<String>(att.selectedMonthRx, (_) => _syncFromAttendance(att)),
      );
      _workers.add(
        ever(att.employees, (_) => _syncFromAttendance(att)),
      );
      _workers.add(
        ever(att.monthRecords, (_) => recalculate()),
      );
      _workers.add(
        ever(att.leaveRequests, (_) => recalculate()),
      );
      _workers.add(
        ever(att.adminLeaves, (_) => recalculate()),
      );
    }
  }

  void _syncFromAttendance(AttendanceController att) {
    final empId = att.selectedEmployeeIdRx.value;
    final monthLabel = att.selectedMonthRx.value;

    Employee? emp;
    if (empId != null && empId.isNotEmpty && empId != 'all') {
      emp = att.employees.firstWhereOrNull(
        (e) => e.uid == empId || e.id == empId,
      );
    }

    final prevUid = selectedEmployeeRx.value?.uid ?? '';
    final newUid = emp?.uid ?? '';
    final prevMonth = selectedMonthLabelRx.value;

    selectedEmployeeRx.value = emp;
    selectedMonthLabelRx.value = monthLabel;

    final contextChanged = prevUid != newUid || prevMonth != monthLabel;
    if (contextChanged) {
      errorMessageRx.value = null;
      successMessageRx.value = null;
      inputErrorRx.value = null;
      forgotCheckoutResolutions.clear();
      monthlySalaryInputRx.value = '';
      savedRecordRx.value = null;
      calculationRx.value = null;

      if (emp == null || !isAuthorizedAdmin) {
        _cancelRecordStream();
        return;
      }

      _subscribeToSavedRecord(emp, monthLabel);
    }

    if (emp != null && isAuthorizedAdmin) {
      recalculate();
    }
  }

  ({int year, int month}) _parseMonthYear(String label) {
    try {
      final parsed = DateFormat('MMMM yyyy').parse(label.trim());
      return (year: parsed.year, month: parsed.month);
    } catch (_) {
      final now = _nowProvider();
      return (year: now.year, month: now.month);
    }
  }

  void _cancelRecordStream() {
    _streamGeneration++;
    _recordSub?.cancel();
    _recordSub = null;
    _activeDocId = '';
    isLoadingRecord.value = false;
  }

  void _subscribeToSavedRecord(Employee emp, String monthLabel) {
    final uid = emp.uid.trim();
    if (uid.isEmpty || !repository.hasFirestore) {
      _cancelRecordStream();
      return;
    }

    final ym = _parseMonthYear(monthLabel);
    final docId = SalaryCalculator.buildDocumentId(
      employeeUid: uid,
      year: ym.year,
      month: ym.month,
    );

    if (_activeDocId == docId && _recordSub != null) return;

    _cancelRecordStream();
    _activeDocId = docId;
    final token = ++_streamGeneration;
    isLoadingRecord.value = true;

    _recordSub = repository
        .watchPayrollRecord(
          employeeUid: uid,
          year: ym.year,
          month: ym.month,
        )
        ?.listen(
          (record) {
            if (token != _streamGeneration) return;
            isLoadingRecord.value = false;
            errorMessageRx.value = null;
            savedRecordRx.value = record;

            if (record != null) {
              // Pre-populate base salary & saved resolutions when opening an
              // already-saved employee/month without clobbering active typing.
              if (monthlySalaryInputRx.value.trim().isEmpty) {
                monthlySalaryInputRx.value =
                    _formatEditableSalary(record.monthlySalary);
              }
              if (forgotCheckoutResolutions.isEmpty &&
                  record.resolvedForgotCheckouts.isNotEmpty) {
                forgotCheckoutResolutions.assignAll(
                  record.resolvedForgotCheckouts,
                );
              }
            }
            recalculate();
          },
          onError: (err) {
            if (token != _streamGeneration) return;
            isLoadingRecord.value = false;
            LoggerService.error('SalaryCtrl', 'payroll stream error', err);
            errorMessageRx.value =
                'Unable to load saved payroll record. Please retry.';
          },
        );
  }

  void retryLoadSavedRecord() {
    final emp = selectedEmployeeRx.value;
    if (emp == null || !isAuthorizedAdmin) return;
    _activeDocId = '';
    _subscribeToSavedRecord(emp, selectedMonthLabelRx.value);
  }

  void setMonthlySalaryInput(String raw) {
    monthlySalaryInputRx.value = raw;
    successMessageRx.value = null;
    if (raw.trim().isEmpty) {
      inputErrorRx.value = null;
      calculationRx.value = null;
      return;
    }
    final parsed = parseSalaryInput(raw);
    if (parsed == null || parsed <= 0) {
      inputErrorRx.value = 'Enter a valid salary greater than zero.';
      calculationRx.value = null;
      return;
    }
    inputErrorRx.value = null;
    recalculate();
  }

  /// Parses salary input removing commas/spaces/currency symbols safely.
  static double? parseSalaryInput(String raw) {
    final cleaned = raw.replaceAll(RegExp(r'[₹,\s]'), '').trim();
    if (cleaned.isEmpty) return null;
    final val = double.tryParse(cleaned);
    if (val == null || !val.isFinite) return null;
    return val;
  }

  void setForgotCheckoutResolution(
    String dateKey,
    SalaryDayResolution? resolution,
  ) {
    if (resolution == null) {
      forgotCheckoutResolutions.remove(dateKey);
    } else {
      forgotCheckoutResolutions[dateKey] = resolution;
    }
    successMessageRx.value = null;
    recalculate();
  }

  void setWeeklyOffWeekdays(Set<int> weekdays) {
    weeklyOffWeekdays.assignAll(weekdays);
    recalculate();
  }

  /// Recomputes live monthly salary breakdown from the current employee's
  /// attendance, leaves, holidays, and entered base salary.
  void recalculate() {
    if (!isAuthorizedAdmin) {
      calculationRx.value = null;
      return;
    }
    final emp = selectedEmployeeRx.value;
    final att = _attCtrl;
    if (emp == null || att == null) {
      calculationRx.value = null;
      return;
    }

    final parsedSalary = parseSalaryInput(monthlySalaryInputRx.value);
    if (parsedSalary == null || parsedSalary <= 0) {
      calculationRx.value = null;
      return;
    }

    final ym = _parseMonthYear(selectedMonthLabelRx.value);
    final joining = SalaryCalculator.parseFlexibleDate(emp.joiningDate);
    final todayIstKey = FirestoreService.formatDateKey(_nowProvider());

    final result = SalaryCalculator.calculate(
      SalaryCalculationInput(
        employeeUid: emp.uid,
        employeeId: emp.id,
        year: ym.year,
        month: ym.month,
        monthlySalary: parsedSalary,
        attendanceRecords: att.monthRecords.toList(),
        leaveRequests: att.leaveRequests.toList(),
        adminLeaves: att.adminLeaves.toList(),
        weeklyOffWeekdays: weeklyOffWeekdays.toSet(),
        joiningDate: joining,
        todayIstKey: todayIstKey,
        forgotCheckoutResolutions: Map<String, SalaryDayResolution>.from(
          forgotCheckoutResolutions,
        ),
      ),
    );
    calculationRx.value = result;
  }

  /// Saves a Draft, Calculated, or Finalized payroll snapshot.
  /// Guarded against duplicates, invalid input, non-admin callers, and
  /// unresolved Forgot Checkout dates when finalizing.
  Future<({bool ok, String message})> saveRecord(
    SalaryRecordStatus targetStatus,
  ) async {
    if (isSaving.value) {
      return (ok: false, message: 'A save operation is already in progress.');
    }
    if (!isAuthorizedAdmin) {
      return (
        ok: false,
        message: 'Only administrators can save payroll records.',
      );
    }
    final emp = selectedEmployeeRx.value;
    if (emp == null || emp.uid.trim().isEmpty) {
      return (ok: false, message: 'Select a valid employee first.');
    }

    final parsedSalary = parseSalaryInput(monthlySalaryInputRx.value);
    if (parsedSalary == null || parsedSalary <= 0) {
      inputErrorRx.value = 'Enter a valid salary greater than zero.';
      return (
        ok: false,
        message: 'Monthly base salary must be greater than zero.',
      );
    }

    recalculate();
    final calc = calculationRx.value;
    if (calc == null) {
      return (ok: false, message: 'Unable to calculate salary right now.');
    }

    if (targetStatus == SalaryRecordStatus.finalized && !calc.canFinalize) {
      return (
        ok: false,
        message:
            'Resolve all ${calc.unresolvedForgotCheckoutDays} Forgot Checkout record(s) before finalizing payroll.',
      );
    }

    final existing = savedRecordRx.value;
    if (existing != null && existing.isFinalized) {
      return (
        ok: false,
        message:
            'This payroll is Finalized. Use Revise Finalized Payroll with a reason.',
      );
    }

    isSaving.value = true;
    errorMessageRx.value = null;
    successMessageRx.value = null;

    try {
      final actorUid = repository.resolveActingUid();
      final record = SalaryRecord.fromCalculation(
        employeeUid: emp.uid,
        employeeId: emp.id,
        employeeName: emp.cleanName,
        result: calc,
        status: targetStatus,
        actorUid: actorUid,
        existing: existing,
      );

      final saved = await repository.savePayrollRecord(
        record: record,
        actorRole: _actorRole,
        hasUnresolvedForgotCheckouts: calc.hasUnresolvedForgotCheckouts,
        existingRecord: existing,
      );
      savedRecordRx.value = saved;
      final msg = 'Payroll saved as ${saved.status.label}.';
      successMessageRx.value = msg;
      return (ok: true, message: msg);
    } catch (e) {
      final msg = e.toString().replaceFirst('Exception: ', '');
      errorMessageRx.value = msg;
      return (ok: false, message: msg);
    } finally {
      isSaving.value = false;
    }
  }

  /// Controlled revision workflow for an already-Finalized payroll record.
  Future<({bool ok, String message})> reviseFinalized({
    required String reason,
    SalaryRecordStatus targetStatus = SalaryRecordStatus.finalized,
  }) async {
    if (isSaving.value) {
      return (ok: false, message: 'A save operation is already in progress.');
    }
    if (!isAuthorizedAdmin) {
      return (
        ok: false,
        message: 'Only administrators can revise finalized payroll.',
      );
    }
    final existing = savedRecordRx.value;
    final emp = selectedEmployeeRx.value;
    if (existing == null || !existing.isFinalized || emp == null) {
      return (ok: false, message: 'No finalized payroll record to revise.');
    }
    final cleanReason = reason.trim();
    if (cleanReason.length < 5) {
      return (
        ok: false,
        message: 'Enter a revision reason (minimum 5 characters).',
      );
    }

    recalculate();
    final calc = calculationRx.value;
    if (calc == null) {
      return (
        ok: false,
        message: 'Enter a valid monthly salary before revising.',
      );
    }
    if (targetStatus == SalaryRecordStatus.finalized && !calc.canFinalize) {
      return (
        ok: false,
        message:
            'Resolve all Forgot Checkout records before re-finalizing payroll.',
      );
    }

    isSaving.value = true;
    errorMessageRx.value = null;
    successMessageRx.value = null;

    try {
      final actorUid = repository.resolveActingUid();
      final revisedDraft = SalaryRecord.fromCalculation(
        employeeUid: emp.uid,
        employeeId: emp.id,
        employeeName: emp.cleanName,
        result: calc,
        status: targetStatus,
        actorUid: actorUid,
        existing: existing,
        revisionReason: cleanReason,
      );

      final saved = await repository.reviseFinalizedRecord(
        existingFinalized: existing,
        revisedRecord: revisedDraft,
        reason: cleanReason,
        actorRole: _actorRole,
        hasUnresolvedForgotCheckouts: calc.hasUnresolvedForgotCheckouts,
      );
      savedRecordRx.value = saved;
      final msg =
          'Revision #${saved.revisionNumber} saved (${saved.status.label}).';
      successMessageRx.value = msg;
      return (ok: true, message: msg);
    } catch (e) {
      final msg = e.toString().replaceFirst('Exception: ', '');
      errorMessageRx.value = msg;
      return (ok: false, message: msg);
    } finally {
      isSaving.value = false;
    }
  }

  /// Directly selects employee & month (useful in standalone tests or dialogs).
  void selectContextForTesting({
    required Employee? employee,
    required String monthLabel,
  }) {
    selectedEmployeeRx.value = employee;
    selectedMonthLabelRx.value = monthLabel;
    forgotCheckoutResolutions.clear();
    monthlySalaryInputRx.value = '';
    savedRecordRx.value = null;
    calculationRx.value = null;
    if (employee != null && isAuthorizedAdmin) {
      _subscribeToSavedRecord(employee, monthLabel);
      recalculate();
    } else {
      _cancelRecordStream();
    }
  }

  String _formatEditableSalary(double amount) {
    if (amount == amount.roundToDouble()) {
      return amount.toStringAsFixed(0);
    }
    return amount.toStringAsFixed(2);
  }

  @override
  void onClose() {
    for (final w in _workers) {
      w.dispose();
    }
    _workers.clear();
    _cancelRecordStream();
    super.onClose();
  }
}
