import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:dot_shot_admin/app/theme/app_colors.dart';
import 'package:dot_shot_admin/data/repositories/dashboard_repository.dart';
import 'package:dot_shot_admin/features/dashboard/bindings/dashboard_binding.dart';
import 'package:dot_shot_admin/features/dashboard/controllers/dashboard_controller.dart';
import 'package:dot_shot_admin/features/dashboard/screens/dashboard_screen.dart';
import 'package:dot_shot_admin/models/attendance_record.dart';
import 'package:dot_shot_admin/models/employee.dart';
import 'package:dot_shot_admin/models/eod_report.dart';
import 'package:dot_shot_admin/models/leave_request.dart';
import 'package:dot_shot_admin/models/task_item.dart';
import 'package:dot_shot_admin/widgets/common/stat_card.dart';

void main() {
  setUp(Get.reset);
  tearDown(Get.reset);

  group('DashboardRepository Helpers', () {
    test('chartDateRangeForMonth includes 6 preceding days for cross-month charts', () {
      final range = DashboardRepository.chartDateRangeForMonth('December 2026');
      expect(range.start, '2026-11-25');
      expect(range.end, '2026-12-31');
    });

    test('official DotShot brand tokens match specification', () {
      expect(AppColors.darkBackground, const Color(0xFF090A0F));
      expect(AppColors.darkCard, const Color(0xFF131620));
      expect(AppColors.primary, const Color(0xFFFF6508));
    });
  });

  group('DashboardBinding & Lifecycle', () {
    test('registers and disposes DashboardRepository and DashboardController cleanly', () {
      final repo = DashboardRepository();
      final ctrl = DashboardController(repository: repo, autoStartStreams: false);

      DashboardBinding(repositoryOverride: repo, controllerOverride: ctrl).dependencies();

      expect(Get.isRegistered<DashboardRepository>(), isTrue);
      expect(Get.isRegistered<DashboardController>(), isTrue);

      DashboardBinding.dispose();

      expect(Get.isRegistered<DashboardController>(), isFalse);
      expect(Get.isRegistered<DashboardRepository>(), isFalse);
    });
  });

  group('DashboardController Metrics & Business Rules', () {
    final fixedNow = DateTime(2026, 12, 2); // Early month to test cross-month 7-day chart

    DashboardController createController() {
      final ctrl = DashboardController(
        repository: DashboardRepository(),
        nowProvider: () => fixedNow,
        autoStartStreams: false,
      );
      ctrl.onInit();
      return ctrl;
    }

    Employee emp(String uid, String id, String name, {bool active = true}) =>
        Employee(
          uid: uid,
          id: id,
          name: name,
          initials: 'EM',
          email: '$id@test.local',
          phoneNumber: '9000000000',
          department: 'Engineering',
          role: 'employee',
          faceIdStatus: 'Registered',
          status: active ? 'Active' : 'Inactive',
          joiningDate: '2026-01-01',
        );

    AttendanceRecord att(
      String uid,
      String id,
      String dateKey,
      String status,
    ) =>
        AttendanceRecord(
          id: '${id}_$dateKey',
          uid: uid,
          employeeId: id,
          employeeName: 'Emp $id',
          initials: 'EM',
          dateKey: dateKey,
          date: DateTime.parse(dateKey),
          checkIn: status == 'Absent' || status == 'Office Leave'
              ? '--'
              : '10:30 AM',
          checkOut: '--',
          workTime: '00h 00m',
          status: status,
        );

    test('separates company holidays from employee leaves and computes KPIs accurately', () {
      final ctrl = createController();
      ctrl.seedForTesting(
        employees: [
          emp('u1', 'E1', 'One'),
          emp('u2', 'E2', 'Two'),
          emp('u3', 'E3', 'Three'),
          emp('u4', 'E4', 'Four', active: false),
        ],
        todayRecords: [
          att('u1', 'E1', '2026-12-02', 'Working'),
          att('u2', 'E2', '2026-12-02', 'On Break'),
          att('u3', 'E3', '2026-12-02', 'Leave'),
          att('holiday', 'OFF', '2026-12-02', 'Office Leave'),
        ],
        leaveRequests: [
          LeaveRequest(
            id: 'lr1',
            userId: 'u4',
            employeeId: 'E4',
            employeeName: 'Four',
            initials: 'FR',
            leaveType: 'Sick Leave',
            date: '2026-12-03',
            selectedDates: const ['2026-12-03'],
            dateRange: '03 Dec 2026',
            duration: '1 Day',
            reason: 'Fever',
            status: 'Pending',
            appliedTime: '1h ago',
            appliedAt: DateTime(2026, 12, 2, 9, 0),
          ),
        ],
        tasks: [
          const TaskItem(
            id: 't1',
            title: 'ISO due today',
            project: 'Admin',
            assignedEmployeeId: 'E1',
            assignedEmployeeName: 'One',
            initials: 'ON',
            dueDate: '2026-12-02',
            priority: 'High',
            status: 'Pending',
          ),
          const TaskItem(
            id: 't2',
            title: 'Text due today',
            project: 'Admin',
            assignedEmployeeId: 'E2',
            assignedEmployeeName: 'Two',
            initials: 'TW',
            dueDate: 'Today, 6:00 PM',
            priority: 'Medium',
            status: 'In Progress',
          ),
          const TaskItem(
            id: 't3',
            title: 'Done task',
            project: 'Admin',
            assignedEmployeeId: 'E3',
            assignedEmployeeName: 'Three',
            initials: 'TH',
            dueDate: '2026-12-02',
            priority: 'Low',
            status: 'Completed',
            isCompleted: true,
          ),
        ],
        eodReports: [
          const EodReport(
            id: 'e1',
            userId: 'u1',
            employeeId: 'E1',
            employeeName: 'One',
            initials: 'ON',
            date: '2026-12-02',
            description: 'Worked on migration',
            tasksCompleted: ['Dashboard GetX'],
            hoursWorked: '8h',
            submittedTime: '07:00 PM',
          ),
        ],
      );

      expect(ctrl.totalEmployeesCount.value, 4);
      expect(ctrl.activeEmployeesCount.value, 3);
      expect(ctrl.daySummary['Present'], 2); // Working + On Break
      expect(ctrl.daySummary['Working'], 1);
      expect(ctrl.daySummary['On Break'], 1);
      expect(ctrl.daySummary['Leave'], 1); // ONLY employee leave
      expect(ctrl.daySummary['CompanyLeave'], 1); // Holiday separated
      expect(ctrl.daySummary['Absent'], 1); // 4 - (2 + 1)
      expect(ctrl.pendingLeavesCount.value, 1);
      expect(ctrl.pendingTasksCount.value, 2);
      expect(ctrl.dueTodayTasksCount.value, 2);
      expect(ctrl.eodSubmittedTodayCount.value, 1);
    });

    test('7-day chart includes adjacent previous-month records across month boundary', () {
      final ctrl = createController();
      ctrl.seedForTesting(
        employees: [emp('u1', 'E1', 'One'), emp('u2', 'E2', 'Two')],
        chartRecords: [
          att('u1', 'E1', '2026-11-29', 'FULL DAY'),
          att('u2', 'E2', '2026-11-30', 'FULL DAY'),
          att('u1', 'E1', '2026-12-02', 'Working'),
        ],
      );

      expect(ctrl.weekOverviewData.length, 7);
      final nov29 =
          ctrl.weekOverviewData.firstWhere((e) => e['date'] == '2026-11-29');
      final nov30 =
          ctrl.weekOverviewData.firstWhere((e) => e['date'] == '2026-11-30');
      final dec02 =
          ctrl.weekOverviewData.firstWhere((e) => e['date'] == '2026-12-02');
      expect(nov29['present'], 1);
      expect(nov30['present'], 1);
      expect(dec02['present'], 1);
      expect(dec02['working'], 1);
    });

    test('month navigation updates selectedMonth cleanly', () {
      final ctrl = createController();
      expect(ctrl.selectedMonth.value, 'December 2026');
      ctrl.previousMonth();
      expect(ctrl.selectedMonth.value, 'November 2026');
      ctrl.nextMonth();
      expect(ctrl.selectedMonth.value, 'December 2026');
    });

    testWidgets('DashboardScreen displays error banner on error and navigates on StatCard tap', (tester) async {
      tester.view.physicalSize = const Size(1440, 1000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final ctrl = createController();
      ctrl.seedForTesting(
        employees: [emp('u1', 'E1', 'One')],
        error: 'Network offline',
      );

      int? navigated;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: DashboardScreen(
              controller: ctrl,
              onNavigateToSection: (idx) => navigated = idx,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Network offline'), findsOneWidget);
      expect(find.text('Retry'), findsOneWidget);
      expect(find.byType(StatCard), findsNWidgets(8));

      await tester.tap(find.text('Total Employees'));
      expect(navigated, 1);
    });
  });
}
