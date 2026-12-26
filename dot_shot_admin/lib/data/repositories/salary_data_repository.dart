import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import '../../core/constants/app_constants.dart';
import '../../core/exceptions/app_exception.dart';
import '../../core/services/logger_service.dart';
import '../../features/attendance/models/salary_calculation.dart';
import '../../features/attendance/models/salary_record.dart';

/// Stateless Firestore repository for strictly admin-only monthly payroll
/// records in `payroll_records/{employeeUid}_{YYYY_MM}`.
///
/// Security guarantees:
/// - Only administrators (`admin` / `super_admin`) may read, save, finalize,
///   or revise payroll records. Managers and employees are denied.
/// - Acting UID is derived from Firebase Authentication (or an explicit
///   test-only override) — never from UI form input.
/// - Finalized records can NEVER be silently overwritten; revisions require
///   an explicit non-empty reason and write an immutable audit entry to
///   `payroll_records/{docId}/revisions`.
/// - Salary amounts are never written to logs.
class SalaryDataRepository {
  final FirebaseFirestore? _firestoreOverride;
  final String Function()? _authUidOverride;

  SalaryDataRepository({
    FirebaseFirestore? firestore,
    String Function()? authUidProvider,
  })  : _firestoreOverride = firestore,
        _authUidOverride = authUidProvider;

  FirebaseFirestore? get _firestore =>
      _firestoreOverride ??
      (Firebase.apps.isNotEmpty ? FirebaseFirestore.instance : null);

  bool get hasFirestore => _firestore != null;

  /// Strictly admin-only payroll access policy.
  static bool canManagePayroll(String? role) {
    final r = (role ?? '').toLowerCase().trim();
    return r == AppConstants.roleAdmin || r == 'super_admin';
  }

  /// Derives the verified acting UID from Firebase Auth (or test override).
  String resolveActingUid() {
    if (_authUidOverride != null) {
      return _authUidOverride().trim();
    }
    if (Firebase.apps.isNotEmpty) {
      return FirebaseAuth.instance.currentUser?.uid.trim() ?? '';
    }
    return '';
  }

  /// Watches a single deterministic payroll record `{employeeUid}_{YYYY_MM}`.
  Stream<SalaryRecord?>? watchPayrollRecord({
    required String employeeUid,
    required int year,
    required int month,
  }) {
    final fs = _firestore;
    final uid = employeeUid.trim();
    if (fs == null || uid.isEmpty) return null;

    final docId = SalaryCalculator.buildDocumentId(
      employeeUid: uid,
      year: year,
      month: month,
    );
    return fs
        .collection(AppConstants.colPayroll)
        .doc(docId)
        .snapshots()
        .map((snap) => snap.exists ? SalaryRecord.fromFirestore(snap) : null);
  }

  /// Fetches a single deterministic payroll record once.
  Future<SalaryRecord?> fetchPayrollRecord({
    required String employeeUid,
    required int year,
    required int month,
    required String actorRole,
  }) async {
    _assertAdminRole(actorRole);
    final fs = _firestore;
    final uid = employeeUid.trim();
    if (fs == null || uid.isEmpty) return null;

    final docId = SalaryCalculator.buildDocumentId(
      employeeUid: uid,
      year: year,
      month: month,
    );

    try {
      final snap = await fs.collection(AppConstants.colPayroll).doc(docId).get();
      if (!snap.exists) return null;
      return SalaryRecord.fromFirestore(snap);
    } catch (e) {
      LoggerService.error('SalaryRepo', 'Failed to fetch payroll record', e);
      rethrow;
    }
  }

