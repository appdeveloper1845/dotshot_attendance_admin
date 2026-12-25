import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:dot_shot_admin/features/dashboard/screens/dashboard_screen.dart';
import 'package:dot_shot_admin/features/dashboard/widgets/attendance_chart.dart';
import 'package:dot_shot_admin/features/dashboard/widgets/recent_activity_card.dart';
import 'package:dot_shot_admin/features/dashboard/widgets/team_attendance_table.dart';
import 'package:dot_shot_admin/models/app_notification.dart';
import 'package:dot_shot_admin/repositories/attendance_repository.dart';
import 'package:dot_shot_admin/repositories/employee_repository.dart';
import 'package:dot_shot_admin/repositories/eod_repository.dart';
import 'package:dot_shot_admin/repositories/leave_repository.dart';
import 'package:dot_shot_admin/repositories/notification_repository.dart';
import 'package:dot_shot_admin/repositories/task_repository.dart';
import 'package:dot_shot_admin/widgets/common/stat_card.dart';

void main() {
  group('DashboardScreen Multi-Platform Responsive Rendering Tests', () {
    late EmployeeRepository empRepo;
    late AttendanceRepository attRepo;
    late TaskRepository taskRepo;
    late LeaveRepository leaveRepo;
    late EodRepository eodRepo;
    late NotificationRepository notifRepo;

    setUp(() {
      empRepo = EmployeeRepository();
      attRepo = AttendanceRepository();
      taskRepo = TaskRepository();
      leaveRepo = LeaveRepository();
      eodRepo = EodRepository();
      notifRepo = NotificationRepository();
      notifRepo.setTestingNotifications(
        notifications: [
          AppNotification(
            id: 'test_1',
            type: 'attendance',
            eventType: 'check_in',
            title: 'Vikas Patel Checked In',
            description: 'Checked in at 10:30 AM',
            time: 'Just now',
            employeeId: 'DDVP203',
            employeeName: 'Vikas Patel',
            isRead: false,
            createdAt: DateTime.now().toUtc().add(const Duration(hours: 5, minutes: 30)),
          ),
          AppNotification(
            id: 'test_2',
            type: 'leave',
            eventType: 'leave_request',
            title: 'Leave Request: Anjali Sharma',
            description: 'Requested Sick Leave',
            time: '1h ago',
            employeeId: 'DDAS104',
            employeeName: 'Anjali Sharma',
            isRead: true,
            createdAt: DateTime.now().toUtc().add(const Duration(hours: 4, minutes: 30)),
          ),
        ],
        isLoading: false,
      );
    });

    testWidgets('Desktop (1920x1080): Renders Dashboard with all 8 StatCards, side-by-side Overview (60/40), and Team Attendance', (tester) async {
      tester.view.physicalSize = const Size(1920, 1080);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: DashboardScreen(
              employeeRepo: empRepo,
              attendanceRepo: attRepo,
              taskRepo: taskRepo,
              leaveRepo: leaveRepo,
              eodRepo: eodRepo,
              notificationRepo: notifRepo,
              onAddEmployee: () {},
              onViewTasks: () {},
              onViewLeaves: () {},
            ),
          ),
        ),
      );

      expect(tester.takeException(), isNull);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      // Verify all 8 stat cards
      expect(find.byType(StatCard), findsNWidgets(8));

      // Verify Attendance Overview & Recent Activity
      expect(find.byType(AttendanceChart), findsOneWidget);
      expect(find.byType(RecentActivityCard), findsOneWidget);

      // Verify Team Attendance Table
      expect(find.byType(TeamAttendanceTable), findsOneWidget);

      // Verify aligned heights: both AttendanceChart and RecentActivityCard heights are equal (462.0)
      final chartSize = tester.getSize(find.byType(AttendanceChart));
      final activitySize = tester.getSize(find.byType(RecentActivityCard));
      expect(chartSize.height, equals(462.0));
      expect(activitySize.height, equals(462.0));
    });

    testWidgets('Mobile (390x844): Renders Dashboard without layout errors', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: DashboardScreen(
              employeeRepo: empRepo,
              attendanceRepo: attRepo,
              taskRepo: taskRepo,
              leaveRepo: leaveRepo,
              eodRepo: eodRepo,
              notificationRepo: notifRepo,
              onAddEmployee: () {},
              onViewTasks: () {},
              onViewLeaves: () {},
            ),
          ),
        ),
      );

      expect(tester.takeException(), isNull);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      expect(find.byType(StatCard), findsNWidgets(8));
      expect(find.byType(AttendanceChart), findsOneWidget);
      expect(find.byType(RecentActivityCard), findsOneWidget);
      expect(find.byType(TeamAttendanceTable), findsOneWidget);
    });

    testWidgets('Tablet (800x1024): Renders Dashboard without layout errors', (tester) async {
      tester.view.physicalSize = const Size(800, 1024);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: DashboardScreen(
              employeeRepo: empRepo,
              attendanceRepo: attRepo,
              taskRepo: taskRepo,
              leaveRepo: leaveRepo,
              eodRepo: eodRepo,
              notificationRepo: notifRepo,
              onAddEmployee: () {},
              onViewTasks: () {},
              onViewLeaves: () {},
            ),
          ),
        ),
      );

      expect(tester.takeException(), isNull);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      expect(find.byType(StatCard), findsNWidgets(8));
      expect(find.byType(AttendanceChart), findsOneWidget);
      expect(find.byType(RecentActivityCard), findsOneWidget);
      expect(find.byType(TeamAttendanceTable), findsOneWidget);
    });
  });
}
