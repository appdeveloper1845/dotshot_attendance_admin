import 'package:cloud_firestore/cloud_firestore.dart';
import '../../../core/services/firestore_service.dart';
import 'salary_calculation.dart';

/// Lifecycle states for a monthly payroll record.
enum SalaryRecordStatus {
  draft,
  calculated,
  finalized;

  String get label {
    switch (this) {
      case SalaryRecordStatus.draft:
        return 'Draft';
      case SalaryRecordStatus.calculated:
        return 'Calculated';
      case SalaryRecordStatus.finalized:
        return 'Finalized';
    }
  }

  static SalaryRecordStatus fromString(String? raw) {
    switch ((raw ?? '').trim().toLowerCase()) {
      case 'finalized':
        return SalaryRecordStatus.finalized;
      case 'calculated':
        return SalaryRecordStatus.calculated;
      default:
        return SalaryRecordStatus.draft;
    }
  }
}

/// Persisted snapshot of an employee's monthly payroll calculation.
///
/// Document identity: `{employeeUid}_{YYYY_MM}` in `payroll_records`.
/// Stores a complete calculation snapshot so finalized payroll never shifts
/// silently when future attendance or employee records change.
class SalaryRecord {
  final String id; // {employeeUid}_{YYYY_MM}
  final String employeeUid;
  final String employeeId;
  final String employeeName;
  final int year;
  final int month;
  final String payrollMonthKey; // YYYY_MM
  final int monthlySalaryPaise;
  final int totalWorkingDays;
  final int fullDays;
  final int halfDays;
  final int absentDays;
  final int approvedUnpaidLeaveDays;
  final int pendingLeaveDays;
  final int holidayDays;
  final int weeklyOffDays;
  final int upcomingWorkingDays;
  final int unresolvedForgotCheckoutDays;
  final Map<String, SalaryDayResolution> resolvedForgotCheckouts;
  final int payableHalfUnits;
  final int perDaySalaryPaise;
  final int totalDeductionsPaise;
  final int finalSalaryPaise;
  final SalaryRecordStatus status;
  final int calculationVersion;
  final int revisionNumber;
  final String? revisionReason;
  final String createdByUid;
  final String updatedByUid;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final DateTime? finalizedAt;
  final String? finalizedByUid;

  const SalaryRecord({
    required this.id,
    required this.employeeUid,
    required this.employeeId,
    required this.employeeName,
    required this.year,
    required this.month,
    required this.payrollMonthKey,
    required this.monthlySalaryPaise,
    required this.totalWorkingDays,
    required this.fullDays,
    required this.halfDays,
    required this.absentDays,
    required this.approvedUnpaidLeaveDays,
    this.pendingLeaveDays = 0,
    required this.holidayDays,
    required this.weeklyOffDays,
    this.upcomingWorkingDays = 0,
    this.unresolvedForgotCheckoutDays = 0,
    this.resolvedForgotCheckouts = const {},
    required this.payableHalfUnits,
    required this.perDaySalaryPaise,
    required this.totalDeductionsPaise,
    required this.finalSalaryPaise,
    required this.status,
    this.calculationVersion = SalaryCalculator.calculationVersion,
    this.revisionNumber = 1,
    this.revisionReason,
    required this.createdByUid,
    required this.updatedByUid,
    this.createdAt,
    this.updatedAt,
    this.finalizedAt,
    this.finalizedByUid,
  });

  bool get isFinalized => status == SalaryRecordStatus.finalized;
  double get monthlySalary => monthlySalaryPaise / 100.0;
  double get payableDayEquivalents => payableHalfUnits / 2.0;
  double get perDaySalary => perDaySalaryPaise / 100.0;
  double get totalDeductions => totalDeductionsPaise / 100.0;
  double get finalSalary => finalSalaryPaise / 100.0;