  /// Validates and saves a Draft, Calculated, or Finalized payroll snapshot.
  ///
  /// Throws [AppException.permissionDenied] for non-admin actors,
  /// [AppException.validation] for invalid inputs or unresolved Forgot Checkouts
  /// during finalization, and refuses to overwrite an existing Finalized record
  /// without calling [reviseFinalizedRecord].
  Future<SalaryRecord> savePayrollRecord({
    required SalaryRecord record,
    required String actorRole,
    required bool hasUnresolvedForgotCheckouts,
    SalaryRecord? existingRecord,
  }) async {
    _assertAdminRole(actorRole);
    final actorUid = _requireVerifiedActorUid();
    _validateRecordIdentity(record);

    if (record.monthlySalaryPaise <= 0) {
      throw AppException.validation(
        'Monthly base salary must be a number greater than zero.',
      );
    }

    if (record.isFinalized && hasUnresolvedForgotCheckouts) {
      throw AppException.validation(
        'Resolve all Forgot Checkout records before finalizing payroll.',
      );
    }

    if (existingRecord != null && existingRecord.isFinalized) {
      throw AppException.validation(
        'This payroll record is Finalized. Use the controlled revision workflow with a reason to make changes.',
      );
    }

    final fs = _firestore;
    if (fs == null) {
      throw AppException.network(
        'Database unavailable. Payroll record was not saved.',
      );
    }

    final docRef = fs.collection(AppConstants.colPayroll).doc(record.id);

    try {
      // Server-side state check prevents silent overwrites of finalized docs
      // across concurrent admin sessions.
      await fs.runTransaction((tx) async {
        final serverSnap = await tx.get(docRef);
        final isCreate = !serverSnap.exists;
        if (!isCreate) {
          final serverStatus = SalaryRecordStatus.fromString(
            serverSnap.data()?['status']?.toString(),
          );
          if (serverStatus == SalaryRecordStatus.finalized) {
            throw AppException.validation(
              'Payroll record was already Finalized. Use controlled revision to update it.',
            );
          }
        }

        final serverCreatedBy = serverSnap.exists
            ? (serverSnap.data()?['createdByUid']?.toString().trim() ?? '')
            : '';

        final safeRecord = SalaryRecord(
          id: record.id,
          employeeUid: record.employeeUid,
          employeeId: record.employeeId,
          employeeName: record.employeeName,
          year: record.year,
          month: record.month,
          payrollMonthKey: record.payrollMonthKey,
          monthlySalaryPaise: record.monthlySalaryPaise,
          totalWorkingDays: record.totalWorkingDays,
          fullDays: record.fullDays,
          halfDays: record.halfDays,
          absentDays: record.absentDays,
          approvedUnpaidLeaveDays: record.approvedUnpaidLeaveDays,
          pendingLeaveDays: record.pendingLeaveDays,
          holidayDays: record.holidayDays,
          weeklyOffDays: record.weeklyOffDays,
          upcomingWorkingDays: record.upcomingWorkingDays,
          unresolvedForgotCheckoutDays: record.unresolvedForgotCheckoutDays,
          resolvedForgotCheckouts: record.resolvedForgotCheckouts,
          payableHalfUnits: record.payableHalfUnits,
          perDaySalaryPaise: record.perDaySalaryPaise,
          totalDeductionsPaise: record.totalDeductionsPaise,
          finalSalaryPaise: record.finalSalaryPaise,
          status: record.status,
          calculationVersion: record.calculationVersion,
          revisionNumber: record.revisionNumber,
          revisionReason: record.revisionReason,
          createdByUid: isCreate
              ? actorUid
              : (serverCreatedBy.isNotEmpty ? serverCreatedBy : actorUid),
          updatedByUid: actorUid,
          finalizedByUid: record.isFinalized ? actorUid : null,
        );

        final payload = safeRecord.toFirestore(isCreate: isCreate);
        if (!isCreate && serverSnap.data()?['createdAt'] != null) {
          payload['createdAt'] = serverSnap.data()!['createdAt'];
        }
        tx.set(docRef, payload);
      });

      LoggerService.info(
        'SalaryRepo',
        'Saved ${record.status.label} payroll record ${LoggerService.redact(record.id)}.',
      );
      return SalaryRecord(
        id: record.id,
        employeeUid: record.employeeUid,
        employeeId: record.employeeId,
        employeeName: record.employeeName,
        year: record.year,
        month: record.month,
        payrollMonthKey: record.payrollMonthKey,
        monthlySalaryPaise: record.monthlySalaryPaise,
        totalWorkingDays: record.totalWorkingDays,
        fullDays: record.fullDays,
        halfDays: record.halfDays,
        absentDays: record.absentDays,
        approvedUnpaidLeaveDays: record.approvedUnpaidLeaveDays,
        pendingLeaveDays: record.pendingLeaveDays,
        holidayDays: record.holidayDays,
        weeklyOffDays: record.weeklyOffDays,
        upcomingWorkingDays: record.upcomingWorkingDays,
        unresolvedForgotCheckoutDays: record.unresolvedForgotCheckoutDays,
        resolvedForgotCheckouts: record.resolvedForgotCheckouts,
        payableHalfUnits: record.payableHalfUnits,
        perDaySalaryPaise: record.perDaySalaryPaise,
        totalDeductionsPaise: record.totalDeductionsPaise,
        finalSalaryPaise: record.finalSalaryPaise,
        status: record.status,
        calculationVersion: record.calculationVersion,
        revisionNumber: record.revisionNumber,
        revisionReason: record.revisionReason,
        createdByUid: existingRecord?.createdByUid ?? actorUid,
        updatedByUid: actorUid,
        createdAt: existingRecord?.createdAt ?? DateTime.now(),
        updatedAt: DateTime.now(),
        finalizedAt: record.isFinalized ? DateTime.now() : null,
        finalizedByUid: record.isFinalized ? actorUid : null,
      );
    } catch (e) {
      if (e is AppException) rethrow;
      LoggerService.error('SalaryRepo', 'Failed to save payroll record', e);
      rethrow;
    }
  }

