import 'package:flutter_test/flutter_test.dart';
import 'package:dot_shot_admin/features/attendance/models/salary_calculation.dart';
import 'package:dot_shot_admin/models/admin_leave.dart';
import 'package:dot_shot_admin/models/attendance_record.dart';
import 'package:dot_shot_admin/models/leave_request.dart';

AttendanceRecord _att(
  String dateKey,
  String status, {
  String uid = 'uid-1',
  String empId = 'DD01',
  DateTime? checkInTime,
  DateTime? checkOutTime,
  bool isAutoCheckout = false,
  String? checkoutType,
}) =>
    AttendanceRecord(
      id: '${empId}_$dateKey',
      uid: uid,
      employeeId: empId,
      employeeName: 'Aarav',
      initials: 'AA',
      dateKey: dateKey,
      date: DateTime.parse(dateKey),
      checkInTime: checkInTime,
      checkOutTime: checkOutTime,
      checkIn: checkInTime != null ? '10:30 AM' : '-- : --',
      checkOut: checkOutTime != null ? '07:00 PM' : '-- : --',
      workTime: status == 'FULL DAY'
          ? '08h 30m'
          : (status == 'HALF DAY' ? '04h 00m' : '00h 00m'),
      status: status,
      isAutoCheckout: isAutoCheckout,
      checkoutType: checkoutType,
    );

LeaveRequest _leave(
  String id,
  List<String> dates,
  String status, {
  String uid = 'uid-1',
  String empId = 'DD01',
}) =>
    LeaveRequest(
      id: id,
      userId: uid,
      employeeId: empId,
      employeeName: 'Aarav',
      initials: 'AA',
      leaveType: 'Casual Leave',
      date: dates.first,
      selectedDates: dates,
      totalDays: dates.length,
      dateRange: dates.first,
      duration: '${dates.length} Day(s)',
      reason: 'Personal',
      status: status,
      appliedTime: '1d ago',
      appliedAt: DateTime(2026, 12, 1),
    );

AdminLeave _adminLeave(String id, String type, List<String> dates) => AdminLeave(
      id: id,
      leaveType: type,
      title: type,
      message: type,
      dates: dates,
      createdByName: 'Admin',
      createdByUid: 'adm-1',
      createdAt: DateTime(2026, 12, 1),
    );