  factory SalaryRecord.fromCalculation({
    required String employeeUid,
    required String employeeId,
    required String employeeName,
    required SalaryCalculationResult result,
    required SalaryRecordStatus status,
    required String actorUid,
    SalaryRecord? existing,
    String? revisionReason,
    DateTime? now,
  }) {
    final docId = SalaryCalculator.buildDocumentId(
      employeeUid: employeeUid,
      year: result.year,
      month: result.month,
    );
    final ts = now ?? DateTime.now();
    final isNewRevision = existing != null && existing.isFinalized;

    return SalaryRecord(
      id: docId,
      employeeUid: employeeUid.trim(),
      employeeId: employeeId.trim(),
      employeeName: employeeName.trim(),
      year: result.year,
      month: result.month,
      payrollMonthKey: result.payrollMonthKey,
      monthlySalaryPaise: result.monthlySalaryPaise,
      totalWorkingDays: result.totalWorkingDays,
      fullDays: result.fullDays,
      halfDays: result.halfDays,
      absentDays: result.absentDays,
      approvedUnpaidLeaveDays: result.approvedUnpaidLeaveDays,
      pendingLeaveDays: result.pendingLeaveDays,
      holidayDays: result.holidayDays,
      weeklyOffDays: result.weeklyOffDays,
      upcomingWorkingDays: result.upcomingWorkingDays,
      unresolvedForgotCheckoutDays: result.unresolvedForgotCheckoutDays,
      resolvedForgotCheckouts: Map<String, SalaryDayResolution>.from(
        result.appliedForgotCheckoutResolutions,
      ),
      payableHalfUnits: result.payableHalfUnits,
      perDaySalaryPaise: result.perDaySalaryPaise,
      totalDeductionsPaise: result.totalDeductionsPaise,
      finalSalaryPaise: result.finalSalaryPaise,
      status: status,
      calculationVersion: result.calculationVersion,
      revisionNumber:
          existing == null ? 1 : (isNewRevision ? existing.revisionNumber + 1 : existing.revisionNumber),
      revisionReason: revisionReason?.trim().isNotEmpty == true
          ? revisionReason!.trim()
          : existing?.revisionReason,
      createdByUid: existing?.createdByUid ?? actorUid.trim(),
      updatedByUid: actorUid.trim(),
      createdAt: existing?.createdAt ?? ts,
      updatedAt: ts,
      finalizedAt: status == SalaryRecordStatus.finalized ? ts : existing?.finalizedAt,
      finalizedByUid: status == SalaryRecordStatus.finalized
          ? actorUid.trim()
          : existing?.finalizedByUid,
    );
  }

