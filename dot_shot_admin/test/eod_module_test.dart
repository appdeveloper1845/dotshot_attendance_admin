import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:dot_shot_admin/core/exceptions/app_exception.dart';
import 'package:dot_shot_admin/data/repositories/eod_data_repository.dart';
import 'package:dot_shot_admin/features/eod_reports/bindings/eod_report_binding.dart';
import 'package:dot_shot_admin/features/eod_reports/controllers/eod_report_controller.dart';
import 'package:dot_shot_admin/features/eod_reports/screens/eod_reports_screen.dart';
import 'package:dot_shot_admin/features/eod_reports/widgets/eod_detail_dialog.dart';
import 'package:dot_shot_admin/models/eod_report.dart';

class _FakeEodDataRepository extends EodDataRepository {
  final List<String> reviewedDocIds = [];

  @override
  bool get hasFirestore => false;

  @override
  Future<void> reviewReport({
    required String docId,
    required String actorUid,
    required String actorName,
    required String actorRole,
  }) async {
    if (!EodDataRepository.canReviewReports(actorRole)) {
      throw AppException.permissionDenied('Unauthorized');
    }
    reviewedDocIds.add(docId);
  }
}

EodReport _report({
  required String id,
  required String uid,
  required String empId,
  required String name,
  required String date,
  String project = 'ATTENDANCE',
  String description = 'Finished API integration',
  String? reviewedBy,
}) =>
    EodReport(
      id: id,
      userId: uid,
      employeeId: empId,
      employeeName: name,
      initials: EodReport.generateInitials(name),
      date: date,
      project: project,
      description: description,
      tasksCompleted: const ['Implemented repo', 'Wrote tests'],
      hoursWorked: '8.0 hrs',
      submittedTime: '06:30 PM',
      remark: 'Waiting on review',
      tomorrow: 'Deploy build',
      reviewedBy: reviewedBy,
      createdAt: DateTime.tryParse(date),
    );

