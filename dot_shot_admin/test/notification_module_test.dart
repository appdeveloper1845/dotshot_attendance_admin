import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:dot_shot_admin/core/exceptions/app_exception.dart';
import 'package:dot_shot_admin/data/repositories/notification_data_repository.dart';
import 'package:dot_shot_admin/features/notifications/bindings/notification_binding.dart';
import 'package:dot_shot_admin/features/notifications/controllers/notification_controller.dart';
import 'package:dot_shot_admin/features/notifications/screens/notifications_screen.dart';
import 'package:dot_shot_admin/features/notifications/widgets/send_notification_dialog.dart';
import 'package:dot_shot_admin/models/app_notification.dart';

class _FakeNotificationDataRepository extends NotificationDataRepository {
  final List<({String id, bool isRead})> readUpdates = [];
  final List<List<String>> bulkReadIds = [];
  final List<String> deletedIds = [];
  int clearAllCalls = 0;
  bool shouldFail = false;
  Completer<void>? gate;

  @override
  bool get hasFirestore => false;

  @override
  Future<void> setReadStatus({
    required String id,
    required bool isRead,
    required String actorRole,
  }) async {
    if (!NotificationDataRepository.canAccessAdminNotifications(actorRole)) {
      throw AppException.permissionDenied('Unauthorized');
    }
    if (gate != null) await gate!.future;
    if (shouldFail) throw AppException.network('Write failed');
    readUpdates.add((id: id, isRead: isRead));
  }

  @override
  Future<void> markAllAsRead({
    required List<String> unreadIds,
    required String actorRole,
  }) async {
    if (!NotificationDataRepository.canAccessAdminNotifications(actorRole)) {
      throw AppException.permissionDenied('Unauthorized');
    }
    if (shouldFail) throw AppException.network('Bulk write failed');
    bulkReadIds.add(List.from(unreadIds));
  }

  @override
  Future<void> deleteNotification({
    required String id,
    required String actorRole,
  }) async {
    if (!NotificationDataRepository.canDeleteNotifications(actorRole)) {
      throw AppException.permissionDenied('Admin only');
    }
    if (shouldFail) throw AppException.network('Delete failed');
    deletedIds.add(id);
  }

  @override
  Future<void> clearAllNotifications({required String actorRole}) async {
    if (!NotificationDataRepository.canDeleteNotifications(actorRole)) {
      throw AppException.permissionDenied('Admin only');
    }
    if (shouldFail) throw AppException.network('Clear failed');
    clearAllCalls++;
  }

  @override
  Future<AppNotification> sendNotification({
    required String title,
    required String message,
    required String type,
    required String actorUid,
    required String actorName,
    required String actorRole,
    String? eventType,
    String? targetUid,
  }) async {
    if (!NotificationDataRepository.canAccessAdminNotifications(actorRole)) {
      throw AppException.permissionDenied('Unauthorized');
    }
    if (actorUid.trim().isEmpty) {
      throw AppException.unauthenticated('Missing UID');
    }
    if (shouldFail) throw AppException.network('Send failed');
    if (gate != null) await gate!.future;
    return AppNotification(
      id: 'b_1',
      type: type,
      title: title,
      description: message,
      time: 'Just now',
      userId: actorUid,
      employeeName: actorName,
      isRead: false,
      createdAt: DateTime.utc(2026, 12, 26, 5, 30),
    );
  }
}

AppNotification _notif({
  required String id,
  String type = 'attendance',
  String title = 'Aarav Checked In',
  bool isRead = false,
  DateTime? createdAt,
  String? dateKey,
}) =>
    AppNotification(
      id: id,
      type: type,
      title: title,
      description: 'Details for $id',
      time: 'Just now',
      employeeId: 'DD01',
      employeeName: 'Aarav Sharma',
      isRead: isRead,
      createdAt: createdAt,
      dateKey: dateKey,
    );

