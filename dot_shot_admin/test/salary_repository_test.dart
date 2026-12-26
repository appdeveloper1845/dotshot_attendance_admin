import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:dot_shot_admin/core/exceptions/app_exception.dart';
import 'package:dot_shot_admin/data/repositories/attendance_data_repository.dart';
import 'package:dot_shot_admin/data/repositories/salary_data_repository.dart';
import 'package:dot_shot_admin/features/attendance/bindings/attendance_binding.dart';
import 'package:dot_shot_admin/features/attendance/controllers/attendance_controller.dart';
import 'package:dot_shot_admin/features/attendance/controllers/salary_controller.dart';
import 'package:dot_shot_admin/features/attendance/models/salary_calculation.dart';
import 'package:dot_shot_admin/features/attendance/models/salary_record.dart';
import 'package:dot_shot_admin/models/attendance_record.dart';
import 'package:dot_shot_admin/models/employee.dart';

class _FakeAttendanceRepo extends AttendanceDataRepository {
  @override
  bool get hasFirestore => false;
}

class _InMemorySalaryRepo extends SalaryDataRepository {
  final Map<String, SalaryRecord> store = {};
  final List<SalaryRecord> archivedRevisions = [];
  int saveCalls = 0;
  String activeUid = 'admin-uid';

  _InMemorySalaryRepo() : super();

  @override
  bool get hasFirestore => false;

  @override
  String resolveActingUid() => activeUid;

  @override
  Future<SalaryRecord> savePayrollRecord({
    required SalaryRecord record,
    required String actorRole,
    required bool hasUnresolvedForgotCheckouts,
    SalaryRecord? existingRecord,
  }) async {
    if (!SalaryDataRepository.canManagePayroll(actorRole)) {
      throw AppException.permissionDenied('Admin only.');
    }
    if (resolveActingUid().isEmpty) {
      throw AppException.unauthenticated('Unauthenticated.');
    }
    if (record.isFinalized && hasUnresolvedForgotCheckouts) {
      throw AppException.validation('Unresolved Forgot Checkout.');
    }
    if (existingRecord != null && existingRecord.isFinalized) {
      throw AppException.validation('Finalized payroll is immutable.');
    }
    saveCalls++;
    store[record.id] = record;
    return record;
  }

  @override
  Future<SalaryRecord> reviseFinalizedRecord({
    required SalaryRecord existingFinalized,
    required SalaryRecord revisedRecord,
    required String reason,
    required String actorRole,
    required bool hasUnresolvedForgotCheckouts,
  }) async {
    if (!SalaryDataRepository.canManagePayroll(actorRole)) {
      throw AppException.permissionDenied('Admin only.');
    }
    if (reason.trim().length < 5) {
      throw AppException.validation('Revision reason required.');
    }
    archivedRevisions.add(existingFinalized);
    final updated = SalaryRecord.fromMap(revisedRecord.id, {
      ...revisedRecord.toFirestore(),
      'revisionNumber': existingFinalized.revisionNumber + 1,
      'revisionReason': reason.trim(),
    });
    store[updated.id] = updated;
    return updated;
  }
}

const _empA = Employee(
  uid: 'uid-a',
  id: 'DD01',
  name: 'Aarav Sharma',
  email: 'aarav@dotshot.in',
  department: 'Engineering',
  faceIdStatus: 'Registered',
  initials: 'AS',
);

const _empB = Employee(
  uid: 'uid-b',
  id: 'DD02',
  name: 'Meera Nair',
  email: 'meera@dotshot.in',
  department: 'Design',
  faceIdStatus: 'Registered',
  initials: 'MN',
);