void main() {
  // December 2026: 31 days; Sundays are Dec 6, 13, 20, 27 => 4 Sundays => 27 Mon-Sat days.
  // With 1 holiday (Dec 25 Christmas): 26 scheduled working days.
  group('SalaryCalculator Pure Engine Tests', () {
    test('1-4. monthly salary divided by actual working days with full, half, and absent days', () {
      // Build 22 full days, 2 half days, 2 absent (no record), 1 holiday (Dec 25) => 26 working days.
      final holiday = _adminLeave('h1', 'Public Holiday', ['2026-12-25']);
      final records = <AttendanceRecord>[];
      int added = 0;
      for (var d = 1; d <= 31; d++) {
        final dt = DateTime(2026, 12, d);
        if (dt.weekday == DateTime.sunday || d == 25) continue;
        added++;
        final key = SalaryCalculator.formatDateKey(dt);
        if (added <= 22) {
          records.add(_att(key, 'FULL DAY'));
        } else if (added <= 24) {
          records.add(_att(key, 'HALF DAY'));
        }
        // 25th and 26th working days left without attendance => absent.
      }

      final res = SalaryCalculator.calculate(
        SalaryCalculationInput(
          employeeUid: 'uid-1',
          employeeId: 'DD01',
          year: 2026,
          month: 12,
          monthlySalary: 26000,
          attendanceRecords: records,
          leaveRequests: const [],
          adminLeaves: [holiday],
          todayIstKey: '2026-12-31',
        ),
      );

      expect(res.totalWorkingDays, 26);
      expect(res.weeklyOffDays, 4);
      expect(res.holidayDays, 1);
      expect(res.fullDays, 22);
      expect(res.halfDays, 2);
      expect(res.absentDays, 2);
      expect(res.payableDayEquivalents, 23.0);
      expect(res.perDaySalary, 1000.00);
      expect(res.finalSalary, 23000.00);
      expect(res.totalDeductions, 3000.00);
      expect(res.isReconciled, isTrue);
      expect(res.canFinalize, isTrue);
    });

    test('5-7. approved leave is unpaid; pending is not deducted as leave; rejected uses actual attendance', () {
      // Dec 2026 Mon-Sat without holidays: 27 working days.
      // Give employee Full Day for every working day except:
      // - Dec 1 & 2: approved multi-day leave (no attendance) => 2 approved unpaid leave days
      // - Dec 3: pending leave + FULL DAY attendance => NOT deducted, counts as full day & pending=1
      // - Dec 4: rejected leave + FULL DAY attendance => NOT deducted, counts as full day
      // - Dec 5: rejected leave + no attendance => counts as absent (actual attendance)
      final records = <AttendanceRecord>[];
      for (var d = 1; d <= 31; d++) {
        final dt = DateTime(2026, 12, d);
        if (dt.weekday == DateTime.sunday) continue;
        if (d == 1 || d == 2 || d == 5) continue;
        records.add(_att(SalaryCalculator.formatDateKey(dt), 'FULL DAY'));
      }

      final leaves = [
        _leave('l-approved', ['2026-12-01', '2026-12-02'], 'Approved'),
        _leave('l-pending', ['2026-12-03'], 'Pending'),
        _leave('l-rejected-1', ['2026-12-04'], 'Rejected'),
        _leave('l-rejected-2', ['2026-12-05'], 'Rejected'),
      ];

      final res = SalaryCalculator.calculate(
        SalaryCalculationInput(
          employeeUid: 'uid-1',
          employeeId: 'DD01',
          year: 2026,
          month: 12,
          monthlySalary: 27000,
          attendanceRecords: records,
          leaveRequests: leaves,
          adminLeaves: const [],
          todayIstKey: '2026-12-31',
        ),
      );

      expect(res.totalWorkingDays, 27);
      expect(res.approvedUnpaidLeaveDays, 2);
      expect(res.pendingLeaveDays, 1);
      expect(res.absentDays, 1); // Dec 5
      expect(res.fullDays, 24);
      expect(res.finalSalary, 24000.00);
      expect(res.totalDeductions, 3000.00);
      expect(res.isReconciled, isTrue);
    });

    test('8-10. holidays and weekly offs excluded; overlapping leave or attendance never double deducted', () {
      // Dec 2026: approved leave spans Dec 24 (working), Dec 25 (holiday), Dec 26 (working w/ FULL DAY attendance), Dec 27 (Sunday).
      final holiday = _adminLeave('h1', 'Public Holiday', ['2026-12-25']);
      final officeLeave = _adminLeave('o1', 'Office Leave', ['2026-12-31']);
      final records = <AttendanceRecord>[];
      for (var d = 1; d <= 31; d++) {
        final dt = DateTime(2026, 12, d);
        if (dt.weekday == DateTime.sunday || d == 25 || d == 31 || d == 24) {
          continue;
        }
        records.add(_att(SalaryCalculator.formatDateKey(dt), 'FULL DAY'));
      }

      final res = SalaryCalculator.calculate(
        SalaryCalculationInput(
          employeeUid: 'uid-1',
          employeeId: 'DD01',
          year: 2026,
          month: 12,
          monthlySalary: 25000,
          attendanceRecords: records,
          leaveRequests: [
            _leave(
              'l-overlap',
              ['2026-12-24', '2026-12-25', '2026-12-26', '2026-12-27'],
              'Approved',
            ),
          ],
          adminLeaves: [holiday, officeLeave],
          todayIstKey: '2026-12-31',
        ),
      );

      // 31 - 4 Sundays - 2 Holidays (Dec 25 & Dec 31) = 25 scheduled working days.
      expect(res.totalWorkingDays, 25);
      expect(res.weeklyOffDays, 4);
      expect(res.holidayDays, 2);
      // Only Dec 24 is deducted as approved unpaid leave; Dec 25 (holiday), Dec 26 (present), Dec 27 (Sunday) are NOT!
      expect(res.approvedUnpaidLeaveDays, 1);
      expect(res.fullDays, 24);
      expect(res.absentDays, 0);
      expect(res.finalSalary, 24000.00);
      expect(res.totalDeductions, 1000.00);
      expect(res.isReconciled, isTrue);
    });

    test('11. employee joining date and employment end date inside the month narrow scheduled days', () {
      // Only Dec 14..Dec 19 inclusive (6 days, none are Sunday) => 6 scheduled working days.
      final records = [
        for (var d = 14; d <= 19; d++)
          _att('2026-12-${d.toString().padLeft(2, '0')}', 'FULL DAY'),
      ];

      final res = SalaryCalculator.calculate(
        SalaryCalculationInput(
          employeeUid: 'uid-1',
          employeeId: 'DD01',
          year: 2026,
          month: 12,
          monthlySalary: 18000,
          attendanceRecords: records,
          leaveRequests: const [],
          adminLeaves: const [],
          joiningDate: DateTime(2026, 12, 14),
          employmentEndDate: DateTime(2026, 12, 19),
          todayIstKey: '2026-12-31',
        ),
      );

      expect(res.totalWorkingDays, 6);
      expect(res.fullDays, 6);
      expect(res.absentDays, 0);
      expect(res.finalSalary, 18000.00);
      expect(res.isReconciled, isTrue);
    });

    test('12. supports different working schedules (Mon-Fri with Sat/Sun off)', () {
      // Dec 2026 has 4 Sundays (6,13,20,27) and 4 Saturdays (5,12,19,26) => 23 weekdays.
      final res = SalaryCalculator.calculate(
        SalaryCalculationInput(
          employeeUid: 'uid-1',
          employeeId: 'DD01',
          year: 2026,
          month: 12,
          monthlySalary: 23000,
          attendanceRecords: const [],
          leaveRequests: const [],
          adminLeaves: const [],
          weeklyOffWeekdays: const {DateTime.saturday, DateTime.sunday},
          todayIstKey: '2026-12-31',
        ),
      );

      expect(res.weeklyOffDays, 8);
      expect(res.totalWorkingDays, 23);
      expect(res.perDaySalary, 1000.00);
      expect(res.isReconciled, isTrue);
    });

    test('13. Forgot Checkout flags review, is NOT auto-absent, blocks finalize until resolved', () {
      final forgot = _att(
        '2026-12-18',
        'Forgot Checkout',
        checkInTime: DateTime.utc(2026, 12, 18, 5, 0),
        checkOutTime: null,
        isAutoCheckout: true,
        checkoutType: 'auto_checkout',
      );
      final records = <AttendanceRecord>[forgot];
      for (var d = 1; d <= 31; d++) {
        final dt = DateTime(2026, 12, d);
        if (dt.weekday == DateTime.sunday || d == 18) continue;
        records.add(_att(SalaryCalculator.formatDateKey(dt), 'FULL DAY'));
      }

      final unresolved = SalaryCalculator.calculate(
        SalaryCalculationInput(
          employeeUid: 'uid-1',
          employeeId: 'DD01',
          year: 2026,
          month: 12,
          monthlySalary: 27000,
          attendanceRecords: records,
          leaveRequests: const [],
          adminLeaves: const [],
          todayIstKey: '2026-12-31',
        ),
      );

      expect(unresolved.unresolvedForgotCheckoutDays, 1);
      expect(unresolved.unresolvedForgotCheckoutDates, ['2026-12-18']);
      expect(unresolved.absentDays, 0); // NOT silently marked absent!
      expect(unresolved.hasUnresolvedForgotCheckouts, isTrue);
      expect(unresolved.canFinalize, isFalse);
      expect(unresolved.isReconciled, isTrue);

      // Now admin explicitly resolves Dec 18 as Half Day.
      final resolved = SalaryCalculator.calculate(
        SalaryCalculationInput(
          employeeUid: 'uid-1',
          employeeId: 'DD01',
          year: 2026,
          month: 12,
          monthlySalary: 27000,
          attendanceRecords: records,
          leaveRequests: const [],
          adminLeaves: const [],
          todayIstKey: '2026-12-31',
          forgotCheckoutResolutions: const {
            '2026-12-18': SalaryDayResolution.halfDay,
          },
        ),
      );

      expect(resolved.unresolvedForgotCheckoutDays, 0);
      expect(resolved.halfDays, 1);
      expect(resolved.payableDayEquivalents, 26.5);
      expect(resolved.finalSalary, 26500.00);
      expect(resolved.totalDeductions, 500.00);
      expect(resolved.canFinalize, isTrue);
      expect(resolved.isReconciled, isTrue);
      // Underlying attendance record remains untouched!
      expect(forgot.checkOutTime, isNull);
    });

    test('14. zero working days is handled safely without division by zero', () {
      final res = SalaryCalculator.calculate(
        SalaryCalculationInput(
          employeeUid: 'uid-1',
          employeeId: 'DD01',
          year: 2026,
          month: 12,
          monthlySalary: 30000,
          attendanceRecords: const [],
          leaveRequests: const [],
          adminLeaves: const [],
          joiningDate: DateTime(2027, 1, 1), // joined next month
          todayIstKey: '2026-12-31',
        ),
      );

      expect(res.totalWorkingDays, 0);
      expect(res.perDaySalary, 0.0);
      expect(res.finalSalary, 0.0);
      expect(res.totalDeductions, 0.0);
      expect(res.hasZeroWorkingDays, isTrue);
      expect(res.isReconciled, isTrue);
    });

    test('15. decimal-safe rounding prevents floating-point drift (10000 / 26)', () {
      final holiday = _adminLeave('h1', 'Public Holiday', ['2026-12-25']);
      final fullRecords = <AttendanceRecord>[];
      for (var d = 1; d <= 31; d++) {
        final dt = DateTime(2026, 12, d);
        if (dt.weekday == DateTime.sunday || d == 25) continue;
        fullRecords.add(_att(SalaryCalculator.formatDateKey(dt), 'FULL DAY'));
      }

      // Full attendance => EXACTLY 10000.00 (NOT 26 * 384.62 = 10000.12!)
      final perfect = SalaryCalculator.calculate(
        SalaryCalculationInput(
          employeeUid: 'uid-1',
          employeeId: 'DD01',
          year: 2026,
          month: 12,
          monthlySalary: 10000,
          attendanceRecords: fullRecords,
          leaveRequests: const [],
          adminLeaves: [holiday],
          todayIstKey: '2026-12-31',
        ),
      );
      expect(perfect.perDaySalary, 384.62);
      expect(perfect.finalSalary, 10000.00);
      expect(perfect.totalDeductions, 0.00);
      expect(perfect.isReconciled, isTrue);

      // 25 full + 1 half => 10000 * 51 / 52 = 9807.69, deduction = 192.31
      final partialRecords = List<AttendanceRecord>.from(fullRecords);
      partialRecords[0] = _att(partialRecords[0].dateKey, 'HALF DAY');
      final partial = SalaryCalculator.calculate(
        SalaryCalculationInput(
          employeeUid: 'uid-1',
          employeeId: 'DD01',
          year: 2026,
          month: 12,
          monthlySalary: 10000,
          attendanceRecords: partialRecords,
          leaveRequests: const [],
          adminLeaves: [holiday],
          todayIstKey: '2026-12-31',
        ),
      );
      expect(partial.finalSalary, 9807.69);
      expect(partial.totalDeductions, 192.31);
      expect(partial.finalSalaryPaise + partial.totalDeductionsPaise, 1000000);
      expect(partial.isReconciled, isTrue);
    });

    test('isolates attendance/leaves by employee and parses flexible joining dates', () {
      expect(SalaryCalculator.parseFlexibleDate('14/12/2026'), DateTime(2026, 12, 14));
      expect(SalaryCalculator.parseFlexibleDate('2026-12-14'), DateTime(2026, 12, 14));
      expect(SalaryCalculator.parseFlexibleDate('N/A'), isNull);

      final res = SalaryCalculator.calculate(
        SalaryCalculationInput(
          employeeUid: 'uid-1',
          employeeId: 'DD01',
          year: 2026,
          month: 12,
          monthlySalary: 27000,
          attendanceRecords: [
            _att('2026-12-01', 'FULL DAY', uid: 'uid-2', empId: 'DD02'),
          ],
          leaveRequests: [
            _leave('l-other', ['2026-12-02'], 'Approved', uid: 'uid-2', empId: 'DD02'),
          ],
          adminLeaves: const [],
          todayIstKey: '2026-12-31',
        ),
      );
      expect(res.fullDays, 0);
      expect(res.approvedUnpaidLeaveDays, 0);
    });

    test('16a. current-month future dates are excluded from ALL counts, leaves, and salary totals', () {
      // Suppose today is Dec 10, 2026 (Dec 6 is Sunday => Dec 1..10 has 9 working days).
      // Plant stray future attendance, approved leave, pending leave, Sunday (Dec 13), and holiday (Dec 25).
      final records = <AttendanceRecord>[
        for (var d = 1; d <= 10; d++)
          if (DateTime(2026, 12, d).weekday != DateTime.sunday)
            _att('2026-12-${d.toString().padLeft(2, '0')}', 'FULL DAY'),
        // Future stray attendance record MUST be excluded.
        _att('2026-12-15', 'FULL DAY'),
        _att('2026-12-16', 'HALF DAY'),
        _att('2026-12-17', 'Absent'),
      ];
      final leaves = [
        _leave('l-future-approved', ['2026-12-18', '2026-12-19'], 'Approved'),
        _leave('l-future-pending', ['2026-12-21'], 'Pending'),
      ];
      final holiday = _adminLeave('h-future', 'Public Holiday', ['2026-12-25']);

      final res = SalaryCalculator.calculate(
        SalaryCalculationInput(
          employeeUid: 'uid-1',
          employeeId: 'DD01',
          year: 2026,
          month: 12,
          monthlySalary: 18000,
          attendanceRecords: records,
          leaveRequests: leaves,
          adminLeaves: [holiday],
          todayIstKey: '2026-12-10',
        ),
      );

      expect(res.totalWorkingDays, 9);
      expect(res.weeklyOffDays, 1); // Only Dec 6 Sunday (Dec 13,20,27 excluded)
      expect(res.holidayDays, 0); // Dec 25 holiday is future => excluded
      expect(res.excludedFutureDays, 21); // Dec 11..31
      expect(res.upcomingWorkingDays, 0);
      expect(res.fullDays, 9);
      expect(res.halfDays, 0);
      expect(res.absentDays, 0);
      expect(res.approvedUnpaidLeaveDays, 0);
      expect(res.pendingLeaveDays, 0);
      expect(res.payableDayEquivalents, 9.0);
      expect(res.perDaySalary, 2000.00);
      expect(res.finalSalary, 18000.00);
      expect(res.totalDeductions, 0.00);
      expect(res.isReconciled, isTrue);
    });

    test('16b. dynamically updates as today advances and handles month-end & joining-date boundaries', () {
      // Employee joins Dec 15, 2026. Dec 20 is Sunday.
      // As of Dec 18: eligible Dec 15..18 (4 working days).
      // As of Dec 21: eligible Dec 15..19 & Dec 21 (5 working days; Dec 20 Sunday excluded).
      final records = [
        _att('2026-12-15', 'FULL DAY'),
        _att('2026-12-16', 'FULL DAY'),
        _att('2026-12-17', 'FULL DAY'),
        _att('2026-12-18', 'FULL DAY'),
        _att('2026-12-19', 'FULL DAY'),
      ];

      final asOfDec18 = SalaryCalculator.calculate(
        SalaryCalculationInput(
          employeeUid: 'uid-1',
          employeeId: 'DD01',
          year: 2026,
          month: 12,
          monthlySalary: 20000,
          attendanceRecords: records,
          leaveRequests: const [],
          adminLeaves: const [],
          joiningDate: DateTime(2026, 12, 15),
          todayIstKey: '2026-12-18',
        ),
      );
      expect(asOfDec18.totalWorkingDays, 4);
      expect(asOfDec18.excludedFutureDays, 13); // Dec 19..31
      expect(asOfDec18.fullDays, 4);
      expect(asOfDec18.absentDays, 0);
      expect(asOfDec18.finalSalary, 20000.00);
      expect(asOfDec18.isReconciled, isTrue);

      final asOfDec21 = SalaryCalculator.calculate(
        SalaryCalculationInput(
          employeeUid: 'uid-1',
          employeeId: 'DD01',
          year: 2026,
          month: 12,
          monthlySalary: 20000,
          attendanceRecords: records,
          leaveRequests: const [],
          adminLeaves: const [],
          joiningDate: DateTime(2026, 12, 15),
          todayIstKey: '2026-12-21',
        ),
      );
      expect(asOfDec21.totalWorkingDays, 6); // Dec 15,16,17,18,19,21
      expect(asOfDec21.weeklyOffDays, 1); // Dec 20
      expect(asOfDec21.excludedFutureDays, 10); // Dec 22..31
      expect(asOfDec21.fullDays, 5);
      expect(asOfDec21.absentDays, 1); // Dec 21
      expect(asOfDec21.isReconciled, isTrue);

      // Month-end boundary: as of Dec 31, zero future dates excluded.
      final asOfDec31 = SalaryCalculator.calculate(
        SalaryCalculationInput(
          employeeUid: 'uid-1',
          employeeId: 'DD01',
          year: 2026,
          month: 12,
          monthlySalary: 20000,
          attendanceRecords: records,
          leaveRequests: const [],
          adminLeaves: const [],
          joiningDate: DateTime(2026, 12, 15),
          todayIstKey: '2026-12-31',
        ),
      );
      expect(asOfDec31.excludedFutureDays, 0);
      expect(asOfDec31.totalWorkingDays, 15); // Dec 15..31 minus 2 Sundays (20,27)
    });

    test('16c. previous completed month calculates fully; completely future month yields zero safely', () {
      // Nov 2026 (30 days; Sundays 1,8,15,22,29 => 5 Sundays => 25 working days).
      final novRecords = [
        for (var d = 1; d <= 30; d++)
          if (DateTime(2026, 11, d).weekday != DateTime.sunday)
            _att('2026-11-${d.toString().padLeft(2, '0')}', 'FULL DAY'),
      ];
      final novRes = SalaryCalculator.calculate(
        SalaryCalculationInput(
          employeeUid: 'uid-1',
          employeeId: 'DD01',
          year: 2026,
          month: 11,
          monthlySalary: 25000,
          attendanceRecords: novRecords,
          leaveRequests: const [],
          adminLeaves: const [],
          todayIstKey: '2026-12-26',
        ),
      );
      expect(novRes.excludedFutureDays, 0);
      expect(novRes.totalWorkingDays, 25);
      expect(novRes.fullDays, 25);
      expect(novRes.finalSalary, 25000.00);
      expect(novRes.isReconciled, isTrue);

      // Jan 2027 (entirely in future relative to Dec 26, 2026).
      final janFuture = SalaryCalculator.calculate(
        SalaryCalculationInput(
          employeeUid: 'uid-1',
          employeeId: 'DD01',
          year: 2027,
          month: 1,
          monthlySalary: 30000,
          attendanceRecords: const [],
          leaveRequests: const [],
          adminLeaves: const [],
          todayIstKey: '2026-12-26',
        ),
      );
      expect(janFuture.totalWorkingDays, 0);
      expect(janFuture.absentDays, 0);
      expect(janFuture.excludedFutureDays, 31);
      expect(janFuture.finalSalary, 0.00);
      expect(janFuture.totalDeductions, 0.00);
      expect(janFuture.isReconciled, isTrue);
    });
  });
}
