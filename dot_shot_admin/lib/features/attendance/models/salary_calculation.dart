import '../../../models/admin_leave.dart';
import '../../../models/attendance_record.dart';
import '../../../models/leave_request.dart';

/// Explicit admin-reviewed resolution for an unresolved Forgot Checkout day
/// used solely for payroll calculation (never modifies attendance records or
/// invents checkout times).
enum SalaryDayResolution {
  fullDay,
  halfDay,
  absent;

  String get key => name;

  String get label {
    switch (this) {
      case SalaryDayResolution.fullDay:
        return 'Full Day (1.0)';
      case SalaryDayResolution.halfDay:
        return 'Half Day (0.5)';
      case SalaryDayResolution.absent:
        return 'Absent (0.0)';
    }
  }

  static SalaryDayResolution? fromKey(String? raw) {
    final v = (raw ?? '').trim().toLowerCase();
    switch (v) {
      case 'fullday':
      case 'full_day':
      case 'full day':
        return SalaryDayResolution.fullDay;
      case 'halfday':
      case 'half_day':
      case 'half day':
        return SalaryDayResolution.halfDay;
      case 'absent':
        return SalaryDayResolution.absent;
      default:
        return null;
    }
  }
}

enum SalaryDayClassification {
  beforeJoining,
  afterEndDate,
  weekOff,
  holiday,
  fullDay,
  halfDay,
  absent,
  approvedUnpaidLeave,
  forgotCheckoutUnresolved,
  upcoming,
}

/// Per-day classification produced by [SalaryCalculator] for auditability.
class SalaryDayBreakdown {
  final String dateKey;
  final SalaryDayClassification classification;
  final double payableUnits;
  final bool hasPendingLeave;
  final bool resolvedFromForgotCheckout;
  final String? note;

  const SalaryDayBreakdown({
    required this.dateKey,
    required this.classification,
    required this.payableUnits,
    this.hasPendingLeave = false,
    this.resolvedFromForgotCheckout = false,
    this.note,
  });
}

/// Pure input model for [SalaryCalculator.calculate].
class SalaryCalculationInput {
  final String employeeUid;
  final String employeeId;
  final int year;
  final int month; // 1..12
  final double monthlySalary;
  final List<AttendanceRecord> attendanceRecords;
  final List<LeaveRequest> leaveRequests;
  final List<AdminLeave> adminLeaves;

  /// Weekdays treated as weekly off (`DateTime.monday`..`DateTime.sunday`).
  /// Defaults to `{DateTime.sunday}` matching existing `AttendanceController`.
  final Set<int> weeklyOffWeekdays;

  /// Optional inclusive employment start date (date-only). Dates strictly
  /// before this date are excluded from scheduled working days.
  final DateTime? joiningDate;

  /// Optional inclusive employment end date (date-only). Dates strictly after
  /// this date are excluded from scheduled working days.
  final DateTime? employmentEndDate;

  /// Current IST date (`YYYY-MM-DD`) used to detect prior-day missing
  /// checkouts and distinguish upcoming future dates in an ongoing month.
  final String todayIstKey;

  /// Optional explicit admin-reviewed resolutions for Forgot Checkout dates.
  final Map<String, SalaryDayResolution> forgotCheckoutResolutions;

  const SalaryCalculationInput({
    required this.employeeUid,
    required this.employeeId,
    required this.year,
    required this.month,
    required this.monthlySalary,
    required this.attendanceRecords,
    required this.leaveRequests,
    required this.adminLeaves,
    this.weeklyOffWeekdays = const {DateTime.sunday},
    this.joiningDate,
    this.employmentEndDate,
    required this.todayIstKey,
    this.forgotCheckoutResolutions = const {},
  });
}

/// Reconciled monthly salary calculation output using exact integer paise
/// arithmetic (`1.00 = 100 paise`) to prevent floating-point rounding drift.
class SalaryCalculationResult {
  static const int currentCalculationVersion = 1;

