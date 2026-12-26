import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:dot_shot_admin/data/repositories/attendance_data_repository.dart';
import 'package:dot_shot_admin/features/attendance/controllers/attendance_controller.dart';
import 'package:dot_shot_admin/features/attendance/widgets/attendance_calendar.dart';
import 'package:dot_shot_admin/features/attendance/widgets/attendance_detail_card.dart';
import 'package:dot_shot_admin/models/admin_leave.dart';
import 'package:dot_shot_admin/models/attendance_record.dart';
import 'package:dot_shot_admin/models/employee.dart';

class _FakeAttendanceRepo extends AttendanceDataRepository {
  @override
  bool get hasFirestore => false;
}

const _empA = Employee(
  uid: 'uid-aarav',
  id: 'DD01',
  name: 'Aarav Sharma',
  email: 'aarav@dotshot.in',
  phoneNumber: '9999999901',
  department: 'Engineering',
  faceIdStatus: 'Registered',
  status: 'Active',
  initials: 'AS',
);

const _empB = Employee(
  uid: 'uid-meera',
  id: 'DD02',
  name: 'Meera Nair',
  email: 'meera@dotshot.in',
  phoneNumber: '9999999902',
  department: 'Design',
  faceIdStatus: 'Registered',
  status: 'Active',
  initials: 'MN',
);