void main() {
  setUp(Get.reset);
  tearDown(Get.reset);

  group('SalaryDataRepository Security & Validation Tests', () {
    test('16-18. role checks, acting UID checks, doc ID validation, and finalized immutability', () async {
      expect(SalaryDataRepository.canManagePayroll('admin'), isTrue);
      expect(SalaryDataRepository.canManagePayroll('super_admin'), isTrue);
      expect(SalaryDataRepository.canManagePayroll('manager'), isFalse);
      expect(SalaryDataRepository.canManagePayroll('employee'), isFalse);

      final calc = SalaryCalculator.calculate(
        SalaryCalculationInput(
          employeeUid: 'uid-a',
          employeeId: 'DD01',
          year: 2026,
          month: 12,
          monthlySalary: 30000,
          attendanceRecords: const [],
          leaveRequests: const [],
          adminLeaves: const [],
          todayIstKey: '2026-12-31',
        ),
      );
      final draft = SalaryRecord.fromCalculation(
        employeeUid: 'uid-a',
        employeeId: 'DD01',
        employeeName: 'Aarav Sharma',
        result: calc,
        status: SalaryRecordStatus.draft,
        actorUid: 'admin-uid',
      );

      expect(draft.id, 'uid-a_2026_12');

      final repo = SalaryDataRepository(authUidProvider: () => 'admin-uid');
      // Manager denied
      await expectLater(
        repo.savePayrollRecord(
          record: draft,
          actorRole: 'manager',
          hasUnresolvedForgotCheckouts: false,
        ),
        throwsA(isA<AppException>()),
      );

      // Missing auth UID denied
      final unauthRepo = SalaryDataRepository(authUidProvider: () => '');
      await expectLater(
        unauthRepo.savePayrollRecord(
          record: draft,
          actorRole: 'admin',
          hasUnresolvedForgotCheckouts: false,
        ),
        throwsA(isA<AppException>()),
      );

      // Mismatched deterministic doc ID denied
      final badId = SalaryRecord.fromMap('wrong_id', draft.toFirestore());
      await expectLater(
        repo.savePayrollRecord(
          record: badId,
          actorRole: 'admin',
          hasUnresolvedForgotCheckouts: false,
        ),
        throwsA(isA<AppException>()),
      );

      // Finalized record cannot be overwritten directly
      final finalized = SalaryRecord.fromCalculation(
        employeeUid: 'uid-a',
        employeeId: 'DD01',
        employeeName: 'Aarav Sharma',
        result: calc,
        status: SalaryRecordStatus.finalized,
        actorUid: 'admin-uid',
      );
      await expectLater(
        repo.savePayrollRecord(
          record: draft,
          actorRole: 'admin',
          hasUnresolvedForgotCheckouts: false,
          existingRecord: finalized,
        ),
        throwsA(isA<AppException>()),
      );
    });
  });

  group('SalaryController Lifecycle, Duplicate Prevention & Switching Tests', () {
    test('16, 17, 19. validates input, prevents duplicate saves, blocks finalized overwrite, handles revisions and switching', () async {
      final attCtrl = AttendanceController(
        repository: _FakeAttendanceRepo(),
        autoStartStreams: false,
        nowProvider: () => DateTime(2026, 12, 31),
      );
      attCtrl.onInit();
      attCtrl.seedForTesting(
        employees: const [_empA, _empB],
        selectedDate: DateTime(2026, 12, 20),
        records: [
          AttendanceRecord(
            id: 'DD01_2026-12-18',
            uid: 'uid-a',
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

      final salaryRepo = _InMemorySalaryRepo();
      final salaryCtrl = SalaryController(
        repository: salaryRepo,
        attendanceController: attCtrl,
        currentUserRoleProvider: () => 'admin',
        nowProvider: () => DateTime(2026, 12, 31),
      );
      salaryCtrl.onInit();

      // Switch to employee A
      attCtrl.selectEmployeeId('uid-a');
      expect(salaryCtrl.selectedEmployeeRx.value?.uid, 'uid-a');

      // Invalid salary rejected
      salaryCtrl.setMonthlySalaryInput('-500');
      expect(salaryCtrl.inputErrorRx.value, isNotNull);
      expect(salaryCtrl.calculationRx.value, isNull);

      // Valid salary calculates immediately
      salaryCtrl.setMonthlySalaryInput('27000');
      expect(salaryCtrl.calculationRx.value?.fullDays, 1);

      // Duplicate save guard when already saving
      salaryCtrl.isSaving.value = true;
      final dup = await salaryCtrl.saveRecord(SalaryRecordStatus.draft);
      expect(dup.ok, isFalse);
      salaryCtrl.isSaving.value = false;

      // Save Finalized succeeds
      final finRes = await salaryCtrl.saveRecord(SalaryRecordStatus.finalized);
      expect(finRes.ok, isTrue);
      expect(salaryCtrl.savedRecordRx.value?.isFinalized, isTrue);
      expect(salaryRepo.saveCalls, 1);

      // Direct overwrite after finalization is blocked
      final overwriteRes = await salaryCtrl.saveRecord(SalaryRecordStatus.draft);
      expect(overwriteRes.ok, isFalse);
      expect(salaryRepo.saveCalls, 1);

      // Controlled revision with reason succeeds and archives previous snapshot
      salaryCtrl.setMonthlySalaryInput('30000');
      final revShort = await salaryCtrl.reviseFinalized(reason: 'no');
      expect(revShort.ok, isFalse);
      final revOk = await salaryCtrl.reviseFinalized(
        reason: 'Updated base salary per HR approval letter',
      );
      expect(revOk.ok, isTrue);
      expect(salaryCtrl.savedRecordRx.value?.revisionNumber, 2);
      expect(salaryRepo.archivedRevisions.length, 1);

      // Switching employee clears previous employee's input & saved record
      attCtrl.selectEmployeeId('uid-b');
      expect(salaryCtrl.selectedEmployeeRx.value?.uid, 'uid-b');
      expect(salaryCtrl.monthlySalaryInputRx.value, isEmpty);
      expect(salaryCtrl.savedRecordRx.value, isNull);

      salaryCtrl.onClose();
      attCtrl.onClose();
    });

    test('SalaryBinding registers and disposes cleanly with AttendanceBinding', () {
      final attRepo = _FakeAttendanceRepo();
      final attCtrl = AttendanceController(
        repository: attRepo,
        autoStartStreams: false,
      );
      AttendanceBinding(
        repositoryOverride: attRepo,
        controllerOverride: attCtrl,
      ).dependencies();

      expect(Get.isRegistered<SalaryDataRepository>(), isTrue);
      expect(Get.isRegistered<SalaryController>(), isTrue);

      AttendanceBinding.dispose();
      expect(Get.isRegistered<SalaryController>(), isFalse);
      expect(Get.isRegistered<SalaryDataRepository>(), isFalse);
    });
  });
}
