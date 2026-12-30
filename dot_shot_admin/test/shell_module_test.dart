import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:dot_shot_admin/app/routes/app_routes.dart';
import 'package:dot_shot_admin/features/shell/controllers/shell_controller.dart';
import 'package:dot_shot_admin/models/app_notification.dart';
import 'package:dot_shot_admin/models/user_model.dart';
import 'package:dot_shot_admin/widgets/common/employee_avatar.dart';
import 'package:dot_shot_admin/widgets/navigation/desktop_sidebar.dart';
import 'package:dot_shot_admin/widgets/navigation/tablet_sidebar.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(Get.reset);
  tearDown(Get.reset);

  group('AppRoutes & ShellController', () {
    test('route index mapping roundtrips cleanly for sections 0..9', () {
      for (int i = 0; i <= 9; i++) {
        final route = AppRoutes.forIndex(i);
        expect(AppRoutes.indexForRoute(route), i);
      }
    });

    test('manages selection history, modal chat route, and back navigation', () {
      final openedRoutes = <String>[];
      final ctrl = ShellController(
        toastStream: const Stream<AppNotification>.empty(),
        onOpenModalRoute: openedRoutes.add,
        nowProvider: () => DateTime(2026, 12, 25),
      );
      ctrl.onInit();

      expect(ctrl.selectedIndex.value, 0);
      expect(ctrl.pageTitle, 'Dashboard');

      ctrl.selectIndex(2); // Attendance
      expect(ctrl.selectedIndex.value, 2);
      expect(ctrl.mobileSubtitle, 'December 2026 Records');
      expect(ctrl.navigationHistory, [0]);

      // Messages (6) opens via centralized named route instead of changing tab
      ctrl.selectIndex(6);
      expect(openedRoutes, [AppRoutes.chat]);
      expect(ctrl.selectedIndex.value, 2);

      // Back pops history
      ctrl.handleBack();
      expect(ctrl.selectedIndex.value, 0);
      expect(ctrl.navigationHistory, isEmpty);

      ctrl.onClose();
    });

    test('subscribes to foreground toast stream, routes on tap, and cancels on close', () async {
      final streamCtrl = StreamController<AppNotification>.broadcast();
      final openedRoutes = <String>[];
      final ctrl = ShellController(
        toastStream: streamCtrl.stream,
        onOpenModalRoute: openedRoutes.add,
      );
      ctrl.onInit();

      expect(streamCtrl.hasListener, isTrue);

      final notif = AppNotification(
        id: 'n1',
        type: 'leave',
        eventType: 'leave_request',
        title: 'New Leave',
        description: 'Employee requested leave',
        time: 'Now',
        employeeId: 'DDVP203',
        employeeName: 'Vikas',
        targetPage: 'leave_requests',
        isRead: false,
        createdAt: DateTime(2026, 12, 25),
      );

      streamCtrl.add(notif);
      await Future<void>.delayed(Duration.zero);

      expect(ctrl.activeToast.value?.id, 'n1');
      ctrl.handleToastTap();
      expect(ctrl.activeToast.value, isNull);
      expect(ctrl.selectedIndex.value, 3); // Leave Requests

      ctrl.onClose();
      expect(streamCtrl.hasListener, isFalse);
      await streamCtrl.close();
    });
  });

  group('Sidebar Navigation Widgets', () {
    const admin = UserModel(
      id: 'adm-1',
      name: 'Aditya Sharma',
      email: 'admin@dotshot.example',
      phoneNumber: '+91 90000 00000',
      employeeId: 'DS-ADM-01',
      department: 'Administration',
      designation: 'Super Admin',
      joiningDate: '2024-01-12',
      initials: 'AS',
      role: 'admin',
    );

    testWidgets('DesktopSidebar renders Messages item with badge and EmployeeAvatar', (tester) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      int? tapped;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: DesktopSidebar(
              selectedIndex: 0,
              onItemSelected: (i) => tapped = i,
              leaveBadgeCount: 2,
              lateArrivalBadgeCount: 4,
              notificationBadgeCount: 5,
              chatBadgeCount: 3,
              currentUser: admin,
            ),
          ),
        ),
      );

      expect(find.text('Late Arrivals'), findsOneWidget);
      expect(find.text('4'), findsOneWidget);
      expect(find.text('Messages'), findsOneWidget);
      expect(find.text('3'), findsOneWidget);
      expect(find.byType(EmployeeAvatar), findsOneWidget);

      await tester.tap(find.text('Messages'));
      expect(tapped, 6);
      await tester.tap(find.text('Late Arrivals'));
      expect(tapped, 10);
    });

    testWidgets('TabletSidebar renders EmployeeAvatar consistently', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: TabletSidebar(
              selectedIndex: 0,
              onItemSelected: (_) {},
              chatBadgeCount: 1,
              currentUser: admin,
            ),
          ),
        ),
      );

      expect(find.byType(EmployeeAvatar), findsOneWidget);
    });
  });
}