  final int year;
  final int month;
  final String payrollMonthKey; // YYYY_MM
  final int monthlySalaryPaise;
  final int totalWorkingDays;
  final int fullDays;
  final int halfDays;
  final int absentDays;
  final int approvedUnpaidLeaveDays;
  final int pendingLeaveDays;
  final int weeklyOffDays;
  final int holidayDays;
  final int upcomingWorkingDays;
  final int excludedFutureDays;
  final int unresolvedForgotCheckoutDays;
  final List<String> unresolvedForgotCheckoutDates;
  final Map<String, SalaryDayResolution> appliedForgotCheckoutResolutions;
  final int payableHalfUnits; // fullDays * 2 + halfDays
  final int perDaySalaryPaise;
  final int totalDeductionsPaise;
  final int finalSalaryPaise;
  final int calculationVersion;
  final List<SalaryDayBreakdown> dayBreakdowns;

  const SalaryCalculationResult({
    required this.year,
    required this.month,
    required this.payrollMonthKey,
    required this.monthlySalaryPaise,
    required this.totalWorkingDays,
    required this.fullDays,
    required this.halfDays,
    required this.absentDays,
    required this.approvedUnpaidLeaveDays,
    required this.pendingLeaveDays,
    required this.weeklyOffDays,
    required this.holidayDays,
    required this.upcomingWorkingDays,
    this.excludedFutureDays = 0,
    required this.unresolvedForgotCheckoutDays,
    required this.unresolvedForgotCheckoutDates,
    required this.appliedForgotCheckoutResolutions,
    required this.payableHalfUnits,
    required this.perDaySalaryPaise,
    required this.totalDeductionsPaise,
    required this.finalSalaryPaise,
    this.calculationVersion = currentCalculationVersion,
    this.dayBreakdowns = const [],
  });

  double get monthlySalary => monthlySalaryPaise / 100.0;
  double get payableDayEquivalents => payableHalfUnits / 2.0;
  double get perDaySalary => perDaySalaryPaise / 100.0;
  double get totalDeductions => totalDeductionsPaise / 100.0;
  double get finalSalary => finalSalaryPaise / 100.0;

  bool get hasUnresolvedForgotCheckouts => unresolvedForgotCheckoutDays > 0;
  bool get hasZeroWorkingDays => totalWorkingDays == 0;
  bool get canFinalize =>
      monthlySalaryPaise > 0 && !hasUnresolvedForgotCheckouts;

  /// Verifies mathematical reconciliation:
  /// - scheduled days = full + half + absent + approved unpaid leave
  ///   + unresolved forgot checkout + upcoming working days
  /// - base salary = final salary + total deductions (when working days > 0)
  bool get isReconciled {
    final daySum = fullDays +
        halfDays +
        absentDays +
        approvedUnpaidLeaveDays +
        unresolvedForgotCheckoutDays +
        upcomingWorkingDays;
    if (daySum != totalWorkingDays) return false;
    if (totalWorkingDays == 0) {
      return finalSalaryPaise == 0 && totalDeductionsPaise == 0;
    }
    return finalSalaryPaise + totalDeductionsPaise == monthlySalaryPaise;
  }
}

/// Pure, deterministic, decimal-safe employee monthly salary calculator.
///
/// Contains zero Flutter or Firebase dependencies so it can be thoroughly
/// unit-tested in isolation.
class SalaryCalculator {
  SalaryCalculator._();

  static const int calculationVersion = 1;

  /// Formats `year` and `month` as `YYYY_MM` (matches deterministic doc ID).
  static String formatMonthKey(int year, int month) =>
      '${year.toString().padLeft(4, '0')}_${month.toString().padLeft(2, '0')}';

