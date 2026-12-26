import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:dot_shot_admin/core/exceptions/app_exception.dart';
import 'package:dot_shot_admin/data/repositories/leave_data_repository.dart';
import 'package:dot_shot_admin/features/leave_requests/bindings/leave_binding.dart';
import 'package:dot_shot_admin/features/leave_requests/controllers/leave_controller.dart';
import 'package:dot_shot_admin/features/leave_requests/screens/leave_requests_screen.dart';
import 'package:dot_shot_admin/models/leave_request.dart';

class _FakeLeaveDataRepository extends LeaveDataRepository {
  final List<({String id, String decision, String targetUid, String remarks})>
      decisions = [];

  @override
  bool get hasFirestore => false;

  @override
  Future<void> processDecision({
    required LeaveRequest request,
    required String decision,
    required String actorUid,
    required String actorName,
    required String actorRole,
    String? adminRemarks,
  }) async {
    if (!LeaveDataRepository.canProcessLeaves(actorRole)) {
      throw AppException.permissionDenied('Unauthorized');
    }
    if (!request.isPending) {
      throw AppException.validation('Already ${request.status}');
    }
    decisions.add((
      id: request.id,
      decision: decision,
      targetUid: request.userId ?? '',
      remarks: adminRemarks ?? '',
    ));
  }
}

LeaveRequest _req({
  required String id,
  required String userId,
  required String empId,
  required String name,
  String leaveType = 'Sick Leave',
  String status = 'Pending',
  String reason = 'Health',
}) =>
    LeaveRequest(
      id: id,
      userId: userId,
      employeeId: empId,
      employeeName: name,
      initials: LeaveRequest.generateInitials(name),
      leaveType: leaveType,
      date: '2026-12-26',
      selectedDates: const ['2026-12-26'],
      dateRange: '26 Dec 2026',
      duration: '1 Day',
      reason: reason,
      status: status,
      appliedTime: '1h ago',
      appliedAt: DateTime(2026, 12, 25, 10, 0),
    );

