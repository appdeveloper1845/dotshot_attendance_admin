import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';
import '../core/services/firestore_service.dart';
import '../core/utils/attendance_calculator.dart';
import 'employee.dart';

class AttendanceRecord {
  final String id;
  final String? uid;
  final String employeeId;
  final String employeeName;
  final String initials;
  final String dateKey; // YYYY-MM-DD
  final DateTime date;
  final DateTime? checkInTime;
  final DateTime? checkOutTime;
  final String checkIn; // Formatted 12h: "10:25 AM"
  final String checkOut; // Formatted 12h: "07:15 PM" or "--:--"
  final String workTime; // "08h 20m"
  final String status; // 'Working', 'FULL DAY', 'HALF DAY', 'Leave', 'Absent', 'On Break'
  final bool faceVerified;
  final String? gpsDistance;
  final double? checkInLatitude;
  final double? checkInLongitude;
  final double? checkOutLatitude;
  final double? checkOutLongitude;
  final bool locationVerified;
  final bool isOnBreak;
  final int breakMinutes;
  final int totalBreakMinutes;
  final DateTime? breakStartTime;
  final DateTime? breakEndTime;
  final List<BreakSession> breakSessions;
  final int extraTimeMinutes;
  final String extraTime;
  final String? leaveType;
  final String? leaveReason;
  final String? leaveStatus;
  final bool isAutoCheckout;
  final String? checkoutType;
  final String? photoUrl;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  const AttendanceRecord({
    required this.id,
    this.uid,
    required this.employeeId,
    required this.employeeName,
    required this.initials,
    required this.dateKey,
    required this.date,
    this.checkInTime,
    this.checkOutTime,
    required this.checkIn,
    required this.checkOut,
    required this.workTime,
    required this.status,
    this.faceVerified = true,
    this.gpsDistance,
    this.checkInLatitude,
    this.checkInLongitude,
    this.checkOutLatitude,
    this.checkOutLongitude,
    this.locationVerified = true,
    this.isOnBreak = false,
    this.breakMinutes = 0,
    this.totalBreakMinutes = 0,
    this.breakStartTime,
    this.breakEndTime,
    this.breakSessions = const [],
    this.extraTimeMinutes = 0,
    this.extraTime = '+00h 00m',
    this.leaveType,
    this.leaveReason,
    this.leaveStatus,
    this.isAutoCheckout = false,
    this.checkoutType,
    this.photoUrl,
    this.createdAt,
    this.updatedAt,
  });

  bool get isForgotCheckout =>
      status.toLowerCase().contains('forgot') ||
      isAutoCheckout ||
      (checkoutType?.toLowerCase().trim() == 'auto_checkout');

  /// True if the record was explicitly marked Forgot Checkout / auto-checkout,
  /// OR if it is a prior IST day (`dateKey < todayIstKey`) with a check-in and
  /// a missing/null checkout (without modifying the stored record or inventing
  /// a checkout time).
  bool isMissedCheckoutBefore(String todayIstKey) {
    if (isForgotCheckout) return true;
    if (isOnLeave || isWeekOff || isAbsent) return false;
    final hasCheckIn = checkInTime != null ||
        (checkIn.trim().isNotEmpty &&
            checkIn.trim() != '--' &&
            checkIn.trim() != '-- : --');
    final hasCheckOut = checkOutTime != null ||
        (checkOut.trim().isNotEmpty &&
            checkOut.trim() != '--' &&
            checkOut.trim() != '-- : --');
    return hasCheckIn && !hasCheckOut && dateKey.compareTo(todayIstKey) < 0;
  }

  bool get isPresent =>
      !isForgotCheckout &&
      (status.toUpperCase() == 'FULL DAY' ||
          status.toLowerCase() == 'present' ||
          status.toLowerCase() == 'working' ||
          status.toLowerCase() == 'on break');
  bool get isFullDay =>
      !isForgotCheckout &&
      (status.toUpperCase() == 'FULL DAY' || status.toLowerCase() == 'present');
  bool get isHalfDay =>
      !isForgotCheckout &&
      (status.toUpperCase() == 'HALF DAY' ||
          status.toLowerCase() == 'half day' ||
          status.toLowerCase() == 'half-day');
  bool get isWorking => !isForgotCheckout && status.toLowerCase() == 'working';
  bool get isOnLeave =>
      status.toLowerCase() == 'leave' || status.toLowerCase() == 'on leave';
  bool get isAbsent => !isForgotCheckout && status.toLowerCase() == 'absent';
  bool get isWeekOff =>
      status.toLowerCase() == 'week off' || status.toLowerCase() == 'sunday';
  String get cleanEmployeeName => Employee.cleanNameOf(employeeName);