  /// Formats a date as `YYYY-MM-DD`.
  static String formatDateKey(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';

  /// Deterministic payroll document ID: `{employeeUid}_{YYYY_MM}`.
  static String buildDocumentId({
    required String employeeUid,
    required int year,
    required int month,
  }) =>
      '${employeeUid.trim()}_${formatMonthKey(year, month)}';

  /// Parses employee joining/end date strings safely (`dd/MM/yyyy`,
  /// `yyyy-MM-dd`, ISO-8601). Returns `null` for `'N/A'` or invalid strings.
  static DateTime? parseFlexibleDate(String? raw) {
    final value = (raw ?? '').trim();
    if (value.isEmpty || value.toUpperCase() == 'N/A' || value == '--') {
      return null;
    }

    // dd/MM/yyyy or dd-MM-yyyy
    final dmy = RegExp(r'^(\d{1,2})[/-](\d{1,2})[/-](\d{4})$').firstMatch(value);
    if (dmy != null) {
      final day = int.tryParse(dmy.group(1)!);
      final month = int.tryParse(dmy.group(2)!);
      final year = int.tryParse(dmy.group(3)!);
      if (day != null &&
          month != null &&
          year != null &&
          month >= 1 &&
          month <= 12 &&
          day >= 1 &&
          day <= daysInMonth(year, month)) {
        return DateTime(year, month, day);
      }
      return null;
    }

    // yyyy-MM-dd prefix or ISO string
    final ymd = RegExp(r'^(\d{4})-(\d{2})-(\d{2})').firstMatch(value);
    if (ymd != null) {
      final year = int.tryParse(ymd.group(1)!);
      final month = int.tryParse(ymd.group(2)!);
      final day = int.tryParse(ymd.group(3)!);
      if (year != null &&
          month != null &&
          day != null &&
          month >= 1 &&
          month <= 12 &&
          day >= 1 &&
          day <= daysInMonth(year, month)) {
        return DateTime(year, month, day);
      }
      return null;
    }

    final parsed = DateTime.tryParse(value);
    if (parsed != null) {
      return DateTime(parsed.year, parsed.month, parsed.day);
    }
    return null;
  }

  /// Exact number of calendar days in `(year, month)`.
  static int daysInMonth(int year, int month) => DateTime(year, month + 1, 0).day;

  /// Converts a double rupee/currency value to exact integer paise (rounded
  /// half-away-from-zero).
  static int toPaise(double amount) {
    if (!amount.isFinite || amount <= 0) return 0;
    return (amount * 100).round();
  }

  /// Divides `numerator / denominator` using `BigInt` with half-away-from-zero
  /// rounding so intermediate currency values never accumulate float error.
  static int roundDivideBigInt(BigInt numerator, BigInt denominator) {
    if (denominator == BigInt.zero) return 0;
    final neg = numerator.isNegative != denominator.isNegative;
    final n = numerator.abs();
    final d = denominator.abs();
    final q = n ~/ d;
    final r = n % d;
    final roundUp = (r * BigInt.from(2)) >= d;
    final result = roundUp ? q + BigInt.one : q;
    return neg ? -result.toInt() : result.toInt();
  }

  /// Calculates the full reconciled monthly salary breakdown.
  static SalaryCalculationResult calculate(SalaryCalculationInput input) {
    final totalDaysInMonth = daysInMonth(input.year, input.month);
    final basePaise = toPaise(input.monthlySalary);
    final monthKey = formatMonthKey(input.year, input.month);

    final joining = input.joiningDate != null
        ? DateTime(
            input.joiningDate!.year,
            input.joiningDate!.month,
            input.joiningDate!.day,
          )
        : null;
    final endDate = input.employmentEndDate != null
        ? DateTime(
            input.employmentEndDate!.year,
            input.employmentEndDate!.month,
            input.employmentEndDate!.day,
          )
        : null;

    // Index admin leaves by dateKey (active only).
    final adminLeaveByDate = <String, AdminLeave>{};
    for (final al in input.adminLeaves) {
      if (!al.isActive) continue;
      for (final d in al.dates) {
        final key = d.trim();
        if (key.isEmpty) continue;
        // Prefer week off / public holiday / office leave over generic notes.
        final existing = adminLeaveByDate[key];
        if (existing == null || (!existing.doesNotCountAsAbsence && al.doesNotCountAsAbsence)) {
          adminLeaveByDate[key] = al;
        }
      }
    }

    // Filter attendance strictly to this employee (UID or employeeId).
    final attendanceByDate = <String, List<AttendanceRecord>>{};
    for (final rec in input.attendanceRecords) {
      if (!_matchesEmployee(
        recordUid: rec.uid,
        recordEmployeeId: rec.employeeId,
        targetUid: input.employeeUid,
        targetEmployeeId: input.employeeId,
      )) {
        continue;
      }
      attendanceByDate.putIfAbsent(rec.dateKey.trim(), () => []).add(rec);
    }

    // Collect approved & pending leave dates strictly for this employee.
    final approvedLeaveDates = <String>{};
    final pendingLeaveDates = <String>{};
    for (final lr in input.leaveRequests) {
      if (!_matchesEmployee(
        recordUid: lr.userId,
        recordEmployeeId: lr.employeeId,
        targetUid: input.employeeUid,
        targetEmployeeId: input.employeeId,
      )) {
        continue;
      }
      final status = lr.status.trim().toLowerCase();
      if (status == 'approved') {
        for (final d in lr.dates) {
          final key = d.trim();
          if (key.isNotEmpty) approvedLeaveDates.add(key);
        }
      } else if (status == 'pending') {
        for (final d in lr.dates) {
          final key = d.trim();
          if (key.isNotEmpty) pendingLeaveDates.add(key);
        }
      }
      // Rejected leave is intentionally ignored — actual attendance applies.
    }

    int totalWorkingDays = 0;
    int fullDays = 0;
    int halfDays = 0;
    int absentDays = 0;
    int approvedUnpaidLeaveDays = 0;
    int pendingLeaveDays = 0;
    int weeklyOffDays = 0;
    int holidayDays = 0;
    int excludedFutureDays = 0;
    int unresolvedForgotCheckoutDays = 0;
    final unresolvedForgotCheckoutDates = <String>[];
    final appliedResolutions = <String, SalaryDayResolution>{};
    final breakdowns = <SalaryDayBreakdown>[];

    for (var day = 1; day <= totalDaysInMonth; day++) {
      final date = DateTime(input.year, input.month, day);
      final dateKey = formatDateKey(date);

      // 0. Future calendar dates are strictly excluded from all counts,
      //    working days, leave deductions, attendance, and salary totals.
      if (dateKey.compareTo(input.todayIstKey) > 0) {
        excludedFutureDays++;
        breakdowns.add(
          SalaryDayBreakdown(
            dateKey: dateKey,
            classification: SalaryDayClassification.upcoming,
            payableUnits: 0,
            note: 'Future date excluded from calculation',
          ),
        );
        continue;
      }

      // 1. Dates before joining date are excluded from denominator.
      if (joining != null && date.isBefore(joining)) {
        breakdowns.add(
          SalaryDayBreakdown(
            dateKey: dateKey,
            classification: SalaryDayClassification.beforeJoining,
            payableUnits: 0,
            note: 'Before joining date',
          ),
        );
        continue;
      }

      // 2. Dates after employment end date are excluded from denominator.
      if (endDate != null && date.isAfter(endDate)) {
        breakdowns.add(
          SalaryDayBreakdown(
            dateKey: dateKey,
            classification: SalaryDayClassification.afterEndDate,
            payableUnits: 0,
            note: 'After employment end date',
          ),
        );
        continue;
      }

      // 3. Admin-declared Week Off / Public Holiday / Office Leave excluded.
      final adminLeave = adminLeaveByDate[dateKey];
      if (adminLeave != null) {
        if (adminLeave.isWeekOff) {
          weeklyOffDays++;
          breakdowns.add(
            SalaryDayBreakdown(
              dateKey: dateKey,
              classification: SalaryDayClassification.weekOff,
              payableUnits: 0,
              note: adminLeave.displayTitle,
            ),
          );
          continue;
        }
        if (adminLeave.isPublicHoliday || adminLeave.isOfficeLeave) {
          holidayDays++;
          breakdowns.add(
            SalaryDayBreakdown(
              dateKey: dateKey,
              classification: SalaryDayClassification.holiday,
              payableUnits: 0,
              note: adminLeave.displayTitle,
            ),
          );
          continue;
        }
      }

      // 4. Configured employee weekly off weekday excluded from denominator.
      if (input.weeklyOffWeekdays.contains(date.weekday)) {
        weeklyOffDays++;
        breakdowns.add(
          SalaryDayBreakdown(
            dateKey: dateKey,
            classification: SalaryDayClassification.weekOff,
            payableUnits: 0,
            note: 'Weekly off',
          ),
        );
        continue;
      }

      // Eligible scheduled working day!
      totalWorkingDays++;

      final hasPending = pendingLeaveDates.contains(dateKey);
      if (hasPending) {
        // Pending leave is tracked separately and NEVER auto-deducted.
        pendingLeaveDays++;
      }

      final dayRecords = attendanceByDate[dateKey] ?? const [];
      final hasApprovedLeave = approvedLeaveDates.contains(dateKey);

      // 5. Evaluate actual attendance FIRST (prevents double deduction when
      //    an approved leave overlaps an actual attendance record).
      if (dayRecords.isNotEmpty) {
        final hasForgot = dayRecords.any(
          (r) => r.isMissedCheckoutBefore(input.todayIstKey),
        );
        if (hasForgot) {
          final resolution = input.forgotCheckoutResolutions[dateKey];
          if (resolution != null) {
            appliedResolutions[dateKey] = resolution;
            switch (resolution) {
              case SalaryDayResolution.fullDay:
                fullDays++;
                breakdowns.add(
                  SalaryDayBreakdown(
                    dateKey: dateKey,
                    classification: SalaryDayClassification.fullDay,
                    payableUnits: 1.0,
                    hasPendingLeave: hasPending,
                    resolvedFromForgotCheckout: true,
                    note: 'Resolved by admin: Full Day',
                  ),
                );
                break;
              case SalaryDayResolution.halfDay:
                halfDays++;
                breakdowns.add(
                  SalaryDayBreakdown(
                    dateKey: dateKey,
                    classification: SalaryDayClassification.halfDay,
                    payableUnits: 0.5,
                    hasPendingLeave: hasPending,
                    resolvedFromForgotCheckout: true,
                    note: 'Resolved by admin: Half Day',
                  ),
                );
                break;
              case SalaryDayResolution.absent:
                absentDays++;
                breakdowns.add(
                  SalaryDayBreakdown(
                    dateKey: dateKey,
                    classification: SalaryDayClassification.absent,
                    payableUnits: 0,
                    hasPendingLeave: hasPending,
                    resolvedFromForgotCheckout: true,
                    note: 'Resolved by admin: Absent',
                  ),
                );
                break;
            }
          } else {
            unresolvedForgotCheckoutDays++;
            unresolvedForgotCheckoutDates.add(dateKey);
            breakdowns.add(
              SalaryDayBreakdown(
                dateKey: dateKey,
                classification: SalaryDayClassification.forgotCheckoutUnresolved,
                payableUnits: 0,
                hasPendingLeave: hasPending,
                note: 'Forgot Checkout — review required before finalizing',
              ),
            );
          }
          continue;
        }

        if (dayRecords.any((r) => r.isFullDay || r.isPresent || r.isWorking)) {
          fullDays++;
          breakdowns.add(
            SalaryDayBreakdown(
              dateKey: dateKey,
              classification: SalaryDayClassification.fullDay,
              payableUnits: 1.0,
              hasPendingLeave: hasPending,
            ),
          );
          continue;
        }

        if (dayRecords.any((r) => r.isHalfDay)) {
          halfDays++;
          breakdowns.add(
            SalaryDayBreakdown(
              dateKey: dateKey,
              classification: SalaryDayClassification.halfDay,
              payableUnits: 0.5,
              hasPendingLeave: hasPending,
            ),
          );
          continue;
        }

        if (dayRecords.any((r) => r.isOnLeave) || hasApprovedLeave) {
          approvedUnpaidLeaveDays++;
          breakdowns.add(
            SalaryDayBreakdown(
              dateKey: dateKey,
              classification: SalaryDayClassification.approvedUnpaidLeave,
              payableUnits: 0,
              hasPendingLeave: hasPending,
              note: 'Approved unpaid leave',
            ),
          );
          continue;
        }

        // Explicit Absent attendance record.
        if (dayRecords.any((r) => r.isAbsent)) {
          absentDays++;
          breakdowns.add(
            SalaryDayBreakdown(
              dateKey: dateKey,
              classification: SalaryDayClassification.absent,
              payableUnits: 0,
              hasPendingLeave: hasPending,
            ),
          );
          continue;
        }
      }

      // 6. No attendance record — check approved unpaid leave.
      if (hasApprovedLeave) {
        approvedUnpaidLeaveDays++;
        breakdowns.add(
          SalaryDayBreakdown(
            dateKey: dateKey,
            classification: SalaryDayClassification.approvedUnpaidLeave,
            payableUnits: 0,
            hasPendingLeave: hasPending,
            note: 'Approved unpaid leave',
          ),
        );
        continue;
      }

      // 7. Past/current working day with no attendance and no approved leave.
      absentDays++;
      breakdowns.add(
        SalaryDayBreakdown(
          dateKey: dateKey,
          classification: SalaryDayClassification.absent,
          payableUnits: 0,
          hasPendingLeave: hasPending,
          note: hasPending ? 'Pending leave (not auto-deducted as leave)' : null,
        ),
      );
    }

    final payableHalfUnits = (fullDays * 2) + halfDays;
    final int perDayPaise;
    final int finalPaise;
    final int deductionsPaise;

    if (totalWorkingDays == 0 || basePaise == 0) {
      perDayPaise = 0;
      finalPaise = 0;
      deductionsPaise = 0;
    } else {
      final baseBig = BigInt.from(basePaise);
      final workDaysBig = BigInt.from(totalWorkingDays);
      perDayPaise = roundDivideBigInt(baseBig, workDaysBig);
      // Direct rational calculation avoids intermediate rounding drift.
      finalPaise = roundDivideBigInt(
        baseBig * BigInt.from(payableHalfUnits),
        workDaysBig * BigInt.from(2),
      );
      deductionsPaise = basePaise - finalPaise;
    }

    return SalaryCalculationResult(
      year: input.year,
      month: input.month,
      payrollMonthKey: monthKey,
      monthlySalaryPaise: basePaise,
      totalWorkingDays: totalWorkingDays,
      fullDays: fullDays,
      halfDays: halfDays,
      absentDays: absentDays,
      approvedUnpaidLeaveDays: approvedUnpaidLeaveDays,
      pendingLeaveDays: pendingLeaveDays,
      weeklyOffDays: weeklyOffDays,
      holidayDays: holidayDays,
      upcomingWorkingDays: 0,
      excludedFutureDays: excludedFutureDays,
      unresolvedForgotCheckoutDays: unresolvedForgotCheckoutDays,
      unresolvedForgotCheckoutDates: unresolvedForgotCheckoutDates,
      appliedForgotCheckoutResolutions: appliedResolutions,
      payableHalfUnits: payableHalfUnits,
      perDaySalaryPaise: perDayPaise,
      totalDeductionsPaise: deductionsPaise,
      finalSalaryPaise: finalPaise,
      calculationVersion: calculationVersion,
      dayBreakdowns: breakdowns,
    );
  }

  static bool _matchesEmployee({
    required String? recordUid,
    required String recordEmployeeId,
    required String targetUid,
    required String targetEmployeeId,
  }) {
    final cleanTargetUid = targetUid.trim();
    final cleanTargetEmpId = targetEmployeeId.trim();
    final cleanRecUid = (recordUid ?? '').trim();
    final cleanRecEmpId = recordEmployeeId.trim();

    if (cleanTargetUid.isNotEmpty &&
        cleanRecUid.isNotEmpty &&
        cleanRecUid == cleanTargetUid) {
      return true;
    }
    if (cleanTargetEmpId.isNotEmpty &&
        cleanRecEmpId.isNotEmpty &&
        cleanRecEmpId == cleanTargetEmpId) {
      return true;
    }
    return false;
  }
}
