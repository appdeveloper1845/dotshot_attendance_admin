import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:dot_shot_admin/app/routes/app_routes.dart';
import 'package:dot_shot_admin/core/exceptions/app_exception.dart';
import 'package:dot_shot_admin/data/repositories/late_arrival_data_repository.dart';
import 'package:dot_shot_admin/features/late_arrivals/bindings/late_arrival_binding.dart';
import 'package:dot_shot_admin/features/late_arrivals/controllers/late_arrival_controller.dart';
import 'package:dot_shot_admin/features/late_arrivals/screens/late_arrival_notices_screen.dart';
import 'package:dot_shot_admin/features/shell/controllers/shell_controller.dart';
import 'package:dot_shot_admin/models/app_notification.dart';
import 'package:dot_shot_admin/models/late_arrival_notice.dart';

class _FakeLateArrivalRepository extends LateArrivalDataRepository {
  final List<
      ({
        String id,
        String decision,
        String actorUid,
        String actorRole,
        String? adminResponse,
      })> calls = [];
  Completer<void>? pendingCompleter;

  @override
  bool get hasFirestore => false;

  @override
  Future<void> reviewNotice({
    required LateArrivalNotice notice,
    required String decision,
    required String actorUid,
    required String actorRole,
    String? adminResponse,
  }) async {
    final auth = LateArrivalDataRepository.checkReviewAuthorization(
      callerUid: actorUid,
      callerRole: actorRole,
      targetUid: notice.uid,
    );
    if (!auth.allowed) {
      throw AppException.permissionDenied(auth.reason ?? 'Unauthorized');
    }
    if (!notice.isPending) {
      throw AppException.validation('Already ${notice.status}');
    }
    final err = LateArrivalNotice.validateAdminResponse(
      decision: decision,
      response: adminResponse,
    );
    if (err != null) {
      throw AppException.validation(err);
    }
    if (pendingCompleter != null) {
      await pendingCompleter!.future;
    }
    calls.add((
      id: notice.id,
      decision: decision,
      actorUid: actorUid,
      actorRole: actorRole,
      adminResponse: adminResponse,
    ));
  }
}

LateArrivalNotice _notice({
  required String id,
  required String uid,
  required String empId,
  required String name,
  String message = 'Stuck in traffic on ring road.',
  String dateKey = '2026-12-30',
  String monthKey = '2026-12',
  String status = 'Pending',
  DateTime? submittedAt,
  DateTime? reviewedAt,
  String? reviewedBy,
  String? reviewedByName,
  String? adminResponse,
}) =>
    LateArrivalNotice(
      id: id,
      uid: uid,
      employeeId: empId,
      employeeName: name,
      message: message,
      dateKey: dateKey,
      monthKey: monthKey,
      status: status,
      submittedAt: submittedAt ?? DateTime.utc(2026, 12, 30, 4, 30), // 10:00 AM IST
      reviewedAt: reviewedAt,
      reviewedBy: reviewedBy,
      reviewedByName: reviewedByName,
      adminResponse: adminResponse,
    );