  AttendanceRecord copyWith({
    String? id,
    String? uid,
    String? employeeId,
    String? employeeName,
    String? initials,
    String? dateKey,
    DateTime? date,
    DateTime? checkInTime,
    DateTime? checkOutTime,
    String? checkIn,
    String? checkOut,
    String? workTime,
    String? status,
    bool? faceVerified,
    String? gpsDistance,
    double? checkInLatitude,
    double? checkInLongitude,
    double? checkOutLatitude,
    double? checkOutLongitude,
    bool? locationVerified,
    bool? isOnBreak,
    int? breakMinutes,
    int? totalBreakMinutes,
    DateTime? breakStartTime,
    DateTime? breakEndTime,
    List<BreakSession>? breakSessions,
    int? extraTimeMinutes,
    String? extraTime,
    String? leaveType,
    String? leaveReason,
    String? leaveStatus,
    bool? isAutoCheckout,
    String? checkoutType,
    String? photoUrl,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return AttendanceRecord(
      id: id ?? this.id,
      uid: uid ?? this.uid,
      employeeId: employeeId ?? this.employeeId,
      employeeName: employeeName ?? this.employeeName,
      initials: initials ?? this.initials,
      dateKey: dateKey ?? this.dateKey,
      date: date ?? this.date,
      checkInTime: checkInTime ?? this.checkInTime,
      checkOutTime: checkOutTime ?? this.checkOutTime,
      checkIn: checkIn ?? this.checkIn,
      checkOut: checkOut ?? this.checkOut,
      workTime: workTime ?? this.workTime,
      status: status ?? this.status,
      faceVerified: faceVerified ?? this.faceVerified,
      gpsDistance: gpsDistance ?? this.gpsDistance,
      checkInLatitude: checkInLatitude ?? this.checkInLatitude,
      checkInLongitude: checkInLongitude ?? this.checkInLongitude,
      checkOutLatitude: checkOutLatitude ?? this.checkOutLatitude,
      checkOutLongitude: checkOutLongitude ?? this.checkOutLongitude,
      locationVerified: locationVerified ?? this.locationVerified,
      isOnBreak: isOnBreak ?? this.isOnBreak,
      breakMinutes: breakMinutes ?? this.breakMinutes,
      totalBreakMinutes: totalBreakMinutes ?? this.totalBreakMinutes,
      breakStartTime: breakStartTime ?? this.breakStartTime,
      breakEndTime: breakEndTime ?? this.breakEndTime,
      breakSessions: breakSessions ?? this.breakSessions,
      extraTimeMinutes: extraTimeMinutes ?? this.extraTimeMinutes,
      extraTime: extraTime ?? this.extraTime,
      leaveType: leaveType ?? this.leaveType,
      leaveReason: leaveReason ?? this.leaveReason,
      leaveStatus: leaveStatus ?? this.leaveStatus,
      isAutoCheckout: isAutoCheckout ?? this.isAutoCheckout,
      checkoutType: checkoutType ?? this.checkoutType,
      photoUrl: photoUrl ?? this.photoUrl,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  factory AttendanceRecord.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc, [
    String? resolvedName,
    String? resolvedPhotoUrl,
  ]) {
    final data = doc.data() ?? {};
    final docId = doc.id;

    final empId = (data['employeeId'] ??
            data['empId'] ??
            data['employee_id'] ??
            data['EmpId'] ??
            '')
        .toString()
        .trim();
    final uid = data['uid']?.toString() ??
        data['userId']?.toString() ??
        data['user_id']?.toString();

    DateTime recordDate = DateTime.now();
    String rawDateKey = '';
    final rawDateVal = data['date'] ?? data['dateKey'] ?? data['attendanceDate'] ?? data['dateStr'];
    if (rawDateVal is Timestamp) {
      final rawDt = rawDateVal.toDate().toUtc().add(const Duration(hours: 5, minutes: 30));
      recordDate = DateTime(rawDt.year, rawDt.month, rawDt.day);
      rawDateKey = FirestoreService.formatDateKey(recordDate);
    } else if (rawDateVal is String && rawDateVal.trim().isNotEmpty) {
      rawDateKey = rawDateVal.trim();
      recordDate = DateTime.tryParse(rawDateKey) ?? DateTime.now();
    } else if (docId.contains('_')) {
      final parts = docId.split('_');
      if (parts.length >= 2 && RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(parts.last)) {
        rawDateKey = parts.last;
        recordDate = DateTime.tryParse(rawDateKey) ?? DateTime.now();
      } else {
        rawDateKey = FirestoreService.formatDateKey(recordDate);
      }
    } else {
      rawDateKey = FirestoreService.formatDateKey(recordDate);
    }

    final checkInDt = FirestoreService.parseDateTime(data['checkInTime'] ?? data['checkIn'] ?? data['check_in_time']);
    final checkOutDt = FirestoreService.parseDateTime(data['checkOutTime'] ?? data['checkOut'] ?? data['check_out_time']);

    String formatTime(DateTime? dt) {
      if (dt == null) return '-- : --';
      return DateFormat('hh:mm a').format(dt);
    }

    final inStr = (data['checkIn'] is String && (data['checkIn'] as String).trim().isNotEmpty && (data['checkIn'] as String) != '-- : --')
        ? (data['checkIn'] as String).trim()
        : formatTime(checkInDt);

    final outStr = (data['checkOut'] is String && (data['checkOut'] as String).trim().isNotEmpty && (data['checkOut'] as String) != '-- : --')
        ? (data['checkOut'] as String).trim()
        : formatTime(checkOutDt);

    final int breakMins = (data['breakMinutes'] as num?)?.toInt() ??
        (data['totalBreakMinutes'] as num?)?.toInt() ??
        (data['total_break_minutes'] as num?)?.toInt() ??
        0;
    final int totalBreakMins = (data['totalBreakMinutes'] as num?)?.toInt() ?? breakMins;
    final isOnBreak = data['isOnBreak'] == true || data['is_on_break'] == true;

    // Automatic calculation of working hours using true UTC instants (no TZ shift)
    String workingHours = (data['workingHours'] ?? data['workTime'] ?? data['working_hours'] ?? '').toString().trim();
    if (workingHours.isEmpty || workingHours == '00h 00m' || workingHours == '--') {
      if (checkInDt != null) {
        final netMins = AttendanceCalculator.calculateDurationMinutes(
          checkIn: checkInDt,
          checkOut: checkOutDt,
          breakMinutes: totalBreakMins,
          allowOvernight: checkOutDt != null,
        );
        workingHours = AttendanceCalculator.formatDuration(netMins);
      } else {
        workingHours = '00h 00m';
      }
    }

    // Status Normalization (explicitly recognizes Forgot Checkout & auto-checkout)
    final bool isAutoCheckout = data['isAutoCheckout'] == true;
    final String? checkoutType = data['checkoutType']?.toString().trim();
    final rawStatusString =
        (data['status'] ?? data['attendanceStatus'] ?? '').toString().trim();
    String normalizedStatus;
    final statusLower = rawStatusString.toLowerCase();

    if (statusLower.contains('forgot') ||
        isAutoCheckout ||
        checkoutType?.toLowerCase() == 'auto_checkout') {
      normalizedStatus = 'Forgot Checkout';
    } else if (statusLower.contains('half')) {
      normalizedStatus = 'HALF DAY';
    } else if (statusLower.contains('leave')) {
      normalizedStatus = 'Leave';
    } else if (statusLower.contains('absent')) {
      normalizedStatus = 'Absent';
    } else if (statusLower.contains('week') || statusLower.contains('sunday')) {
      normalizedStatus = 'Week Off';
    } else if (statusLower.contains('break') || isOnBreak) {
      normalizedStatus = 'On Break';
    } else if (statusLower.contains('work') || statusLower == 'checked in') {
      normalizedStatus = 'Working';
    } else if (statusLower.contains('full') || statusLower == 'present' || statusLower == 'approved') {
      normalizedStatus = 'FULL DAY';
    } else if (checkInDt != null) {
      if (checkOutDt != null) {
        normalizedStatus = 'FULL DAY';
      } else {
        normalizedStatus = isOnBreak ? 'On Break' : 'Working';
      }
    } else {
      normalizedStatus = rawStatusString.isNotEmpty ? rawStatusString : 'Not Checked In';
    }

    final double? inLat = (data['checkInLatitude'] as num?)?.toDouble() ?? (data['latitude'] as num?)?.toDouble();
    final double? inLon = (data['checkInLongitude'] as num?)?.toDouble() ?? (data['longitude'] as num?)?.toDouble();
    final double? outLat = (data['checkOutLatitude'] as num?)?.toDouble();
    final double? outLon = (data['checkOutLongitude'] as num?)?.toDouble();

    final bool locVerified = data['locationVerified'] == true || data['is_location_verified'] == true || inLat != null;
    final int extraMins = (data['extraTimeMinutes'] as num?)?.toInt() ?? 0;
    final extraStr = (data['extraTime'] ?? '+00h 00m').toString();

    final List<BreakSession> sessions = [];
    final rawBreaks = data['breaks'] ?? data['breakHistory'] ?? data['breakList'] ?? data['breakLogs'];
    if (rawBreaks is List) {
      for (final item in rawBreaks) {
        if (item is Map) {
          sessions.add(BreakSession.fromMap(item));
        }
      }
    }

    final breakStartDt = FirestoreService.parseDateTime(
      data['breakStartTime'] ??
          data['breakStart'] ??
          data['lastBreakStart'] ??
          data['lastBreakStartTime'] ??
          data['breakTime'],
    ) ?? (sessions.isNotEmpty ? sessions.last.startTime : null);

    final breakEndDt = FirestoreService.parseDateTime(
      data['breakEndTime'] ??
          data['breakEnd'] ??
          data['lastBreakEnd'] ??
          data['lastBreakEndTime'] ??
          data['resumeTime'] ??
          data['resumedAt'] ??
          data['lastResumeTime'],
    ) ?? (sessions.isNotEmpty ? sessions.last.endTime : null);

    String extractRecordName() {
      if (resolvedName != null &&
          resolvedName.trim().isNotEmpty &&
          resolvedName.trim().toLowerCase() != 'employee') {
        return resolvedName.trim();
      }
      final candidates = [
        data['employeeName'],
        data['employee_name'],
        data['Username'],
        data['username'],
        data['userName'],
        data['displayName'],
        data['display_name'],
        data['fullName'],
        data['full_name'],
        data['name'],
        data['Name'],
        data['empName'],
      ];
      for (final c in candidates) {
        if (c != null) {
          final s = c.toString().trim();
          if (s.isNotEmpty &&
              s.toLowerCase() != 'employee' &&
              s.toLowerCase() != 'user' &&
              s.toLowerCase() != 'null') {
            return s;
          }
        }
      }
      final first = (data['firstName'] ?? data['first_name'] ?? '').toString().trim();
      final last = (data['lastName'] ?? data['last_name'] ?? '').toString().trim();
      if (first.isNotEmpty || last.isNotEmpty) {
        return '$first $last'.trim();
      }
      if (empId.isNotEmpty) {
        return empId;
      }
      return 'Employee';
    }

    final rawEmployeeName = extractRecordName();
    final employeeName = Employee.cleanNameOf(rawEmployeeName);
    final initials = generateInitials(employeeName);

    final rawPhoto = (data['photoUrl'] ??
            data['photoURL'] ??
            data['profileImage'] ??
            data['profile_image'] ??
            data['avatarPath'] ??
            data['avatarUrl'] ??
            data['imageUrl'] ??
            data['photo'])
        ?.toString()
        .trim();
    final effectivePhoto = resolvedPhotoUrl ??
        ((rawPhoto != null && rawPhoto.isNotEmpty) ? rawPhoto : null);

    return AttendanceRecord(
      id: docId,
      uid: uid,
      employeeId: empId.isNotEmpty ? empId : (docId.contains('_') ? docId.split('_').first : docId),
      employeeName: employeeName,
      initials: initials,
      dateKey: rawDateKey.isNotEmpty ? rawDateKey : FirestoreService.formatDateKey(recordDate),
      date: recordDate,
      checkInTime: checkInDt,
      checkOutTime: checkOutDt,
      checkIn: inStr,
      checkOut: outStr,
      workTime: workingHours,
      status: normalizedStatus,
      faceVerified: data['faceVerified'] == true || data['face_verified'] == true,
      gpsDistance: locVerified ? 'Within 50m' : 'Out of Bounds',
      checkInLatitude: inLat,
      checkInLongitude: inLon,
      checkOutLatitude: outLat,
      checkOutLongitude: outLon,
      locationVerified: locVerified,
      isOnBreak: isOnBreak,
      breakMinutes: breakMins,
      totalBreakMinutes: totalBreakMins,
      breakStartTime: breakStartDt,
      breakEndTime: breakEndDt,
      breakSessions: sessions,
      extraTimeMinutes: extraMins,
      extraTime: extraStr,
      leaveType: data['leaveType']?.toString(),
      leaveReason: data['leaveReason']?.toString(),
      leaveStatus: data['leaveStatus']?.toString(),
      isAutoCheckout: isAutoCheckout,
      checkoutType: (checkoutType != null && checkoutType.isNotEmpty)
          ? checkoutType
          : null,
      photoUrl: effectivePhoto,
      createdAt: FirestoreService.parseDateTime(data['createdAt']),
      updatedAt: FirestoreService.parseDateTime(data['updatedAt']),
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'employeeId': employeeId,
      'empId': employeeId,
      if (uid != null) 'uid': uid,
      if (uid != null) 'userId': uid,
      'employeeName': employeeName,
      'name': employeeName,
      'displayName': employeeName,
      'Username': employeeName,
      'date': dateKey,
      if (checkInTime != null) 'checkInTime': Timestamp.fromDate(checkInTime!),
      if (checkOutTime != null) 'checkOutTime': Timestamp.fromDate(checkOutTime!),
      'workingHours': workTime,
      'status': status,
      'locationVerified': locationVerified,
      'isOnBreak': isOnBreak,
      'breakMinutes': breakMinutes,
      'totalBreakMinutes': totalBreakMinutes,
      if (breakStartTime != null) 'breakStartTime': Timestamp.fromDate(breakStartTime!),
      if (breakEndTime != null) 'breakEndTime': Timestamp.fromDate(breakEndTime!),
      'extraTimeMinutes': extraTimeMinutes,
      'extraTime': extraTime,
      if (checkInLatitude != null) 'checkInLatitude': checkInLatitude,
      if (checkInLongitude != null) 'checkInLongitude': checkInLongitude,
      if (checkOutLatitude != null) 'checkOutLatitude': checkOutLatitude,
      if (checkOutLongitude != null) 'checkOutLongitude': checkOutLongitude,
      if (leaveType != null) 'leaveType': leaveType,
      if (leaveReason != null) 'leaveReason': leaveReason,
      if (leaveStatus != null) 'leaveStatus': leaveStatus,
      if (isAutoCheckout) 'isAutoCheckout': true,
      if (checkoutType != null && checkoutType!.isNotEmpty)
        'checkoutType': checkoutType,
      if (photoUrl != null && photoUrl!.isNotEmpty) ...{
        'photoUrl': photoUrl,
        'photoURL': photoUrl,
        'profileImage': photoUrl,
        'avatarPath': photoUrl,
      },
      'updatedAt': FieldValue.serverTimestamp(),
    };
  }

  static String generateInitials(String name) {
    final parts = name.trim().split(RegExp(r'\s+'));
    if (parts.isEmpty || parts[0].isEmpty) return 'EM';
    if (parts.length == 1) {
      return parts[0].substring(0, parts[0].length >= 2 ? 2 : 1).toUpperCase();
    }
    return (parts[0][0] + parts[parts.length - 1][0]).toUpperCase();
  }
}

class BreakSession {
  final DateTime? startTime;
  final DateTime? endTime;
  final int durationMinutes;

  const BreakSession({
    this.startTime,
    this.endTime,
    this.durationMinutes = 0,
  });

  factory BreakSession.fromMap(Map<dynamic, dynamic> map) {
    final start = FirestoreService.parseDateTime(
      map['startTime'] ?? map['start'] ?? map['breakStart'] ?? map['breakStartTime'] ?? map['startBreak'],
    );
    final end = FirestoreService.parseDateTime(
      map['endTime'] ?? map['end'] ?? map['breakEnd'] ?? map['breakEndTime'] ?? map['resumeTime'] ?? map['resumedAt'] ?? map['endBreak'],
    );
    final duration = (map['durationMinutes'] as num?)?.toInt() ??
        (map['duration'] as num?)?.toInt() ??
        (map['breakMinutes'] as num?)?.toInt() ??
        (start != null && end != null ? end.difference(start).inMinutes : 0);

    return BreakSession(
      startTime: start,
      endTime: end,
      durationMinutes: duration,
    );
  }
}
