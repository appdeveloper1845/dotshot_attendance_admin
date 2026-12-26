import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:dot_shot_admin/app/theme/app_colors.dart';
import 'package:dot_shot_admin/app/theme/app_theme.dart';
import 'package:dot_shot_admin/data/repositories/attendance_data_repository.dart';
import 'package:dot_shot_admin/data/repositories/salary_data_repository.dart';
import 'package:dot_shot_admin/features/attendance/controllers/attendance_controller.dart';
import 'package:dot_shot_admin/features/attendance/controllers/salary_controller.dart';
import 'package:dot_shot_admin/features/attendance/models/salary_calculation.dart';
import 'package:dot_shot_admin/features/attendance/models/salary_record.dart';
import 'package:dot_shot_admin/features/attendance/widgets/monthly_salary_widget.dart';
import 'package:dot_shot_admin/models/attendance_record.dart';
import 'package:dot_shot_admin/models/employee.dart';

class _FakeAttendanceRepo extends AttendanceDataRepository {
  @override
  bool get hasFirestore => false;
}

class _FakeSalaryRepo extends SalaryDataRepository {
  SalaryRecord? saved;

  @override
  bool get hasFirestore => false;

  @override
  String resolveActingUid() => 'admin-1';

  @override
  Future<SalaryRecord> savePayrollRecord({
    required SalaryRecord record,
    required String actorRole,
    required bool hasUnresolvedForgotCheckouts,
    SalaryRecord? existingRecord,
  }) async {
    saved = record;
    return record;
  }
}

const _emp = Employee(
  uid: 'uid-aarav',
  id: 'DD01',
  name: 'Aarav Sharma',
  email: 'aarav@dotshot.in',
  department: 'Engineering',
  faceIdStatus: 'Registered',
  initials: 'AS',
);

