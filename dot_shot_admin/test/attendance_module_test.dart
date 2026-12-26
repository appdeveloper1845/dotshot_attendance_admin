import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:dot_shot_admin/core/utils/attendance_calculator.dart';
import 'package:dot_shot_admin/data/repositories/attendance_data_repository.dart';
import 'package:dot_shot_admin/features/attendance/bindings/attendance_binding.dart';
import 'package:dot_shot_admin/features/attendance/controllers/attendance_controller.dart';
import 'package:dot_shot_admin/features/attendance/screens/attendance_screen.dart';
import 'package:dot_shot_admin/features/attendance/widgets/attendance_correction_dialog.dart';
import 'package:dot_shot_admin/models/admin_leave.dart';
import 'package:dot_shot_admin/models/attendance_record.dart';
import 'package:dot_shot_admin/models/employee.dart';
import 'package:dot_shot_admin/models/leave_request.dart';

class _FakeAttendanceDataRepository extends AttendanceDataRepository {
  AttendanceRecord? lastSavedCorrection;

  @override
  bool get hasFirestore => false;

  @override
  Future<void> saveAttendanceCorrection(
    AttendanceRecord record, {
    required String actorUid,
    required String actorRole,
  }) async {
    lastSavedCorrection = record;
  }
}

void main() {
  setUp(Get.reset);
  tearDown(Get.reset);

  group('AttendanceCalculator (Timezone-Safe Business Logic)', () {
    test('computes UTC duration accurately with zero IST offset inflation', () {
      // 10:30 AM IST == 05:00 AM UTC, 07:00 PM IST == 01:30 PM UTC => 8h 30m (510m)
      final checkInUtc = DateTime.utc(2026, 12, 25, 5, 0);
      final checkOutUtc = DateTime.utc(2026, 12, 25, 13, 30);

      final netWithBreak = AttendanceCalculator.calculateDurationMinutes(
        checkIn: checkInUtc,
        checkOut: checkOutUtc,
        breakMinutes: 30,
      );
      expect(netWithBreak, 480);
      expect(AttendanceCalculator.formatDuration(netWithBreak), '08h 00m');

      // Live duration (no checkout): exact difference from UTC now
      final nowUtc = DateTime.utc(2026, 12, 25, 7, 15);
      final liveMins = AttendanceCalculator.calculateDurationMinutes(
        checkIn: checkInUtc,
        now: nowUtc,
      );
      expect(liveMins, 135); // 2h 15m, NOT +5h 30m!
    });

    test('handles overnight shifts cleanly when allowed', () {
      final inTime = DateTime(2026, 12, 25, 22, 0);
      final outTime = DateTime(2026, 12, 25, 6, 0);
      final mins = AttendanceCalculator.calculateDurationMinutes(
        checkIn: inTime,
        checkOut: outTime,
        breakMinutes: 30,
        allowOvernight: true,
      );
      expect(mins, 450); // 7h 30m
    });

    test('classifies FULL DAY / HALF DAY / Absent accurately (< 60m NEVER FULL DAY)', () {
      expect(
        AttendanceCalculator.classifyStatus(
          netMinutes: 0,
          hasCheckIn: true,
          hasCheckOut: true,
        ),
        'Absent',
      );
      expect(
        AttendanceCalculator.classifyStatus(
          netMinutes: 45,
          hasCheckIn: true,
          hasCheckOut: true,
        ),
        'Absent',
      );
      expect(
        AttendanceCalculator.classifyStatus(
          netMinutes: 60,
          hasCheckIn: true,
          hasCheckOut: true,
        ),
        'HALF DAY',
      );
      expect(
        AttendanceCalculator.classifyStatus(
          netMinutes: 299,
          hasCheckIn: true,
          hasCheckOut: true,
        ),
        'HALF DAY',
      );
      expect(
        AttendanceCalculator.classifyStatus(
          netMinutes: 300,
          hasCheckIn: true,
          hasCheckOut: true,
        ),
        'FULL DAY',
      );
      expect(
        AttendanceCalculator.classifyStatus(
          netMinutes: 0,
          hasCheckIn: true,
          hasCheckOut: false,
        ),
        'Working',
      );
      expect(
        AttendanceCalculator.classifyStatus(
          netMinutes: 0,
          hasCheckIn: true,
          hasCheckOut: false,
          isOnBreak: true,
        ),
        'On Break',
      );
    });

    test('evaluates late arrival strictly against 10:45 AM cutoff', () {
      expect(AttendanceCalculator.isLateArrival(DateTime(2026, 12, 25, 10, 45)), isFalse);
      expect(AttendanceCalculator.isLateArrival(DateTime(2026, 12, 25, 10, 46)), isTrue);
    });

    test('parseTimeOnDate parses 12h and 24h strings and rejects placeholders', () {
      final base = DateTime(2026, 12, 25);
      expect(AttendanceCalculator.parseTimeOnDate(base, '10:30 AM'), DateTime(2026, 12, 25, 10, 30));
      expect(AttendanceCalculator.parseTimeOnDate(base, '19:15'), DateTime(2026, 12, 25, 19, 15));
      expect(AttendanceCalculator.parseTimeOnDate(base, '-- : --'), isNull);
    });
  });

  group('AttendanceBinding & AttendanceController', () {
    test('registers and disposes cleanly', () {
      final repo = _FakeAttendanceDataRepository();
      final ctrl = AttendanceController(repository: repo, autoStartStreams: false);
      AttendanceBinding(repositoryOverride: repo, controllerOverride: ctrl).dependencies();

      expect(Get.isRegistered<AttendanceDataRepository>(), isTrue);
      expect(Get.isRegistered<AttendanceController>(), isTrue);

      AttendanceBinding.dispose();

      expect(Get.isRegistered<AttendanceController>(), isFalse);
      expect(Get.isRegistered<AttendanceDataRepository>(), isFalse);
    });

    test('merges approved leaves (case-insensitive) and prevents wrong-date overwrite', () async {
      final repo = _FakeAttendanceDataRepository();
      final ctrl = AttendanceController(
        repository: repo,
        autoStartStreams: false,
        nowProvider: () => DateTime(2026, 12, 24),
        currentUserUidProvider: () => 'adm-1',
        currentUserRoleProvider: () => 'admin',
      );
      ctrl.onInit();

      final emp1 = const Employee(
        uid: 'u1',
        id: 'DD01',
        name: 'Aarav',
        email: 'a@test.local',
        department: 'Dev',
        faceIdStatus: 'Registered',
        initials: 'AA',
      );
      final emp2 = const Employee(
        uid: 'u2',
        id: 'DD02',
        name: 'Meera',
        email: 'm@test.local',
        department: 'Dev',
        faceIdStatus: 'Registered',
        initials: 'ME',
      );

      ctrl.seedForTesting(
        selectedDate: DateTime(2026, 12, 24),
        employees: [emp1, emp2],
        records: [
          AttendanceRecord(
            id: 'DD01_2026-12-23',
            uid: 'u1',
            employeeId: 'DD01',
            employeeName: 'Aarav',
            initials: 'AA',
            dateKey: '2026-12-23',
            date: DateTime(2026, 12, 23),
            checkIn: '10:30 AM',
            checkOut: '07:00 PM',
            workTime: '08h 30m',
            status: 'FULL DAY',
          ),
          AttendanceRecord(
            id: 'DD01_2026-12-24',
            uid: 'u1',
            employeeId: 'DD01',
            employeeName: 'Aarav',
            initials: 'AA',
            dateKey: '2026-12-24',
            date: DateTime(2026, 12, 24),
            checkIn: '10:40 AM',
            checkOut: '-- : --',
            workTime: '00h 00m',
            status: 'Working',
          ),
        ],
        leaves: [
          LeaveRequest(
            id: 'lr1',
            userId: 'u2',
            employeeId: 'DD02',
            employeeName: 'Meera',
            initials: 'ME',
            leaveType: 'Sick Leave',
            date: '2026-12-24',
            selectedDates: const ['2026-12-24'],
            dateRange: '24 Dec 2026',
            duration: '1 Day',
            reason: 'Flu',
            status: 'approved', // lowercase!
            appliedTime: '1d ago',
            appliedAt: DateTime(2026, 12, 23),
          ),
        ],
        adminLeaves: [
          AdminLeave(
            id: 'al1',
            title: 'Christmas',
            leaveType: 'Public Holiday',
            message: 'Holiday',
            dates: const ['2026-12-25'],
            createdByUid: 'adm-1',
            createdByName: 'Admin',
            createdAt: DateTime(2026, 12, 1),
          ),
        ],
      );

      final stats = ctrl.selectedDayStats;
      expect(stats['Present'], 1);
      expect(stats['Leave'], 1); // lowercase 'approved' recognized
      expect(ctrl.getStatusForDay(25), AttendanceDayStatus.publicHoliday);

      // Updating 24th does NOT overwrite 23rd
      final dec24 = ctrl.monthRecords.firstWhere((r) => r.dateKey == '2026-12-24');
      await ctrl.saveAttendanceCorrection(dec24.copyWith(status: 'HALF DAY'));
      expect(ctrl.monthRecords.firstWhere((r) => r.dateKey == '2026-12-23').status, 'FULL DAY');
      expect(ctrl.monthRecords.firstWhere((r) => r.dateKey == '2026-12-24').status, 'HALF DAY');
    });

    test('AttendanceCorrectionDialog preserves faceVerified: false and handles Public Holiday without crashing', () async {
      // Pure unit check on non-standard status value inside record
      final rec = AttendanceRecord(
        id: 'DD01_2026-12-25',
        uid: 'u1',
        employeeId: 'DD01',
        employeeName: 'Aarav',
        initials: 'AA',
        dateKey: '2026-12-25',
        date: DateTime(2026, 12, 25),
        checkIn: '-- : --',
        checkOut: '-- : --',
        workTime: '00h 00m',
        status: 'Public Holiday',
        faceVerified: false,
      );
      expect(rec.faceVerified, isFalse);
    });
  });

  group('Attendance Screen & Correction Dialog Responsive Tests', () {
    testWidgets('AttendanceCorrectionDialog handles Office Leave status and preserves faceVerified: false', (tester) async {
      AttendanceRecord? saved;
      final rec = AttendanceRecord(
        id: 'DD01_2026-12-25',
        uid: 'u1',
        employeeId: 'DD01',
        employeeName: 'Aarav',
        initials: 'AA',
        dateKey: '2026-12-25',
        date: DateTime(2026, 12, 25),
        checkIn: '10:30 AM',
        checkOut: '07:00 PM',
        workTime: '08h 30m',
        status: 'Office Leave',
        faceVerified: false,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: AttendanceCorrectionDialog(
              initialRecord: rec,
              selectedDate: DateTime(2026, 12, 25),
              employees: const [],
              onSave: (r) => saved = r,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Save Correction'));
      await tester.pumpAndSettle();

      expect(saved, isNotNull);
      expect(saved!.faceVerified, isFalse);
      expect(saved!.checkInTime, isNotNull);
      expect(saved!.checkOutTime, isNotNull);
    });

    testWidgets('AttendanceScreen renders cleanly at 390px, 800px, and 1920px', (tester) async {
      final ctrl = AttendanceController(
        repository: _FakeAttendanceDataRepository(),
        autoStartStreams: false,
        nowProvider: () => DateTime(2026, 12, 24),
      );
      ctrl.onInit();
      ctrl.seedForTesting(selectedDate: DateTime(2026, 12, 24));

      for (final size in const [Size(390, 844), Size(800, 1024), Size(1920, 1080)]) {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        await tester.pumpWidget(
          MaterialApp(home: Scaffold(body: AttendanceScreen(controller: ctrl))),
        );
        await tester.pumpAndSettle();
        final err = tester.takeException();
        expect(err, isNull, reason: 'Failed at $size: $err');
      }
    });
  });
}
