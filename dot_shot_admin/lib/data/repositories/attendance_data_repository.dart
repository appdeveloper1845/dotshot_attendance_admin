import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import '../../core/constants/app_constants.dart';
import '../../core/exceptions/app_exception.dart';
import '../../core/services/firestore_service.dart';
import '../../core/services/logger_service.dart';
import '../../core/utils/attendance_calculator.dart';
import '../../core/utils/batch_utils.dart';
import '../../models/admin_leave.dart';
import '../../models/attendance_record.dart';
import '../providers/shared_firestore_streams.dart';

/// Stateless Firestore repository for Attendance & company calendar leave records.
///
/// Reuses [SharedFirestoreStreams] for `users`, `leave_requests`, and
/// `admin_leaves`, uses bounded date-range streams for `attendance`, preserves
/// existing check-in data on partial updates, and never hardcodes `faceVerified`.
class AttendanceDataRepository {
  final FirebaseFirestore? _firestoreOverride;
  final SharedFirestoreStreams? sharedStreams;

  AttendanceDataRepository({
    FirebaseFirestore? firestore,
    this.sharedStreams,
  }) : _firestoreOverride = firestore;

  FirebaseFirestore? get _firestore =>
      _firestoreOverride ??
      (Firebase.apps.isNotEmpty ? FirebaseFirestore.instance : null);

  bool get hasFirestore => _firestore != null;

  /// Bounded stream of attendance records within `[startDateKey, endDateKey]`.
  Stream<QuerySnapshot<Map<String, dynamic>>>? streamAttendanceRange({
    required String startDateKey,
    required String endDateKey,
  }) {
    final fs = _firestore;
    if (fs == null) return null;
    return fs
        .collection(AppConstants.colAttendance)
        .where('date', isGreaterThanOrEqualTo: startDateKey)
        .where('date', isLessThanOrEqualTo: endDateKey)
        .snapshots();
  }

  /// Saves an admin attendance correction while preserving existing check-in
  /// fields if not modified and never forging `faceVerified`.
  Future<void> saveAttendanceCorrection(
    AttendanceRecord record, {
    required String actorUid,
    required String actorRole,
  }) async {
    final fs = _firestore;
    if (fs == null) {
      throw AppException.network('Database unavailable. Please try again.');
    }

    final docId = record.id.trim().isNotEmpty
        ? record.id.trim()
        : FirestoreService.getAttendanceId(record.employeeId, record.dateKey);

    final docRef = fs.collection(AppConstants.colAttendance).doc(docId);

    final updateData = <String, dynamic>{
      'employeeId': record.employeeId.trim(),
      'empId': record.employeeId.trim(),
      if (record.uid != null && record.uid!.trim().isNotEmpty) ...{
        'uid': record.uid!.trim(),
        'userId': record.uid!.trim(),
      },
      'employeeName': record.employeeName.trim(),
      'date': record.dateKey.trim(),
      'status': record.status.trim(),
      'workTime': record.workTime.trim(),
      'workingHours': record.workTime.trim(),
      'breakMinutes': record.breakMinutes,
      'totalBreakMinutes': record.totalBreakMinutes,
      'locationVerified': record.locationVerified,
      'faceVerified': record.faceVerified,
      'updatedBy': actorUid,
      'updatedByRole': actorRole,
      'updatedAt': FieldValue.serverTimestamp(),
    };

    if (record.checkIn.isNotEmpty &&
        record.checkIn != '--' &&
        record.checkIn != '-- : --') {
      updateData['checkIn'] = record.checkIn.trim();
    }
    if (record.checkInTime != null) {
      updateData['checkInTime'] = Timestamp.fromDate(record.checkInTime!);
    }
    if (record.checkOut.isNotEmpty &&
        record.checkOut != '--' &&
        record.checkOut != '-- : --') {
      updateData['checkOut'] = record.checkOut.trim();
    }
    if (record.checkOutTime != null) {
      updateData['checkOutTime'] = Timestamp.fromDate(record.checkOutTime!);
    }

    try {
      await docRef.set(updateData, SetOptions(merge: true));
      LoggerService.info(
        'AttendanceRepo',
        'Saved correction for ${LoggerService.redact(docId)}.',
      );
    } catch (e) {
      LoggerService.error('AttendanceRepo', 'Error saving correction', e);
      rethrow;
    }
  }