  /// Controlled revision workflow for an already-Finalized payroll record.
  ///
  /// Requires a non-empty audit [reason], increments `revisionNumber`, archives
  /// the prior snapshot immutably inside `revisions/{rev_N}`, and writes the
  /// new record atomically inside a transaction.
  Future<SalaryRecord> reviseFinalizedRecord({
    required SalaryRecord existingFinalized,
    required SalaryRecord revisedRecord,
    required String reason,
    required String actorRole,
    required bool hasUnresolvedForgotCheckouts,
  }) async {
    _assertAdminRole(actorRole);
    final actorUid = _requireVerifiedActorUid();
    _validateRecordIdentity(revisedRecord);

    if (!existingFinalized.isFinalized) {
      throw AppException.validation(
        'Controlled revision applies only to Finalized payroll records.',
      );
    }
    final cleanReason = reason.trim();
    if (cleanReason.length < 5) {
      throw AppException.validation(
        'Please provide a revision reason (at least 5 characters).',
      );
    }
    if (revisedRecord.monthlySalaryPaise <= 0) {
      throw AppException.validation(
        'Monthly base salary must be a number greater than zero.',
      );
    }
    if (revisedRecord.isFinalized && hasUnresolvedForgotCheckouts) {
      throw AppException.validation(
        'Resolve all Forgot Checkout records before re-finalizing payroll.',
      );
    }

    final fs = _firestore;
    if (fs == null) {
      throw AppException.network(
        'Database unavailable. Payroll revision was not saved.',
      );
    }

    final docRef = fs.collection(AppConstants.colPayroll).doc(revisedRecord.id);
    late int nextRevision;

    try {
      await fs.runTransaction((tx) async {
        final serverSnap = await tx.get(docRef);
        if (!serverSnap.exists) {
          throw AppException.validation(
            'Existing finalized payroll record was not found.',
          );
        }
        final serverData = serverSnap.data() ?? const {};
        final currentRev = (serverData['revisionNumber'] as num?)?.toInt() ?? 1;
        nextRevision = currentRev + 1;

        // Archive previous snapshot immutably before updating.
        final archiveRef = docRef
            .collection(AppConstants.colPayrollRevisions)
            .doc('rev_$currentRev');
        tx.set(archiveRef, {
          ...serverData,
          'archivedRevisionNumber': currentRev,
          'supersededByUid': actorUid,
          'supersededReason': cleanReason,
          'archivedAt': FieldValue.serverTimestamp(),
        });

        final nextDoc = SalaryRecord(
          id: revisedRecord.id,
          employeeUid: existingFinalized.employeeUid,
          employeeId: revisedRecord.employeeId,
          employeeName: revisedRecord.employeeName,
          year: existingFinalized.year,
          month: existingFinalized.month,
          payrollMonthKey: existingFinalized.payrollMonthKey,
          monthlySalaryPaise: revisedRecord.monthlySalaryPaise,
          totalWorkingDays: revisedRecord.totalWorkingDays,
          fullDays: revisedRecord.fullDays,
          halfDays: revisedRecord.halfDays,
          absentDays: revisedRecord.absentDays,
          approvedUnpaidLeaveDays: revisedRecord.approvedUnpaidLeaveDays,
          pendingLeaveDays: revisedRecord.pendingLeaveDays,
          holidayDays: revisedRecord.holidayDays,
          weeklyOffDays: revisedRecord.weeklyOffDays,
          upcomingWorkingDays: revisedRecord.upcomingWorkingDays,
          unresolvedForgotCheckoutDays:
              revisedRecord.unresolvedForgotCheckoutDays,
          resolvedForgotCheckouts: revisedRecord.resolvedForgotCheckouts,
          payableHalfUnits: revisedRecord.payableHalfUnits,
          perDaySalaryPaise: revisedRecord.perDaySalaryPaise,
          totalDeductionsPaise: revisedRecord.totalDeductionsPaise,
          finalSalaryPaise: revisedRecord.finalSalaryPaise,
          status: revisedRecord.status,
          calculationVersion: revisedRecord.calculationVersion,
          revisionNumber: nextRevision,
          revisionReason: cleanReason,
          createdByUid:
              (serverData['createdByUid']?.toString().trim().isNotEmpty == true)
                  ? serverData['createdByUid'].toString().trim()
                  : actorUid,
          updatedByUid: actorUid,
          finalizedByUid: revisedRecord.isFinalized ? actorUid : null,
        );

        final payload = nextDoc.toFirestore(isCreate: false)
          ..['previousRevisionNumber'] = currentRev
          ..['revisionReason'] = cleanReason;
        if (serverData['createdAt'] != null) {
          payload['createdAt'] = serverData['createdAt'];
        }
        tx.set(docRef, payload);
      });

      LoggerService.info(
        'SalaryRepo',
        'Recorded payroll revision #$nextRevision for ${LoggerService.redact(revisedRecord.id)}.',
      );

      return SalaryRecord(
        id: revisedRecord.id,
        employeeUid: existingFinalized.employeeUid,
        employeeId: revisedRecord.employeeId,
        employeeName: revisedRecord.employeeName,
        year: existingFinalized.year,
        month: existingFinalized.month,
        payrollMonthKey: existingFinalized.payrollMonthKey,
        monthlySalaryPaise: revisedRecord.monthlySalaryPaise,
        totalWorkingDays: revisedRecord.totalWorkingDays,
        fullDays: revisedRecord.fullDays,
        halfDays: revisedRecord.halfDays,
        absentDays: revisedRecord.absentDays,
        approvedUnpaidLeaveDays: revisedRecord.approvedUnpaidLeaveDays,
        pendingLeaveDays: revisedRecord.pendingLeaveDays,
        holidayDays: revisedRecord.holidayDays,
        weeklyOffDays: revisedRecord.weeklyOffDays,
        upcomingWorkingDays: revisedRecord.upcomingWorkingDays,
        unresolvedForgotCheckoutDays:
            revisedRecord.unresolvedForgotCheckoutDays,
        resolvedForgotCheckouts: revisedRecord.resolvedForgotCheckouts,
        payableHalfUnits: revisedRecord.payableHalfUnits,
        perDaySalaryPaise: revisedRecord.perDaySalaryPaise,
        totalDeductionsPaise: revisedRecord.totalDeductionsPaise,
        finalSalaryPaise: revisedRecord.finalSalaryPaise,
        status: revisedRecord.status,
        calculationVersion: revisedRecord.calculationVersion,
        revisionNumber: nextRevision,
        revisionReason: cleanReason,
        createdByUid: existingFinalized.createdByUid,
        updatedByUid: actorUid,
        createdAt: existingFinalized.createdAt,
        updatedAt: DateTime.now(),
        finalizedAt: revisedRecord.isFinalized ? DateTime.now() : null,
        finalizedByUid: revisedRecord.isFinalized ? actorUid : null,
      );
    } catch (e) {
      if (e is AppException) rethrow;
      LoggerService.error('SalaryRepo', 'Failed to revise payroll record', e);
      rethrow;
    }
  }

  void _assertAdminRole(String role) {
    if (!canManagePayroll(role)) {
      throw AppException.permissionDenied(
        'Access Denied: Only administrators can view, calculate, or modify employee salary records.',
      );
    }
  }

  String _requireVerifiedActorUid() {
    final uid = resolveActingUid();
    if (uid.isEmpty) {
      throw AppException.unauthenticated(
        'Cannot modify payroll without a verified administrator session.',
      );
    }
    return uid;
  }

  void _validateRecordIdentity(SalaryRecord record) {
    if (record.employeeUid.trim().isEmpty) {
      throw AppException.validation('Employee UID is required for payroll.');
    }
    final expectedId = SalaryCalculator.buildDocumentId(
      employeeUid: record.employeeUid,
      year: record.year,
      month: record.month,
    );
    if (record.id != expectedId) {
      throw AppException.validation(
        'Payroll document identity mismatch.',
      );
    }
  }
}