void main() {
  final fixedNowUtc = DateTime.utc(2026, 12, 30, 6, 0); // 11:30 AM IST

  setUp(Get.reset);
  tearDown(Get.reset);

  group('LateArrivalBinding & Route Integration', () {
    test('registers and disposes cleanly', () {
      final repo = _FakeLateArrivalRepository();
      final ctrl = LateArrivalController(
        repository: repo,
        autoStartStreams: false,
      );
      LateArrivalBinding(
        repositoryOverride: repo,
        controllerOverride: ctrl,
      ).dependencies();

      expect(Get.isRegistered<LateArrivalDataRepository>(), isTrue);
      expect(Get.isRegistered<LateArrivalController>(), isTrue);

      LateArrivalBinding.dispose();

      expect(Get.isRegistered<LateArrivalController>(), isFalse);
      expect(Get.isRegistered<LateArrivalDataRepository>(), isFalse);
    });

    test('route and notification deep-link map late_arrival to index 10', () {
      expect(AppRoutes.forIndex(10), AppRoutes.lateArrivals);
      expect(AppRoutes.indexForRoute(AppRoutes.lateArrivals), 10);

      final notif = AppNotification(
        id: 'late_arrival_u1_2026-12',
        type: 'late_arrival',
        title: 'Late Arrival Message',
        description: 'Aarav: Traffic',
        time: 'Just now',
        isRead: false,
        targetPage: 'late_arrival_notices',
      );
      expect(notif.targetNavIndex, 10);

      final shell = ShellController(
        toastStream: const Stream<AppNotification>.empty(),
      );
      shell.routeNotification('late_arrival_notices', {'id': notif.id});
      expect(shell.selectedIndex.value, 10);
      expect(shell.pageTitle, 'Late Arrivals');
    });
  });

  group('LateArrivalIstUtils & Model Validation', () {
    test('formats UTC instants cleanly in IST (UTC+05:30)', () {
      // 2026-12-29 19:00 UTC == 2026-12-30 00:30 AM IST
      final instant = DateTime.utc(2026, 12, 29, 19, 0);
      expect(LateArrivalIstUtils.getIstDateKey(instant), '2026-12-30');
      expect(LateArrivalIstUtils.getIstMonthKey(instant), '2026-12');
      expect(
        LateArrivalIstUtils.formatIstDateTime(instant),
        '30 Dec 2026, 12:30 AM IST',
      );
      expect(
        LateArrivalIstUtils.formatDateKeyDisplay('2026-12-30'),
        '30 Dec 2026',
      );
    });

    test('validates rejection reason as mandatory non-whitespace', () {
      expect(
        LateArrivalNotice.validateAdminResponse(
          decision: LateArrivalStatus.rejected,
          response: '',
        ),
        isNotNull,
      );
      expect(
        LateArrivalNotice.validateAdminResponse(
          decision: LateArrivalStatus.rejected,
          response: '   \n\t  ',
        ),
        isNotNull,
      );
      expect(
        LateArrivalNotice.validateAdminResponse(
          decision: LateArrivalStatus.rejected,
          response: 'Please inform before 10:00 AM.',
        ),
        isNull,
      );
      expect(
        LateArrivalNotice.validateAdminResponse(
          decision: LateArrivalStatus.approved,
          response: '',
        ),
        isNull,
      );
      expect(
        LateArrivalNotice.validateAdminResponse(
          decision: LateArrivalStatus.approved,
          response: 'a' * 501,
        ),
        isNotNull,
      );
    });
  });

  group('LateArrivalController Logic & Authorization', () {
    test('includes all employees (no EXCLUDED_EMPLOYEE_IDS filtering)', () {
      final ctrl = LateArrivalController(
        repository: _FakeLateArrivalRepository(),
        autoStartStreams: false,
        currentUserUidProvider: () => 'adm-1',
        currentUserRoleProvider: () => 'admin',
        nowProvider: () => fixedNowUtc,
      );
      ctrl.onInit();
      ctrl.seedForTesting(
        notices: [
          _notice(
            id: 'u1_2026-12',
            uid: 'u1',
            empId: 'DDRP145',
            name: 'Employee One',
            status: 'Pending',
          ),
          _notice(
            id: 'u2_2026-12',
            uid: 'u2',
            empId: 'DDUS111',
            name: 'Employee Two',
            status: 'Pending',
          ),
        ],
      );

      expect(ctrl.allNotices.length, 2);
      expect(ctrl.pendingCount, 2);
    });

    test('All / Pending / Approved / Rejected / Today filters work and pendingCount stays global', () {
      final ctrl = LateArrivalController(
        repository: _FakeLateArrivalRepository(),
        autoStartStreams: false,
        currentUserUidProvider: () => 'adm-1',
        currentUserRoleProvider: () => 'admin',
        nowProvider: () => fixedNowUtc,
      );
      ctrl.onInit();
      ctrl.seedForTesting(
        notices: [
          _notice(
            id: 'u1_2026-12',
            uid: 'u1',
            empId: 'DD01',
            name: 'Aarav',
            dateKey: '2026-12-30',
            status: 'Pending',
          ),
          _notice(
            id: 'u2_2026-12',
            uid: 'u2',
            empId: 'DD02',
            name: 'Meera',
            dateKey: '2026-12-28',
            status: 'Approved',
            adminResponse: 'Noted',
          ),
          _notice(
            id: 'u3_2026-12',
            uid: 'u3',
            empId: 'DD03',
            name: 'Riya',
            dateKey: '2026-12-30',
            status: 'Rejected',
            adminResponse: 'Repeated late arrival',
          ),
        ],
      );

      expect(ctrl.pendingCount, 1);

      ctrl.setFilter(LateArrivalFilter.pending);
      expect(ctrl.filteredNotices.map((n) => n.id), ['u1_2026-12']);

      ctrl.setFilter(LateArrivalFilter.approved);
      expect(ctrl.filteredNotices.map((n) => n.id), ['u2_2026-12']);
      expect(ctrl.pendingCount, 1);

      ctrl.setFilter(LateArrivalFilter.rejected);
      expect(ctrl.filteredNotices.map((n) => n.id), ['u3_2026-12']);

      ctrl.setFilter(LateArrivalFilter.today);
      expect(
        ctrl.filteredNotices.map((n) => n.id),
        containsAll(['u1_2026-12', 'u3_2026-12']),
      );
      expect(ctrl.filteredNotices.length, 2);

      ctrl.setSearchQuery('Meera');
      expect(ctrl.filteredNotices, isEmpty);

      ctrl.resetFilters();
      expect(ctrl.filteredNotices.length, 3);
    });

    test('approve succeeds with optional response and prevents repeat review', () async {
      final repo = _FakeLateArrivalRepository();
      final ctrl = LateArrivalController(
        repository: repo,
        autoStartStreams: false,
        currentUserUidProvider: () => 'adm-1',
        currentUserNameProvider: () => 'Admin User',
        currentUserRoleProvider: () => 'admin',
        nowProvider: () => fixedNowUtc,
      );
      final target = _notice(
        id: 'u1_2026-12',
        uid: 'u1',
        empId: 'DD01',
        name: 'Aarav',
      );
      ctrl.seedForTesting(notices: [target]);

      final res = await ctrl.approveNotice(target, adminResponse: '   ');
      expect(res.ok, isTrue);
      expect(repo.calls.length, 1);
      expect(repo.calls.first.decision, 'Approved');
      expect(repo.calls.first.adminResponse, isNull);
      expect(repo.calls.first.actorUid, 'adm-1');
      expect(ctrl.allNotices.first.status, 'Approved');
      expect(ctrl.pendingCount, 0);

      // Repeat review must be blocked.
      final second = await ctrl.rejectNotice(
        ctrl.allNotices.first,
        reason: 'Changed mind',
      );
      expect(second.ok, isFalse);
      expect(repo.calls.length, 1);
    });

    test('reject enforces mandatory non-whitespace reason', () async {
      final repo = _FakeLateArrivalRepository();
      final ctrl = LateArrivalController(
        repository: repo,
        autoStartStreams: false,
        currentUserUidProvider: () => 'adm-1',
        currentUserRoleProvider: () => 'admin',
        nowProvider: () => fixedNowUtc,
      );
      final target = _notice(
        id: 'u1_2026-12',
        uid: 'u1',
        empId: 'DD01',
        name: 'Aarav',
      );
      ctrl.seedForTesting(notices: [target]);

      final emptyRes = await ctrl.rejectNotice(target, reason: '   ');
      expect(emptyRes.ok, isFalse);
      expect(repo.calls, isEmpty);

      final validRes = await ctrl.rejectNotice(
        target,
        reason: 'Repeatedly unscheduled late arrival.',
      );
      expect(validRes.ok, isTrue);
      expect(repo.calls.length, 1);
      expect(repo.calls.first.decision, 'Rejected');
      expect(
        repo.calls.first.adminResponse,
        'Repeatedly unscheduled late arrival.',
      );
    });

    test('enforces self-review policy (manager denied, admin allowed, employee denied)', () async {
      final repo = _FakeLateArrivalRepository();

      final mgrCtrl = LateArrivalController(
        repository: repo,
        autoStartStreams: false,
        currentUserUidProvider: () => 'mgr-1',
        currentUserRoleProvider: () => 'manager',
      );
      final ownNotice = _notice(
        id: 'mgr-1_2026-12',
        uid: 'mgr-1',
        empId: 'DDMG1',
        name: 'Manager Self',
      );
      mgrCtrl.seedForTesting(notices: [ownNotice]);
      expect(mgrCtrl.canReviewNotice(ownNotice), isFalse);
      final mgrRes = await mgrCtrl.approveNotice(ownNotice);
      expect(mgrRes.ok, isFalse);
      expect(mgrRes.message.toLowerCase(), contains('managers cannot'));

      final admCtrl = LateArrivalController(
        repository: repo,
        autoStartStreams: false,
        currentUserUidProvider: () => 'adm-1',
        currentUserRoleProvider: () => 'admin',
      );
      final admOwnNotice = _notice(
        id: 'adm-1_2026-12',
        uid: 'adm-1',
        empId: 'DDAD1',
        name: 'Admin Self',
      );
      admCtrl.seedForTesting(notices: [admOwnNotice]);
      expect(admCtrl.canReviewNotice(admOwnNotice), isTrue);
      final admRes = await admCtrl.approveNotice(admOwnNotice);
      expect(admRes.ok, isTrue);

      final empCtrl = LateArrivalController(
        repository: repo,
        autoStartStreams: false,
        currentUserUidProvider: () => 'emp-1',
        currentUserRoleProvider: () => 'employee',
      );
      expect(empCtrl.canReviewNotice(ownNotice), isFalse);
      final empRes = await empCtrl.approveNotice(ownNotice);
      expect(empRes.ok, isFalse);
    });

    test('double-tap protection blocks concurrent duplicate review calls', () async {
      final repo = _FakeLateArrivalRepository()
        ..pendingCompleter = Completer<void>();
      final ctrl = LateArrivalController(
        repository: repo,
        autoStartStreams: false,
        currentUserUidProvider: () => 'adm-1',
        currentUserRoleProvider: () => 'admin',
      );
      final target = _notice(
        id: 'u1_2026-12',
        uid: 'u1',
        empId: 'DD01',
        name: 'Aarav',
      );
      ctrl.seedForTesting(notices: [target]);

      final firstFuture = ctrl.approveNotice(target, adminResponse: 'OK');
      final secondRes = await ctrl.approveNotice(target, adminResponse: 'OK2');
      expect(secondRes.ok, isFalse);
      expect(secondRes.message.toLowerCase(), contains('already being processed'));

      repo.pendingCompleter!.complete();
      final firstRes = await firstFuture;
      expect(firstRes.ok, isTrue);
      expect(repo.calls.length, 1);
    });
  });

  group('LateArrivalNoticesScreen Widget States', () {
    Widget wrap(LateArrivalController ctrl, {Brightness brightness = Brightness.dark}) {
      return GetMaterialApp(
        theme: ThemeData(brightness: brightness),
        home: Scaffold(body: LateArrivalNoticesScreen(controller: ctrl)),
      );
    }

    testWidgets('renders loading, error+retry, and empty states', (tester) async {
      final ctrl = LateArrivalController(
        repository: _FakeLateArrivalRepository(),
        autoStartStreams: false,
      );

      ctrl.seedForTesting(loading: true, notices: []);
      await tester.pumpWidget(wrap(ctrl));
      expect(find.byType(LateArrivalNoticesScreen), findsOneWidget);

      ctrl.seedForTesting(loading: false, error: 'Network down', notices: []);
      await tester.pump();
      expect(find.text('Failed to load late arrival messages'), findsOneWidget);
      expect(find.text('Retry'), findsOneWidget);

      ctrl.seedForTesting(loading: false, error: null, notices: []);
      await tester.pump();
      expect(find.text('No Late Arrival Messages Found'), findsOneWidget);
    });

    testWidgets('renders Pending, Approved, Rejected cards and enforces mandatory reject reason', (tester) async {
      final repo = _FakeLateArrivalRepository();
      final ctrl = LateArrivalController(
        repository: repo,
        autoStartStreams: false,
        currentUserUidProvider: () => 'adm-1',
        currentUserRoleProvider: () => 'admin',
        nowProvider: () => fixedNowUtc,
      );
      ctrl.seedForTesting(
        notices: [
          _notice(
            id: 'u1_2026-12',
            uid: 'u1',
            empId: 'DD01',
            name: 'Aarav Sharma',
            message: 'Metro delay by 20 mins',
            status: 'Pending',
          ),
          _notice(
            id: 'u2_2026-12',
            uid: 'u2',
            empId: 'DD02',
            name: 'Meera Nair',
            message: 'Doctor appointment',
            status: 'Approved',
            reviewedBy: 'adm-1',
            reviewedByName: 'Admin User',
            reviewedAt: DateTime.utc(2026, 12, 30, 5, 0),
            adminResponse: 'Approved, stay safe.',
          ),
          _notice(
            id: 'u3_2026-12',
            uid: 'u3',
            empId: 'DD03',
            name: 'Riya Verma',
            message: 'Slept late',
            status: 'Rejected',
            reviewedBy: 'adm-1',
            reviewedByName: 'Admin User',
            reviewedAt: DateTime.utc(2026, 12, 30, 5, 10),
            adminResponse: 'Not a valid reason.',
          ),
        ],
      );

      await tester.pumpWidget(wrap(ctrl, brightness: Brightness.light));
      await tester.pump();

      expect(find.text('Aarav Sharma'), findsOneWidget);
      expect(find.text('DD01'), findsOneWidget);
      expect(find.text('Metro delay by 20 mins'), findsOneWidget);
      expect(find.text('Approved, stay safe.'), findsOneWidget);
      expect(find.text('Not a valid reason.'), findsOneWidget);

      // Only the Pending card shows Approve and Reject buttons.
      expect(find.text('Approve'), findsOneWidget);
      expect(find.text('Reject'), findsOneWidget);

      // Open Reject dialog and verify empty/whitespace submission is blocked.
      await tester.tap(find.text('Reject'));
      await tester.pumpAndSettle();
      expect(find.text('Reject Late Arrival Message'), findsOneWidget);

      final confirmReject = find.descendant(
        of: find.byType(Dialog),
        matching: find.text('Reject'),
      );
      await tester.tap(confirmReject);
      await tester.pump();
      expect(find.text('A rejection reason is required.'), findsOneWidget);
      expect(repo.calls, isEmpty);

      // Enter whitespace only -> still blocked.
      await tester.enterText(
        find.descendant(of: find.byType(Dialog), matching: find.byType(TextField)),
        '   ',
      );
      await tester.tap(confirmReject);
      await tester.pump();
      expect(find.text('A rejection reason is required.'), findsOneWidget);

      // Enter valid reason -> succeeds.
      await tester.enterText(
        find.descendant(of: find.byType(Dialog), matching: find.byType(TextField)),
        'Please notify earlier.',
      );
      await tester.tap(confirmReject);
      await tester.pumpAndSettle();
      expect(repo.calls.length, 1);
      expect(repo.calls.first.decision, 'Rejected');
      expect(repo.calls.first.adminResponse, 'Please notify earlier.');
    });

    testWidgets('hides review actions for unauthorized employee role', (tester) async {
      final ctrl = LateArrivalController(
        repository: _FakeLateArrivalRepository(),
        autoStartStreams: false,
        currentUserUidProvider: () => 'emp-1',
        currentUserRoleProvider: () => 'employee',
      );
      ctrl.seedForTesting(
        notices: [
          _notice(
            id: 'u2_2026-12',
            uid: 'u2',
            empId: 'DD02',
            name: 'Bob',
            status: 'Pending',
          ),
        ],
      );

      await tester.pumpWidget(wrap(ctrl));
      await tester.pump();

      expect(find.text('Approve'), findsNothing);
      expect(find.text('Reject'), findsNothing);
    });
  });
}