  /// Updates check-in and/or check-out times using UTC-safe duration math and
  /// accurate status classification (never marks `< 60m` as `FULL DAY`).
  Future<AttendanceRecord> updateAttendanceTimes({
    required AttendanceRecord record,
    String? newCheckIn,
    String? newCheckOut,
  }) async {
    final checkIn = (newCheckIn ?? record.checkIn).trim();
    final checkOut = (newCheckOut ?? record.checkOut).trim();

    final parsedIn = newCheckIn != null
        ? (FirestoreService.parseDateTime(checkIn) ??
            AttendanceCalculator.parseTimeOnDate(record.date, checkIn))
        : (record.checkInTime ??
            AttendanceCalculator.parseTimeOnDate(record.date, checkIn));
    final parsedOut = newCheckOut != null
        ? (FirestoreService.parseDateTime(checkOut) ??
            AttendanceCalculator.parseTimeOnDate(record.date, checkOut))
        : (record.checkOutTime ??
            AttendanceCalculator.parseTimeOnDate(record.date, checkOut));

    final totalBreakMins = record.totalBreakMinutes > 0
        ? record.totalBreakMinutes
        : record.breakMinutes;

    int netMins = 0;
    String workingHours = record.workTime;
    if (parsedIn != null && parsedOut != null) {
      netMins = AttendanceCalculator.calculateDurationMinutes(
        checkIn: parsedIn,
        checkOut: parsedOut,
        breakMinutes: totalBreakMins,
        allowOvernight: true,
      );
      workingHours = AttendanceCalculator.formatDuration(netMins);
    } else if (parsedIn != null) {
      workingHours = '00h 00m';
    }

    final newStatus = AttendanceCalculator.classifyStatus(
      netMinutes: netMins,
      hasCheckIn: parsedIn != null,
      hasCheckOut: parsedOut != null,
      isOnBreak: record.isOnBreak,
      existingStatus: record.status,
    );

    final updatedRecord = record.copyWith(
      checkIn: checkIn,
      checkOut: checkOut,
      checkInTime: parsedIn ?? record.checkInTime,
      checkOutTime: parsedOut ?? record.checkOutTime,
      workTime: workingHours,
      status: newStatus,
      updatedAt: DateTime.now(),
    );

    final fs = _firestore;
    if (fs != null) {
      final docId = record.id.trim().isNotEmpty
          ? record.id.trim()
          : FirestoreService.getAttendanceId(record.employeeId, record.dateKey);

      final updateData = <String, dynamic>{
        'workTime': workingHours,
        'workingHours': workingHours,
        'status': newStatus,
        'updatedAt': FieldValue.serverTimestamp(),
      };

      // Only overwrite check-in when explicitly updated or previously absent.
      if (newCheckIn != null) {
        updateData['checkIn'] = checkIn;
        if (parsedIn != null) {
          updateData['checkInTime'] = Timestamp.fromDate(parsedIn);
        }
      }
      if (newCheckOut != null) {
        updateData['checkOut'] = checkOut;
        if (parsedOut != null) {
          updateData['checkOutTime'] = Timestamp.fromDate(parsedOut);
        }
      }

      try {
        await fs
            .collection(AppConstants.colAttendance)
            .doc(docId)
            .set(updateData, SetOptions(merge: true));
      } catch (e) {
        LoggerService.error('AttendanceRepo', 'Error updating times', e);
        rethrow;
      }
    }

    return updatedRecord;
  }