void main() {
  setUp(Get.reset);
  tearDown(Get.reset);

  group('MonthlySalaryWidget Responsive & Workflow Tests', () {
    testWidgets('20. renders cleanly at 390px, 800px, and 1920px and calculates salary live',
        (tester) async {
      final attCtrl = AttendanceController(
        repository: _FakeAttendanceRepo(),
        autoStartStreams: false,
        nowProvider: () => DateTime(2026, 12, 31),
      );
      attCtrl.onInit();
      attCtrl.seedForTesting(
        employees: const [_emp],
        selectedDate: DateTime(2026, 12, 18),
        records: [
          AttendanceRecord(
            id: 'DD01_2026-12-18',
            uid: 'uid-aarav',
            employeeId: 'DD01',
            employeeName: 'Aarav Sharma',
            initials: 'AS',
            dateKey: '2026-12-18',
            date: DateTime(2026, 12, 18),
            checkInTime: DateTime.utc(2026, 12, 18, 5, 0),
            checkOutTime: DateTime.utc(2026, 12, 18, 13, 30),
            checkIn: '10:30 AM',
            checkOut: '07:00 PM',
            workTime: '08h 30m',
            status: 'FULL DAY',
          ),
        ],
      );
      attCtrl.selectEmployeeId('uid-aarav');

      final salaryRepo = _FakeSalaryRepo();
      final salaryCtrl = SalaryController(
        repository: salaryRepo,
        attendanceController: attCtrl,
        currentUserRoleProvider: () => 'admin',
        nowProvider: () => DateTime(2026, 12, 31),
      );
      salaryCtrl.onInit();

      for (final size in const [
        Size(390, 844),
        Size(800, 1024),
        Size(1920, 1080),
      ]) {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeData.dark(),
            home: Scaffold(
              body: SingleChildScrollView(
                child: MonthlySalaryWidget(controller: salaryCtrl),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        if (size.width == 1920) {
          await tester.enterText(
            find.byKey(const Key('monthly_salary_input')),
            '27000',
          );
          await tester.pumpAndSettle();
          // 1 full day / 27 working days of 27000 => ₹1,000.00
          expect(
            find.byKey(const Key('final_payable_salary_value')),
            findsOneWidget,
          );
          expect(find.text('₹1,000.00'), findsWidgets);
        }

        expect(tester.takeException(), isNull, reason: 'Overflow at $size');
      }

      salaryCtrl.onClose();
      attCtrl.onClose();
    });

    testWidgets('Forgot Checkout panel blocks Finalize until admin selects a resolution',
        (tester) async {
      tester.view.physicalSize = const Size(1280, 1000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final attCtrl = AttendanceController(
        repository: _FakeAttendanceRepo(),
        autoStartStreams: false,
        nowProvider: () => DateTime(2026, 12, 31),
      );
      attCtrl.onInit();
      attCtrl.seedForTesting(
        employees: const [_emp],
        selectedDate: DateTime(2026, 12, 18),
        records: [
          AttendanceRecord(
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
            isAutoCheckout: true,
            checkoutType: 'auto_checkout',
          ),
        ],
      );
      attCtrl.selectEmployeeId('uid-aarav');

      final salaryCtrl = SalaryController(
        repository: _FakeSalaryRepo(),
        attendanceController: attCtrl,
        currentUserRoleProvider: () => 'admin',
        nowProvider: () => DateTime(2026, 12, 31),
      );
      salaryCtrl.onInit();
      salaryCtrl.setMonthlySalaryInput('27000');

      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData.dark(),
          home: Scaffold(
            body: SingleChildScrollView(
              child: MonthlySalaryWidget(controller: salaryCtrl),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key('forgot_checkout_review_panel')),
        findsOneWidget,
      );
      expect(find.text('Review Forgot Checkout First'), findsOneWidget);

      // Resolve Dec 18 as Half Day
      salaryCtrl.setForgotCheckoutResolution(
        '2026-12-18',
        SalaryDayResolution.halfDay,
      );
      await tester.pumpAndSettle();
      expect(find.text('Finalize Payroll'), findsOneWidget);
      expect(find.text('₹500.00'), findsWidgets);

      salaryCtrl.onClose();
      attCtrl.onClose();
    });

    testWidgets('non-admin (manager) sees restricted-access card with zero salary inputs',
        (tester) async {
      final attCtrl = AttendanceController(
        repository: _FakeAttendanceRepo(),
        autoStartStreams: false,
      );
      attCtrl.onInit();
      attCtrl.seedForTesting(employees: const [_emp]);
      attCtrl.selectEmployeeId('uid-aarav');

      final salaryCtrl = SalaryController(
        repository: _FakeSalaryRepo(),
        attendanceController: attCtrl,
        currentUserRoleProvider: () => 'manager',
      );
      salaryCtrl.onInit();

      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData.dark(),
          home: Scaffold(body: MonthlySalaryWidget(controller: salaryCtrl)),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.text('Monthly Salary Calculator (Admin Only)'),
        findsOneWidget,
      );
      expect(find.byKey(const Key('monthly_salary_input')), findsNothing);

      salaryCtrl.onClose();
      attCtrl.onClose();
    });

    testWidgets('adapts cleanly to Light Mode and Dark Mode with zero dark boxes in Light Mode',
        (tester) async {
      tester.view.physicalSize = const Size(1280, 1000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final attCtrl = AttendanceController(
        repository: _FakeAttendanceRepo(),
        autoStartStreams: false,
        nowProvider: () => DateTime(2026, 12, 26),
      );
      attCtrl.onInit();
      attCtrl.seedForTesting(
        employees: const [_emp],
        selectedDate: DateTime(2026, 12, 18),
        records: [
          AttendanceRecord(
            id: 'DD01_2026-12-18',
            uid: 'uid-aarav',
            employeeId: 'DD01',
            employeeName: 'Aarav Sharma',
            initials: 'AS',
            dateKey: '2026-12-18',
            date: DateTime(2026, 12, 18),
            checkInTime: DateTime.utc(2026, 12, 18, 5, 0),
            checkOutTime: DateTime.utc(2026, 12, 18, 13, 30),
            checkIn: '10:30 AM',
            checkOut: '07:00 PM',
            workTime: '08h 30m',
            status: 'FULL DAY',
          ),
        ],
      );
      attCtrl.selectEmployeeId('uid-aarav');

      final salaryCtrl = SalaryController(
        repository: _FakeSalaryRepo(),
        attendanceController: attCtrl,
        currentUserRoleProvider: () => 'admin',
        nowProvider: () => DateTime(2026, 12, 26),
      );
      salaryCtrl.onInit();
      salaryCtrl.setMonthlySalaryInput('30000');

      // 1. Light Mode verification
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: Scaffold(
            body: SingleChildScrollView(
              child: MonthlySalaryWidget(controller: salaryCtrl),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final lightRoot = tester.widget<Container>(
        find.byKey(const Key('monthly_salary_widget')),
      );
      expect((lightRoot.decoration as BoxDecoration).color, AppColors.lightCard);

      final lightPolicy = tester.widget<Container>(
        find.byKey(const Key('salary_policy_card')),
      );
      expect(
        (lightPolicy.decoration as BoxDecoration).color,
        AppColors.lightBackground,
      );

      final lightBreakdown = tester.widget<Container>(
        find.byKey(const Key('salary_breakdown_card')),
      );
      expect(
        (lightBreakdown.decoration as BoxDecoration).color,
        AppColors.lightBackground,
      );

      // Verify zero hardcoded dark surfaces exist anywhere inside Light Mode widget
      for (final container in tester.widgetList<Container>(
        find.descendant(
          of: find.byKey(const Key('monthly_salary_widget')),
          matching: find.byType(Container),
        ),
      )) {
        final dec = container.decoration;
        if (dec is BoxDecoration) {
          expect(dec.color, isNot(AppColors.darkCard));
          expect(dec.color, isNot(AppColors.darkBackground));
          expect(dec.color, isNot(AppColors.darkInputFill));
        }
      }

      final lightInput = tester.widget<TextField>(
        find.byKey(const Key('monthly_salary_input')),
      );
      expect(lightInput.decoration?.fillColor, AppColors.lightInputFill);
      expect(lightInput.style?.color, AppColors.lightTextPrimary);

      // Orange brand accent preserved
      final lightFinalSalary = tester.widget<Text>(
        find.byKey(const Key('final_payable_salary_value')),
      );
      expect(lightFinalSalary.style?.color, AppColors.primary);
      expect(tester.takeException(), isNull);

      // 2. Dark Mode verification
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.darkTheme,
          home: Scaffold(
            body: SingleChildScrollView(
              child: MonthlySalaryWidget(controller: salaryCtrl),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final darkRoot = tester.widget<Container>(
        find.byKey(const Key('monthly_salary_widget')),
      );
      expect((darkRoot.decoration as BoxDecoration).color, AppColors.darkCard);

      final darkBreakdown = tester.widget<Container>(
        find.byKey(const Key('salary_breakdown_card')),
      );
      expect(
        (darkBreakdown.decoration as BoxDecoration).color,
        AppColors.darkBackground,
      );
      expect(tester.takeException(), isNull);

      salaryCtrl.onClose();
      attCtrl.onClose();
    });
  });
}