  factory SalaryRecord.fromMap(String id, Map<String, dynamic> data) {
    int readPaise(String paiseKey, String doubleKey) {
      final p = data[paiseKey];
      if (p is num) return p.toInt();
      final d = data[doubleKey];
      if (d is num) return SalaryCalculator.toPaise(d.toDouble());
      return 0;
    }

    final resolutions = <String, SalaryDayResolution>{};
    final rawRes = data['resolvedForgotCheckouts'];
    if (rawRes is Map) {
      for (final entry in rawRes.entries) {
        final parsed = SalaryDayResolution.fromKey(entry.value?.toString());
        if (parsed != null) {
          resolutions[entry.key.toString()] = parsed;
        }
      }
    }

    final rawMonthKey = (data['payrollMonthKey'] ?? '').toString().trim();
    final year = (data['year'] as num?)?.toInt() ??
        (rawMonthKey.length >= 4
            ? int.tryParse(rawMonthKey.substring(0, 4)) ?? 0
            : 0);
    final month = (data['month'] as num?)?.toInt() ??
        (rawMonthKey.length >= 7
            ? int.tryParse(rawMonthKey.substring(5, 7)) ?? 0
            : 0);

    final fullDays = (data['fullDays'] as num?)?.toInt() ?? 0;
    final halfDays = (data['halfDays'] as num?)?.toInt() ?? 0;
    final payableHalfUnits = (data['payableHalfUnits'] as num?)?.toInt() ??
        ((fullDays * 2) + halfDays);

    return SalaryRecord(
      id: id,
      employeeUid: (data['employeeUid'] ?? '').toString().trim(),
      employeeId: (data['employeeId'] ?? '').toString().trim(),
      employeeName: (data['employeeName'] ?? '').toString().trim(),
      year: year,
      month: month,
      payrollMonthKey: rawMonthKey.isNotEmpty
          ? rawMonthKey
          : SalaryCalculator.formatMonthKey(year, month),
      monthlySalaryPaise: readPaise('monthlySalaryPaise', 'monthlyBaseSalary'),
      totalWorkingDays: (data['totalWorkingDays'] as num?)?.toInt() ?? 0,
      fullDays: fullDays,
      halfDays: halfDays,
      absentDays: (data['absentDays'] as num?)?.toInt() ?? 0,
      approvedUnpaidLeaveDays:
          (data['approvedUnpaidLeaveDays'] as num?)?.toInt() ?? 0,
      pendingLeaveDays: (data['pendingLeaveDays'] as num?)?.toInt() ?? 0,
      holidayDays: (data['holidayDays'] as num?)?.toInt() ?? 0,
      weeklyOffDays: (data['weeklyOffDays'] as num?)?.toInt() ?? 0,
      upcomingWorkingDays: (data['upcomingWorkingDays'] as num?)?.toInt() ?? 0,
      unresolvedForgotCheckoutDays:
          (data['unresolvedForgotCheckoutDays'] as num?)?.toInt() ?? 0,
      resolvedForgotCheckouts: resolutions,
      payableHalfUnits: payableHalfUnits,
      perDaySalaryPaise: readPaise('perDaySalaryPaise', 'perDaySalary'),
      totalDeductionsPaise: readPaise('totalDeductionsPaise', 'totalDeductions'),
      finalSalaryPaise: readPaise('finalSalaryPaise', 'finalPayableSalary'),
      status: SalaryRecordStatus.fromString(data['status']?.toString()),
      calculationVersion:
          (data['calculationVersion'] as num?)?.toInt() ?? 1,
      revisionNumber: (data['revisionNumber'] as num?)?.toInt() ?? 1,
      revisionReason: data['revisionReason']?.toString(),
      createdByUid: (data['createdByUid'] ?? '').toString(),
      updatedByUid: (data['updatedByUid'] ?? '').toString(),
      createdAt: FirestoreService.parseDateTime(data['createdAt']),
      updatedAt: FirestoreService.parseDateTime(data['updatedAt']),
      finalizedAt: FirestoreService.parseDateTime(data['finalizedAt']),
      finalizedByUid: data['finalizedByUid']?.toString(),
    );
  }

  factory SalaryRecord.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) =>
      SalaryRecord.fromMap(doc.id, doc.data() ?? const {});

  Map<String, dynamic> toFirestore({bool isCreate = false}) {
    return {
      'employeeUid': employeeUid,
      'employeeId': employeeId,
      'employeeName': employeeName,
      'year': year,
      'month': month,
      'payrollMonthKey': payrollMonthKey,
      'monthlySalaryPaise': monthlySalaryPaise,
      'monthlyBaseSalary': monthlySalary,
      'totalWorkingDays': totalWorkingDays,
      'fullDays': fullDays,
      'halfDays': halfDays,
      'absentDays': absentDays,
      'approvedUnpaidLeaveDays': approvedUnpaidLeaveDays,
      'pendingLeaveDays': pendingLeaveDays,
      'holidayDays': holidayDays,
      'weeklyOffDays': weeklyOffDays,
      'upcomingWorkingDays': upcomingWorkingDays,
      'unresolvedForgotCheckoutDays': unresolvedForgotCheckoutDays,
      'resolvedForgotCheckouts': {
        for (final e in resolvedForgotCheckouts.entries) e.key: e.value.key,
      },
      'payableHalfUnits': payableHalfUnits,
      'payableDayEquivalents': payableDayEquivalents,
      'perDaySalaryPaise': perDaySalaryPaise,
      'perDaySalary': perDaySalary,
      'totalDeductionsPaise': totalDeductionsPaise,
      'totalDeductions': totalDeductions,
      'finalSalaryPaise': finalSalaryPaise,
      'finalPayableSalary': finalSalary,
      'status': status.label,
      'calculationVersion': calculationVersion,
      'revisionNumber': revisionNumber,
      if (revisionReason != null && revisionReason!.isNotEmpty)
        'revisionReason': revisionReason,
      'createdByUid': createdByUid,
      'updatedByUid': updatedByUid,
      if (isCreate) 'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
      if (status == SalaryRecordStatus.finalized) ...{
        'finalizedAt': FieldValue.serverTimestamp(),
        'finalizedByUid': finalizedByUid ?? updatedByUid,
      },
    };
  }
}