  /// Creates an admin/company leave in `admin_leaves` and dual-writes calendar
  /// entries into `attendance` for companion employee app compatibility.
  Future<AdminLeave> createAdminLeave({
    required String title,
    required String leaveType,
    required String message,
    required List<String> dates,
    String? customLeaveName,
    String? createdByUid,
    String? createdByName,
    String? createdByEmail,
  }) async {
    final fs = _firestore;
    if (fs == null) {
      throw AppException.network('Database unavailable. Please try again.');
    }

    final sortedDates = dates.map((d) => d.trim()).where((d) => d.isNotEmpty).toSet().toList()
      ..sort();
    if (sortedDates.isEmpty) {
      throw AppException.validation('Please select at least one date.');
    }

    final col = fs.collection(AppConstants.colAdminLeaves);
    final docRef = col.doc();
    final isWeekOff = leaveType.toLowerCase().contains('week');

    final leave = AdminLeave(
      id: docRef.id,
      title: title.trim(),
      leaveType: leaveType.trim(),
      customLeaveName: customLeaveName?.trim(),
      message: message.trim(),
      dates: sortedDates,
      createdByUid: createdByUid ?? 'admin',
      createdByName: createdByName ?? 'Admin',
      createdByEmail: createdByEmail,
      createdAt: DateTime.now(),
      updatedAt: DateTime.now(),
    );

    final prefix = isWeekOff ? 'WEEK_OFF' : 'COMPANY_LEAVE';
    final ops = <void Function(WriteBatch)>[
      (b) => b.set(docRef, leave.toFirestore()),
      for (final d in sortedDates)
        (b) => b.set(
              fs.collection(AppConstants.colAttendance).doc('${prefix}_$d'),
              {
                'date': d,
                'status': leaveType.trim(),
                'leaveType': leaveType.trim(),
                'leaveReason': title.trim(),
                'description': message.trim(),
                'isWeekOff': isWeekOff,
                'isCompanyLeave': true,
                'adminLeaveId': docRef.id,
                'updatedAt': FieldValue.serverTimestamp(),
              },
              SetOptions(merge: true),
            ),
    ];

    await BatchUtils.commitChunked(fs, ops);
    return leave;
  }

  /// Updates an existing `admin_leaves` document and syncs dual-written docs.
  Future<void> updateAdminLeave({
    required AdminLeave existing,
    required String title,
    required String leaveType,
    required String message,
    required List<String> dates,
    String? customLeaveName,
  }) async {
    final fs = _firestore;
    if (fs == null) {
      throw AppException.network('Database unavailable. Please try again.');
    }

    final sortedDates = dates.map((d) => d.trim()).where((d) => d.isNotEmpty).toSet().toList()
      ..sort();
    if (sortedDates.isEmpty) {
      throw AppException.validation('Please select at least one date.');
    }

    final isWeekOff = leaveType.toLowerCase().contains('week');
    final prefix = isWeekOff ? 'WEEK_OFF' : 'COMPANY_LEAVE';
    final oldPrefix = existing.leaveType.toLowerCase().contains('week')
        ? 'WEEK_OFF'
        : 'COMPANY_LEAVE';

    final removedDates = existing.dates.where((d) => !sortedDates.contains(d));
    final updated = existing.copyWith(
      title: title.trim(),
      leaveType: leaveType.trim(),
      customLeaveName: customLeaveName?.trim(),
      message: message.trim(),
      dates: sortedDates,
      updatedAt: DateTime.now(),
    );

    final ops = <void Function(WriteBatch)>[
      (b) => b.set(
            fs.collection(AppConstants.colAdminLeaves).doc(existing.id),
            updated.toFirestore(),
            SetOptions(merge: true),
          ),
      for (final d in removedDates)
        (b) => b.delete(
              fs.collection(AppConstants.colAttendance).doc('${oldPrefix}_$d'),
            ),
      for (final d in sortedDates)
        (b) => b.set(
              fs.collection(AppConstants.colAttendance).doc('${prefix}_$d'),
              {
                'date': d,
                'status': leaveType.trim(),
                'leaveType': leaveType.trim(),
                'leaveReason': title.trim(),
                'description': message.trim(),
                'isWeekOff': isWeekOff,
                'isCompanyLeave': true,
                'adminLeaveId': existing.id,
                'updatedAt': FieldValue.serverTimestamp(),
              },
              SetOptions(merge: true),
            ),
    ];

    await BatchUtils.commitChunked(fs, ops);
  }

  /// Deletes an `admin_leaves` document and its dual-written attendance markers.
  Future<void> deleteAdminLeave(AdminLeave leave) async {
    final fs = _firestore;
    if (fs == null) {
      throw AppException.network('Database unavailable. Please try again.');
    }

    final prefix = leave.leaveType.toLowerCase().contains('week')
        ? 'WEEK_OFF'
        : 'COMPANY_LEAVE';

    final ops = <void Function(WriteBatch)>[
      (b) => b.delete(fs.collection(AppConstants.colAdminLeaves).doc(leave.id)),
      for (final d in leave.dates)
        (b) => b.delete(
              fs.collection(AppConstants.colAttendance).doc('${prefix}_$d'),
            ),
    ];

    await BatchUtils.commitChunked(fs, ops);
  }
}