void main() {
  setUp(Get.reset);
  tearDown(Get.reset);

  group('EodReportBinding & Lifecycle', () {
    test('registers and disposes cleanly', () {
      final repo = _FakeEodDataRepository();
      final ctrl = EodReportController(repository: repo, autoStartStreams: false);
      EodReportBinding(repositoryOverride: repo, controllerOverride: ctrl)
          .dependencies();

      expect(Get.isRegistered<EodDataRepository>(), isTrue);
      expect(Get.isRegistered<EodReportController>(), isTrue);

      EodReportBinding.dispose();

      expect(Get.isRegistered<EodReportController>(), isFalse);
      expect(Get.isRegistered<EodDataRepository>(), isFalse);
    });
  });

  group('EodReportController Filtering, Month Navigation & Review', () {
    test('filters strictly by selected month and daily date', () {
      final ctrl = EodReportController(
        repository: _FakeEodDataRepository(),
        autoStartStreams: false,
        initialMonth: DateTime(2026, 12),
      );
      ctrl.onInit();
      ctrl.seedForTesting(
        reports: [
          _report(
            id: 'r1',
            uid: 'u1',
            empId: 'DD01',
            name: 'Aarav',
            date: '2026-12-24',
          ),
          _report(
            id: 'r2',
            uid: 'u2',
            empId: 'DD02',
            name: 'Meera',
            date: '2026-12-20',
          ),
          _report(
            id: 'r3',
            uid: 'u1',
            empId: 'DD01',
            name: 'Aarav',
            date: '2026-11-30',
          ),
        ],
      );

      // December 2026 has ONLY r1 and r2 (fixes nonfunctional month filter!)
      expect(ctrl.filteredReports.map((r) => r.id).toList(), ['r1', 'r2']);

      // Daily date filter narrows to r1
      ctrl.setDailyDateFilter('2026-12-24');
      expect(ctrl.filteredReports.map((r) => r.id).toList(), ['r1']);

      // Navigating to previous month clears day filter and shows November report
      ctrl.previousMonth();
      expect(ctrl.selectedMonthKey, '2026-11');
      expect(ctrl.selectedDateFilter.value, isNull);
      expect(ctrl.filteredReports.map((r) => r.id).toList(), ['r3']);

      // Navigating forward returns to December
      ctrl.nextMonth();
      expect(ctrl.selectedMonthKey, '2026-12');
      expect(ctrl.filteredReports.length, 2);
    });

    test('reviewReport enforces role and preserves original report content',
        () async {
      final repo = _FakeEodDataRepository();
      final employeeCtrl = EodReportController(
        repository: repo,
        autoStartStreams: false,
        initialMonth: DateTime(2026, 12),
        currentUserUidProvider: () => 'emp-1',
        currentUserNameProvider: () => 'Worker',
        currentUserRoleProvider: () => 'employee',
      );
      employeeCtrl.onInit();
      final original = _report(
        id: 'r1',
        uid: 'u1',
        empId: 'DD01',
        name: 'Aarav',
        date: '2026-12-24',
        description: 'Original employee summary',
      );
      employeeCtrl.seedForTesting(reports: [original]);

      final denied = await employeeCtrl.reviewReport(original);
      expect(denied.ok, isFalse);
      expect(repo.reviewedDocIds, isEmpty);

      final adminCtrl = EodReportController(
        repository: repo,
        autoStartStreams: false,
        initialMonth: DateTime(2026, 12),
        currentUserUidProvider: () => 'adm-1',
        currentUserNameProvider: () => 'Virendra',
        currentUserRoleProvider: () => 'admin',
      );
      adminCtrl.onInit();
      adminCtrl.seedForTesting(reports: [original]);

      final approved = await adminCtrl.reviewReport(original);
      expect(approved.ok, isTrue);
      expect(repo.reviewedDocIds, ['r1']);

      final updated = adminCtrl.allReports.first;
      expect(updated.isReviewed, isTrue);
      expect(updated.reviewedBy, 'Virendra');
      expect(updated.description, 'Original employee summary');
      expect(updated.employeeId, 'DD01');
      expect(updated.tasksCompleted, const ['Implemented repo', 'Wrote tests']);

      // Repeated review is blocked
      final repeat = await adminCtrl.reviewReport(updated);
      expect(repeat.ok, isFalse);
    });
  });

  group('EOD Reports UI & Responsive Layout', () {
    testWidgets('EodDetailDialog shows review action and original fields',
        (tester) async {
      var called = false;
      final report = _report(
        id: 'r1',
        uid: 'u1',
        empId: 'DD01',
        name: 'Aarav Sharma',
        date: '2026-12-24',
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData.dark(),
          home: Scaffold(
            body: EodDetailDialog(
              report: report,
              canReview: true,
              onReview: () async {
                called = true;
                return (ok: true, message: 'Reviewed');
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Mark as Reviewed'), findsOneWidget);
      expect(find.text('Waiting on review'), findsOneWidget);
      expect(find.text('Deploy build'), findsOneWidget);

      await tester.ensureVisible(find.text('Mark as Reviewed'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Mark as Reviewed'));
      await tester.pumpAndSettle();
      expect(called, isTrue);
    });

    for (final width in [390.0, 800.0, 1920.0]) {
      testWidgets('EodReportsScreen renders cleanly at ${width.toInt()}px',
          (tester) async {
        tester.view.physicalSize = Size(width, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final ctrl = EodReportController(
          repository: _FakeEodDataRepository(),
          autoStartStreams: false,
          initialMonth: DateTime(2026, 12),
        );
        ctrl.onInit();
        ctrl.seedForTesting(
          reports: [
            _report(
              id: 'r1',
              uid: 'u1',
              empId: 'DD01',
              name: 'Aarav Sharma',
              date: '2026-12-24',
            ),
            _report(
              id: 'r2',
              uid: 'u2',
              empId: 'DD02',
              name: 'Meera Nair',
              date: '2026-12-22',
              reviewedBy: 'Admin',
            ),
          ],
        );

        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeData.dark(),
            home: Scaffold(body: EodReportsScreen(controller: ctrl)),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Aarav Sharma'), findsOneWidget);
        expect(find.text('Meera Nair'), findsOneWidget);
        expect(find.text('Reviewed'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }
  });
}