void main() {
  setUp(Get.reset);
  tearDown(Get.reset);

  group('LeaveBinding & Lifecycle', () {
    test('registers and disposes cleanly', () {
      final repo = _FakeLeaveDataRepository();
      final ctrl = LeaveController(repository: repo, autoStartStreams: false);
      LeaveBinding(repositoryOverride: repo, controllerOverride: ctrl).dependencies();

      expect(Get.isRegistered<LeaveDataRepository>(), isTrue);
      expect(Get.isRegistered<LeaveController>(), isTrue);

      LeaveBinding.dispose();

      expect(Get.isRegistered<LeaveController>(), isFalse);
      expect(Get.isRegistered<LeaveDataRepository>(), isFalse);
    });
  });

  group('LeaveController Business Logic & Security', () {
    test('pendingCount always reflects ALL requests regardless of active filter', () {
      final ctrl = LeaveController(
        repository: _FakeLeaveDataRepository(),
        autoStartStreams: false,
        currentUserUidProvider: () => 'adm-1',
        currentUserNameProvider: () => 'Admin',
        currentUserRoleProvider: () => 'admin',
      );
      ctrl.onInit();
      ctrl.seedForTesting(
        requests: [
          _req(id: '1', userId: 'u1', empId: 'DD01', name: 'Aarav', status: 'Pending'),
          _req(id: '2', userId: 'u2', empId: 'DD02', name: 'Meera', status: 'Pending', leaveType: 'Emergency Leave'),
          _req(id: '3', userId: 'u3', empId: 'DD03', name: 'Riya', status: 'Approved', leaveType: 'Half Day Leave'),
        ],
      );

      expect(ctrl.pendingCount, 2);
      expect(ctrl.availableLeaveTypes, containsAll(['Sick Leave', 'Emergency Leave', 'Half Day Leave']));

      // Filter to Approved -> filtered list has 1, pendingCount MUST remain 2!
      ctrl.setStatusFilter('Approved');
      expect(ctrl.filteredRequests.length, 1);
      expect(ctrl.pendingCount, 2);

      // Reset filters
      ctrl.resetFilters();
      expect(ctrl.filteredRequests.length, 3);
    });

    test('approves pending request, blocks repeat decision, targets correct userId', () async {
      final repo = _FakeLeaveDataRepository();
      final ctrl = LeaveController(
        repository: repo,
        autoStartStreams: false,
        currentUserUidProvider: () => 'adm-1',
        currentUserNameProvider: () => 'Admin',
        currentUserRoleProvider: () => 'admin',
      );
      ctrl.onInit();
      final pending = _req(id: 'lr-1', userId: 'auth-u1', empId: 'DD01', name: 'Aarav');
      ctrl.seedForTesting(requests: [pending]);

      final res1 = await ctrl.approveRequest(pending, adminRemarks: 'Approved');
      expect(res1.ok, isTrue);
      expect(repo.decisions.length, 1);
      expect(repo.decisions.first.targetUid, 'auth-u1');
      expect(repo.decisions.first.decision, 'Approved');

      // Re-approving updated request must be blocked (no duplicate notification!)
      final updated = ctrl.allRequests.first;
      final res2 = await ctrl.approveRequest(updated);
      expect(res2.ok, isFalse);
      expect(repo.decisions.length, 1);
    });

    test('prevents unauthorized employee role from approving or rejecting', () async {
      final repo = _FakeLeaveDataRepository();
      final empCtrl = LeaveController(
        repository: repo,
        autoStartStreams: false,
        currentUserUidProvider: () => 'emp-1',
        currentUserNameProvider: () => 'Employee',
        currentUserRoleProvider: () => 'employee',
      );
      empCtrl.onInit();
      final pending = _req(id: 'lr-2', userId: 'u2', empId: 'DD02', name: 'Meera');
      empCtrl.seedForTesting(requests: [pending]);

      expect(empCtrl.canProcessLeaves, isFalse);
      final res = await empCtrl.rejectRequest(pending);
      expect(res.ok, isFalse);
      expect(repo.decisions, isEmpty);
    });
  });

  group('LeaveRequestsScreen Responsive & Error Tests', () {
    testWidgets('renders cleanly at 390px, 800px, and 1920px', (tester) async {
      final ctrl = LeaveController(
        repository: _FakeLeaveDataRepository(),
        autoStartStreams: false,
        currentUserUidProvider: () => 'adm-1',
        currentUserNameProvider: () => 'Admin',
        currentUserRoleProvider: () => 'admin',
      );
      ctrl.onInit();
      ctrl.seedForTesting(
        requests: [
          _req(id: 'lr-1', userId: 'u1', empId: 'DD01', name: 'Aarav Patel'),
        ],
      );

      for (final size in const [Size(390, 844), Size(800, 1024), Size(1920, 1080)]) {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        await tester.pumpWidget(
          MaterialApp(home: Scaffold(body: LeaveRequestsScreen(controller: ctrl))),
        );
        await tester.pumpAndSettle();
        final err = tester.takeException();
        expect(err, isNull, reason: 'Overflow/error at $size: $err');
        expect(find.text('Aarav Patel'), findsOneWidget);
      }
    });

    testWidgets('renders retryable error state when stream fails', (tester) async {
      final ctrl = LeaveController(
        repository: _FakeLeaveDataRepository(),
        autoStartStreams: false,
      );
      ctrl.seedForTesting(requests: [], error: 'Network error');

      await tester.pumpWidget(
        MaterialApp(home: Scaffold(body: LeaveRequestsScreen(controller: ctrl))),
      );
      await tester.pumpAndSettle();
      expect(find.text('Failed to load leave requests'), findsOneWidget);
      expect(find.text('Retry'), findsOneWidget);
    });
  });
}
