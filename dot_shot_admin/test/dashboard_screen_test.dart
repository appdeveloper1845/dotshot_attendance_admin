import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:dot_shot_admin/data/repositories/dashboard_repository.dart';
import 'package:dot_shot_admin/features/dashboard/controllers/dashboard_controller.dart';
import 'package:dot_shot_admin/features/dashboard/screens/dashboard_screen.dart';
import 'package:dot_shot_admin/features/dashboard/widgets/attendance_chart.dart';
import 'package:dot_shot_admin/features/dashboard/widgets/recent_activity_card.dart';
import 'package:dot_shot_admin/features/dashboard/widgets/team_attendance_table.dart';
import 'package:dot_shot_admin/models/app_notification.dart';
import 'package:dot_shot_admin/widgets/common/stat_card.dart';

void main() {
  group('DashboardScreen Multi-Platform Responsive Rendering Tests', () {
    late DashboardController controller;

    setUp(() {
      Get.reset();
      controller = DashboardController(
        repository: DashboardRepository(),
        autoStartStreams: false,
      );
      controller.onInit();
      controller.seedForTesting(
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
            createdAt: DateTime.now()
                .toUtc()
                .add(const Duration(hours: 5, minutes: 30)),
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
            createdAt: DateTime.now()
                .toUtc()
                .add(const Duration(hours: 4, minutes: 30)),
          ),
        ],
      );
    });

    tearDown(Get.reset);

    testWidgets(
      'Desktop (1920x1080): Renders Dashboard with all 8 StatCards, side-by-side Overview (60/40), and Team Attendance',
      (tester) async {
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
                controller: controller,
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

        final chartSize = tester.getSize(find.byType(AttendanceChart));
        final activitySize = tester.getSize(find.byType(RecentActivityCard));
        expect(chartSize.height, equals(462.0));
        expect(activitySize.height, equals(462.0));
      },
    );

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
              controller: controller,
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
              controller: controller,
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