void main() {
  setUp(Get.reset);
  tearDown(Get.reset);

  group('IST Date Handling & Midnight Boundary Regression Tests', () {
    test('handles 19:11 IST without double +05:30 rollover into tomorrow', () {
      // 2026-12-25 13:41:00Z == 2026-12-25 19:11:00 IST
      final ref = DateTime.utc(2026, 12, 25, 13, 41);
      final notif = _notif(id: 'n1', createdAt: ref);

      expect(notif.istDateKey, '2026-12-25');
      expect(notif.isTodayAt(ref), isTrue);
      expect(notif.isYesterdayAt(ref), isFalse);
      expect(notif.dateGroupLabelAt(ref), 'Today');
    });

    test('handles exact IST midnight boundary (18:29:59Z vs 18:30:00Z)', () {
      // 18:29:59Z == 23:59:59 IST on Dec 25
      final justBeforeMidnight = DateTime.utc(2026, 12, 25, 18, 29, 59);
      // 18:30:00Z == 00:00:00 IST on Dec 26
      final exactMidnight = DateTime.utc(2026, 12, 25, 18, 30, 0);

      final beforeNotif = _notif(id: 'b', createdAt: justBeforeMidnight);
      final afterNotif = _notif(id: 'a', createdAt: exactMidnight);

      expect(beforeNotif.istDateKey, '2026-12-25');
      expect(afterNotif.istDateKey, '2026-12-26');

      expect(beforeNotif.isTodayAt(exactMidnight), isFalse);
      expect(beforeNotif.isYesterdayAt(exactMidnight), isTrue);
      expect(afterNotif.isTodayAt(exactMidnight), isTrue);
      expect(afterNotif.isYesterdayAt(exactMidnight), isFalse);
    });

    test('null createdAt without dateKey is NOT classified as Today', () {
      final ref = DateTime.utc(2026, 12, 26, 5, 30);
      final undated = _notif(id: 'u1', createdAt: null, dateKey: null);

      expect(undated.hasValidDate, isFalse);
      expect(undated.istDateKey, isEmpty);
      expect(undated.isTodayAt(ref), isFalse);
      expect(undated.isYesterdayAt(ref), isFalse);
      expect(undated.dateGroupLabelAt(ref), 'Unknown Date');
    });

    test('relative time labels future timestamps accurately instead of "Just now"', () {
      final ref = DateTime.utc(2026, 12, 26, 5, 30);
      final future = ref.add(const Duration(hours: 3));
      final minorSkew = ref.add(const Duration(seconds: 30));

      expect(
        AppNotification.formatRelativeTime(minorSkew, reference: ref),
        'Just now',
      );
      expect(
        AppNotification.formatRelativeTime(future, reference: ref),
        startsWith('Scheduled'),
      );
    });

    test('local and UTC instants representing the same moment produce identical IST dateKey', () {
      final utcInstant = DateTime.utc(2026, 12, 25, 19, 0);
      final localEquivalent = utcInstant.toLocal();

      expect(
        AppNotification.formatIstDateKey(utcInstant),
        AppNotification.formatIstDateKey(localEquivalent),
      );
      expect(AppNotification.formatIstDateKey(utcInstant), '2026-12-26');
    });
  });

  group('NotificationBinding & Lifecycle', () {
    test('registers and disposes cleanly', () {
      final repo = _FakeNotificationDataRepository();
      final ctrl = NotificationController(
        repository: repo,
        autoStartStreams: false,
      );
      NotificationBinding(
        repositoryOverride: repo,
        controllerOverride: ctrl,
      ).dependencies();

      expect(Get.isRegistered<NotificationDataRepository>(), isTrue);
      expect(Get.isRegistered<NotificationController>(), isTrue);

      NotificationBinding.dispose();

      expect(Get.isRegistered<NotificationController>(), isFalse);
      expect(Get.isRegistered<NotificationDataRepository>(), isFalse);
    });
  });

  group('Permissions, Rollback & Duplicate Prevention', () {
    test('manager can mark read but cannot delete; employee is blocked completely', () async {
      final repo = _FakeNotificationDataRepository();
      final managerCtrl = NotificationController(
        repository: repo,
        autoStartStreams: false,
        currentUserUidProvider: () => 'mgr-1',
        currentUserNameProvider: () => 'Manager',
        currentUserRoleProvider: () => 'manager',
      );
      managerCtrl.onInit();
      managerCtrl.seedForTesting(
        notifications: [_notif(id: 'n1', createdAt: DateTime.utc(2026, 12, 26))],
      );

      expect(managerCtrl.canAccess, isTrue);
      expect(managerCtrl.canDelete, isFalse);
      expect((await managerCtrl.markAsRead('n1')).ok, isTrue);
      expect((await managerCtrl.deleteNotification('n1')).ok, isFalse);
      expect((await managerCtrl.clearAllNotifications()).ok, isFalse);
      expect(repo.deletedIds, isEmpty);

      final empCtrl = NotificationController(
        repository: repo,
        autoStartStreams: false,
        currentUserUidProvider: () => 'emp-1',
        currentUserNameProvider: () => 'Employee',
        currentUserRoleProvider: () => 'employee',
      );
      empCtrl.onInit();
      empCtrl.seedForTesting(notifications: [_notif(id: 'n1')]);
      expect(empCtrl.canAccess, isFalse);
      expect((await empCtrl.markAsRead('n1')).ok, isFalse);
    });

    test('rolls back read/delete/markAll optimistic state on backend failure', () async {
      final repo = _FakeNotificationDataRepository()..shouldFail = true;
      final ctrl = NotificationController(
        repository: repo,
        autoStartStreams: false,
        currentUserUidProvider: () => 'adm-1',
        currentUserNameProvider: () => 'Admin',
        currentUserRoleProvider: () => 'admin',
      );
      ctrl.onInit();
      ctrl.seedForTesting(
        notifications: [
          _notif(id: 'n1', isRead: false),
          _notif(id: 'n2', isRead: false),
        ],
      );

      final single = await ctrl.markAsRead('n1');
      expect(single.ok, isFalse);
      expect(ctrl.allNotifications.first.isRead, isFalse);
      expect(ctrl.unreadCount, 2);

      final bulk = await ctrl.markAllAsRead();
      expect(bulk.ok, isFalse);
      expect(ctrl.unreadCount, 2);

      final del = await ctrl.deleteNotification('n1');
      expect(del.ok, isFalse);
      expect(ctrl.allNotifications.length, 2);
    });

    test('prevents duplicate concurrent read/send calls', () async {
      final repo = _FakeNotificationDataRepository()..gate = Completer<void>();
      final ctrl = NotificationController(
        repository: repo,
        autoStartStreams: false,
        currentUserUidProvider: () => 'adm-1',
        currentUserNameProvider: () => 'Admin',
        currentUserRoleProvider: () => 'admin',
      );
      ctrl.onInit();
      ctrl.seedForTesting(notifications: [_notif(id: 'n1', isRead: false)]);

      final first = ctrl.markAsRead('n1');
      final dup = await ctrl.toggleRead('n1');
      expect(dup.ok, isFalse);
      repo.gate!.complete();
      expect((await first).ok, isTrue);
      expect(repo.readUpdates.length, 1);

      repo.gate = Completer<void>();
      final s1 = ctrl.sendNotification(title: 'T', message: 'M', category: 'system');
      final s2 = await ctrl.sendNotification(title: 'T2', message: 'M2', category: 'system');
      expect(s2.ok, isFalse);
      repo.gate!.complete();
      expect((await s1).ok, isTrue);
    });
  });

  group('Notifications UI & Responsive Layout', () {
    testWidgets('SendNotificationDialog displays honest error when send fails', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData.dark(),
          home: Scaffold(
            body: SendNotificationDialog(
              onSend: ({required title, required message, required category}) async =>
                  (ok: false, message: 'Server rejected alert'),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextFormField).first, 'Outage');
      await tester.enterText(find.byType(TextFormField).last, 'Scheduled maintenance');
      await tester.tap(find.text('Send Alert'));
      await tester.pumpAndSettle();

      expect(find.text('Server rejected alert'), findsOneWidget);
    });

    for (final width in [390.0, 800.0, 1920.0]) {
      testWidgets('NotificationsScreen renders cleanly at ${width.toInt()}px', (tester) async {
        tester.view.physicalSize = Size(width, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final ref = DateTime.utc(2026, 12, 26, 5, 30);
        final ctrl = NotificationController(
          repository: _FakeNotificationDataRepository(),
          autoStartStreams: false,
          currentUserUidProvider: () => 'adm-1',
          currentUserNameProvider: () => 'Admin',
          currentUserRoleProvider: () => 'admin',
          nowProvider: () => ref,
        );
        ctrl.onInit();
        ctrl.seedForTesting(
          notifications: [
            _notif(id: 'n1', title: 'Today Alert', createdAt: ref),
            _notif(
              id: 'n2',
              title: 'Yesterday Alert',
              isRead: true,
              createdAt: ref.subtract(const Duration(days: 1)),
            ),
          ],
        );

        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeData.dark(),
            home: Scaffold(body: NotificationsScreen(controller: ctrl)),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Today'), findsWidgets);
        expect(find.text('Yesterday'), findsWidgets);
        expect(find.text('Today Alert'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }
  });
}