void main() {
  setUp(Get.reset);
  tearDown(Get.reset);

  AttendanceController createController({DateTime? nowIst}) {
    final ref = nowIst ?? DateTime(2026, 12, 26, 12, 0);
    final ctrl = AttendanceController(
      repository: _FakeAttendanceRepo(),
      nowProvider: () => ref,
      autoStartStreams: false,
    );
    ctrl.onInit();
    return ctrl;
  }

  group('Forgot Checkout Calendar & Model Regression Tests', () {
    test('normal check-in and check-out maps to present (not forgot checkout)', () {
      final ctrl = createController();
      ctrl.seedForTesting(
        employees: const [_empA],
        selectedDate: DateTime(2026, 12, 16),
        records: [
          AttendanceRecord(
            id: 'DD01_2026-12-16',
            uid: 'uid-aarav',
            employeeId: 'DD01',
            employeeName: 'Aarav Sharma',
            initials: 'AS',
            dateKey: '2026-12-16',
            date: DateTime(2026, 12, 16),
            checkInTime: DateTime.utc(2026, 12, 16, 4, 50),
            checkOutTime: DateTime.utc(2026, 12, 16, 13, 30),
            checkIn: '10:20 AM',
            checkOut: '07:00 PM',
            workTime: '08h 40m',
            status: 'FULL DAY',
          ),
        ],
      );
      ctrl.selectEmployeeId('uid-aarav');

      expect(ctrl.getStatusForDay(16), AttendanceDayStatus.present);
      expect(ctrl.monthRecords.single.isForgotCheckout, isFalse);
    });

    test('explicit Forgot Checkout & auto_checkout records map to forgotCheckout (never absent)', () {
      final ctrl = createController();
      final explicitForgot = AttendanceRecord(
        id: 'DD01_2026-12-18',
        uid: 'uid-aarav',
        employeeId: 'DD01',
        employeeName: 'Aarav Sharma',
        initials: 'AS',
        dateKey: '2026-12-18',
        date: DateTime(2026, 12, 18),
        checkInTime: DateTime.utc(2026, 12, 18, 5, 0),
        checkOutTime: DateTime.utc(2026, 12, 18, 16, 30),
        checkIn: '10:30 AM',
        checkOut: '10:00 PM',
        workTime: '11h 30m',
        status: 'Forgot Checkout',
        isAutoCheckout: true,
        checkoutType: 'auto_checkout',
      );
      ctrl.seedForTesting(
        employees: const [_empA],
        selectedDate: DateTime(2026, 12, 18),
        records: [explicitForgot],
      );
      ctrl.selectEmployeeId('uid-aarav');

      expect(explicitForgot.isForgotCheckout, isTrue);
      expect(explicitForgot.isPresent, isFalse);
      expect(explicitForgot.isAbsent, isFalse);
      expect(explicitForgot.isHalfDay, isFalse);
      expect(ctrl.getStatusForDay(18), AttendanceDayStatus.forgotCheckout);
      expect(ctrl.selectedEmployeeRecord?.status, 'Forgot Checkout');
      expect(ctrl.selectedDayStats['forgotCheckout'], 1);
    });

    test('check-in with null checkout on a past IST day shows forgotCheckout; on today remains present/working', () {
      final ctrl = createController(nowIst: DateTime(2026, 12, 26, 12, 0));
      final pastMissing = AttendanceRecord(
        id: 'DD01_2026-12-22',
        uid: 'uid-aarav',
        employeeId: 'DD01',
        employeeName: 'Aarav Sharma',
        initials: 'AS',
        dateKey: '2026-12-22',
        date: DateTime(2026, 12, 22),
        checkInTime: DateTime.utc(2026, 12, 22, 5, 0),
        checkOutTime: null,
        checkIn: '10:30 AM',
        checkOut: '-- : --',
        workTime: '00h 00m',
        status: 'Working',
      );
      final todayOpen = AttendanceRecord(
        id: 'DD01_2026-12-26',
        uid: 'uid-aarav',
        employeeId: 'DD01',
        employeeName: 'Aarav Sharma',
        initials: 'AS',
        dateKey: '2026-12-26',
        date: DateTime(2026, 12, 26),
        checkInTime: DateTime.utc(2026, 12, 26, 5, 0),
        checkOutTime: null,
        checkIn: '10:30 AM',
        checkOut: '-- : --',
        workTime: '00h 00m',
        status: 'Working',
      );

      ctrl.seedForTesting(
        employees: const [_empA],
        selectedDate: DateTime(2026, 12, 22),
        records: [pastMissing, todayOpen],
      );
      ctrl.selectEmployeeId('uid-aarav');

      expect(ctrl.getStatusForDay(22), AttendanceDayStatus.forgotCheckout);
      expect(ctrl.getStatusForDay(26), AttendanceDayStatus.present);
      // Must NOT invent a checkout time on the stored record!
      expect(pastMissing.checkOutTime, isNull);
    });

    test('employee-specific calendar filtering matches UID/employeeId and isolates multiple employees', () {
      final ctrl = createController();
      // Aarav doc omits uid (only employeeId 'DD01') — must still match when selected by uid-aarav!
      final aaravForgot = AttendanceRecord(
        id: 'DD01_2026-12-21',
        uid: null,
        employeeId: 'DD01',
        employeeName: 'Aarav Sharma',
        initials: 'AS',
        dateKey: '2026-12-21',
        date: DateTime(2026, 12, 21),
        checkInTime: DateTime.utc(2026, 12, 21, 5, 0),
        checkOutTime: null,
        checkIn: '10:30 AM',
        checkOut: '-- : --',
        workTime: '00h 00m',
        status: 'Forgot Checkout',
        isAutoCheckout: true,
        checkoutType: 'auto_checkout',
      );
      final meeraFull = AttendanceRecord(
        id: 'DD02_2026-12-21',
        uid: 'uid-meera',
        employeeId: 'DD02',
        employeeName: 'Meera Nair',
        initials: 'MN',
        dateKey: '2026-12-21',
        date: DateTime(2026, 12, 21),
        checkInTime: DateTime.utc(2026, 12, 21, 4, 50),
        checkOutTime: DateTime.utc(2026, 12, 21, 13, 30),
        checkIn: '10:20 AM',
        checkOut: '07:00 PM',
        workTime: '08h 40m',
        status: 'FULL DAY',
      );

      ctrl.seedForTesting(
        employees: const [_empA, _empB],
        selectedDate: DateTime(2026, 12, 21),
        records: [aaravForgot, meeraFull],
      );

      ctrl.selectEmployeeId('uid-aarav');
      expect(ctrl.getStatusForDay(21), AttendanceDayStatus.forgotCheckout);
      expect(ctrl.selectedEmployeeRecord?.employeeId, 'DD01');

      ctrl.selectEmployeeId('uid-meera');
      expect(ctrl.getStatusForDay(21), AttendanceDayStatus.present);
      expect(ctrl.selectedEmployeeRecord?.employeeId, 'DD02');
    });

    test('handles UTC-to-IST date boundary and preserves Half Day / Leave / Week Off / Absent', () {
      final ctrl = createController(nowIst: DateTime(2026, 12, 26, 12, 0));
      // 2026-12-22 18:30:00Z == 2026-12-23 00:00:00 IST
      final istMidnightForgot = AttendanceRecord(
        id: 'DD01_2026-12-23',
        uid: 'uid-aarav',
        employeeId: 'DD01',
        employeeName: 'Aarav Sharma',
        initials: 'AS',
        dateKey: '2026-12-23',
        date: DateTime(2026, 12, 23),
        checkInTime: DateTime.utc(2026, 12, 22, 18, 30),
        checkOutTime: null,
        checkIn: '12:00 AM',
        checkOut: '-- : --',
        workTime: '00h 00m',
        status: 'Forgot Checkout',
      );
      final halfDay = AttendanceRecord(
        id: 'DD01_2026-12-24',
        uid: 'uid-aarav',
        employeeId: 'DD01',
        employeeName: 'Aarav Sharma',
        initials: 'AS',
        dateKey: '2026-12-24',
        date: DateTime(2026, 12, 24),
        checkIn: '11:00 AM',
        checkOut: '03:00 PM',
        workTime: '04h 00m',
        status: 'HALF DAY',
      );
      final holiday = AdminLeave(
        id: 'h1',
        title: 'Christmas',
        leaveType: 'Public Holiday',
        message: 'Holiday',
        dates: const ['2026-12-25'],
        createdByUid: 'adm',
        createdByName: 'Admin',
        createdAt: DateTime(2026, 12, 1),
        updatedAt: DateTime(2026, 12, 1),
      );

      ctrl.seedForTesting(
        employees: const [_empA],
        selectedDate: DateTime(2026, 12, 23),
        records: [istMidnightForgot, halfDay],
        adminLeaves: [holiday],
      );
      ctrl.selectEmployeeId('uid-aarav');

      expect(ctrl.getStatusForDay(23), AttendanceDayStatus.forgotCheckout);
      expect(ctrl.getStatusForDay(24), AttendanceDayStatus.halfDay);
      expect(ctrl.getStatusForDay(25), AttendanceDayStatus.publicHoliday);
      // 2026-12-20 is Sunday
      expect(ctrl.getStatusForDay(20), AttendanceDayStatus.weekOff);
      // 2026-12-19 has no record (Saturday, past date)
      expect(ctrl.getStatusForDay(19), AttendanceDayStatus.absent);
      // 2026-12-29 is Tuesday AFTER today (2026-12-26) => future (NOT absent!)
      expect(ctrl.getStatusForDay(29), AttendanceDayStatus.future);
      ctrl.selectDate(DateTime(2026, 12, 29));
      expect(ctrl.selectedEmployeeRecord?.status, 'Upcoming');
      expect(ctrl.selectedDayStats['absent'], 0);
    });

    testWidgets('AttendanceCalendar renders Forgot Checkout indicator & legend; AttendanceDetailCard displays callout',
        (tester) async {
      tester.view.physicalSize = const Size(1200, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final ctrl = createController(nowIst: DateTime(2026, 12, 26, 12, 0));
      final rec = AttendanceRecord(
        id: 'DD01_2026-12-18',
        uid: 'uid-aarav',
        employeeId: 'DD01',
        employeeName: 'Aarav Sharma',
        initials: 'AS',
        dateKey: '2026-12-18',
        date: DateTime(2026, 12, 18),
        checkInTime: DateTime.utc(2026, 12, 18, 5, 0),
        checkOutTime: null,
        checkIn: '10:30 AM',
        checkOut: '-- : --',
        workTime: '00h 00m',
        status: 'Forgot Checkout',
        isAutoCheckout: false,
      );
      ctrl.seedForTesting(
        employees: const [_empA],
        selectedDate: DateTime(2026, 12, 18),
        records: [rec],
      );
      ctrl.selectEmployeeId('uid-aarav');

      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData.dark(),
          home: Scaffold(
            body: SingleChildScrollView(
              child: Column(
                children: [
                  AttendanceCalendar(
                    selectedDate: DateTime(2026, 12, 18),
                    onDateSelected: (_) {},
                    repository: ctrl,
                  ),
                  AttendanceDetailCard(
                    record: rec,
                    selectedDate: DateTime(2026, 12, 18),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Legend & amber indicator dot on day 18
      expect(find.text('Forgot Checkout'), findsWidgets);
      expect(find.byKey(const Key('forgot_checkout_dot_18')), findsOneWidget);
      // Detail callout warns admin without inventing a checkout time
      expect(
        find.textContaining('Missing check-out detected'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });
  });
}
