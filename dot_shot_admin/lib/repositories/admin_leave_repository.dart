import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import '../core/constants/app_constants.dart';
import '../core/services/firestore_service.dart';
import '../models/admin_leave.dart';
import '../models/user_model.dart';

class AdminLeaveRepository extends ChangeNotifier {
  final FirebaseFirestore? _firestore;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _adminLeaveSubscription;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _legacyAttendanceLeaveSub;

  List<AdminLeave> _allLeaves = [];
  final Map<String, AdminLeave> _dateToLeaveMap = {};

  bool _isLoading = true;
  String? _errorMessage;

  AdminLeaveRepository({FirebaseFirestore? firestore})
      : _firestore = firestore ??
            (Firebase.apps.isNotEmpty ? FirebaseFirestore.instance : null) {
    if (Firebase.apps.isEmpty || _firestore == null) {
      _isLoading = false;
    } else {
      _initStreams();
    }
  }

  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  List<AdminLeave> get allLeaves => List.unmodifiable(_allLeaves);
  Map<String, AdminLeave> get dateToLeaveMap => Map.unmodifiable(_dateToLeaveMap);

  void _initStreams() {
    if (_firestore == null) return;

    // 1. Stream from dedicated admin_leaves collection
    _adminLeaveSubscription = _firestore
        .collection(AppConstants.colAdminLeaves)
        .snapshots()
        .listen(
      (snapshot) {
        final List<AdminLeave> leaves = [];
        for (final doc in snapshot.docs) {
          try {
            leaves.add(AdminLeave.fromFirestore(doc));
          } catch (e) {
            debugPrint('[AdminLeaveRepository] Parse error for doc ${doc.id}: $e');
          }
        }
        _allLeaves = leaves;
        _rebuildDateMap();
        _isLoading = false;
        _errorMessage = null;
        notifyListeners();
      },
      onError: (e) {
        debugPrint('[AdminLeaveRepository] Stream error: $e');
        _errorMessage = e.toString();
        _isLoading = false;
        notifyListeners();
      },
    );

    // 2. Stream company-wide documents from attendance collection for backward compatibility
    _legacyAttendanceLeaveSub = _firestore
        .collection(AppConstants.colAttendance)
        .where(
          Filter.or(
            Filter('isWeekOff', isEqualTo: true),
            Filter('status', isEqualTo: AppConstants.statusWeekOff),
            Filter('status', isEqualTo: AppConstants.leaveTypeOfficeLeave),
            Filter('status', isEqualTo: AppConstants.leaveTypePublicHoliday),
            Filter('status', isEqualTo: AppConstants.leaveTypeEmergencyLeave),
            Filter('status', isEqualTo: AppConstants.leaveTypeCustomLeave),
            Filter('isCompanyLeave', isEqualTo: true),
          ),
        )
        .snapshots()
        .listen(
      (snapshot) {
        bool changed = false;
        for (final doc in snapshot.docs) {
          final data = doc.data();
          final id = doc.id;
          String? dateKey = data['date']?.toString() ?? data['dateKey']?.toString();
          if (dateKey == null || dateKey.isEmpty) {
            final match = RegExp(r'\d{4}-\d{2}-\d{2}').firstMatch(id);
            if (match != null) dateKey = match.group(0);
          }
          if (dateKey != null && dateKey.isNotEmpty) {
            // Only add if not already present from primary admin_leaves collection
            if (!_dateToLeaveMap.containsKey(dateKey)) {
              try {
                final leave = AdminLeave.fromFirestore(doc);
                _allLeaves.add(leave);
                _dateToLeaveMap[dateKey] = leave;
                changed = true;
              } catch (_) {}
            }
          }
        }
        if (changed) {
          notifyListeners();
        }
      },
      onError: (e) {
        debugPrint('[AdminLeaveRepository] Legacy attendance leaves stream error: $e');
      },
    );
  }

  void _rebuildDateMap() {
    _dateToLeaveMap.clear();

    // 1. First add legacy/attendance documents (which might only have 1 date)
    for (final leave in _allLeaves) {
      if (!leave.isActive) continue;
      final isDualWrittenOrLegacy = leave.id.contains('_20') ||
          leave.id.startsWith('week_off_') ||
          leave.id.startsWith('office_leave_') ||
          leave.id.startsWith('public_holiday_') ||
          leave.id.startsWith('emergency_leave_') ||
          leave.id.startsWith('custom_leave_') ||
          leave.id.startsWith('admin_leave_');
      if (isDualWrittenOrLegacy) {
        for (final dateKey in leave.dates) {
          _dateToLeaveMap[dateKey] = leave;
        }
      }
    }

    // 2. Then add master leaves from admin_leaves collection
    // These contain the full list of dates, full message, author, etc.
    for (final leave in _allLeaves) {
      if (!leave.isActive) continue;
      final isDualWrittenOrLegacy = leave.id.contains('_20') ||
          leave.id.startsWith('week_off_') ||
          leave.id.startsWith('office_leave_') ||
          leave.id.startsWith('public_holiday_') ||
          leave.id.startsWith('emergency_leave_') ||
          leave.id.startsWith('custom_leave_') ||
          leave.id.startsWith('admin_leave_');
      if (!isDualWrittenOrLegacy) {
        for (final dateKey in leave.dates) {
          _dateToLeaveMap[dateKey] = leave;
        }
      }
    }
  }

  /// Check if a specific dateKey (YYYY-MM-DD) has an admin leave
  AdminLeave? getLeaveForDate(String dateKey) {
    final direct = _dateToLeaveMap[dateKey];
    if (direct != null && direct.dates.length > 1) {
      return direct;
    }
    for (final leave in _allLeaves) {
      if (leave.isActive && leave.dates.contains(dateKey)) {
        if (direct == null || leave.dates.length >= direct.dates.length) {
          return leave;
        }
      }
    }
    return direct;
  }

  /// Check if a specific DateTime has an admin leave
  AdminLeave? getLeaveForDateTime(DateTime dt) {
    final key = FirestoreService.formatDateKey(dt);
    return _dateToLeaveMap[key];
  }

  /// Returns true if date has an admin leave entry
  bool isLeaveDate(String dateKey) {
    return _dateToLeaveMap.containsKey(dateKey);
  }

  /// Check if date is Office Leave, Public Holiday, or Week Off (must not be counted as absence)
  bool isNonAbsenceLeave(String dateKey) {
    final leave = _dateToLeaveMap[dateKey];
    if (leave == null) return false;
    return leave.doesNotCountAsAbsence;
  }

  /// Helper to get prefix for attendance collection document ID
  String _getAttendanceDocPrefix(String leaveType) {
    switch (leaveType) {
      case AppConstants.leaveTypeOfficeLeave:
        return 'office_leave';
      case AppConstants.leaveTypePublicHoliday:
        return 'public_holiday';
      case AppConstants.leaveTypeWeekOff:
        return 'week_off';
      case AppConstants.leaveTypeEmergencyLeave:
        return 'emergency_leave';
      case AppConstants.leaveTypeCustomLeave:
        return 'custom_leave';
      default:
        return 'admin_leave';
    }
  }

  /// Create a new Admin Leave entry (single date or multiple dates)
  Future<AdminLeave> createAdminLeave({
    required List<String> dates,
    required String leaveType,
    required String message,
    String? title,
    String? customLeaveName,
    UserModel? adminUser,
  }) async {
    if (dates.isEmpty) {
      throw ArgumentError('At least one date must be selected.');
    }
    if (message.trim().isEmpty) {
      throw ArgumentError('Please enter a description or reason for the leave.');
    }

    final fs = _firestore ?? FirebaseFirestore.instance;
    final sortedDates = List<String>.from(dates)..sort();

    final docRef = fs.collection(AppConstants.colAdminLeaves).doc();
    final now = DateTime.now();

    final resolvedTitle = title?.trim().isNotEmpty == true
        ? title!.trim()
        : (leaveType == AppConstants.leaveTypeCustomLeave &&
                customLeaveName?.trim().isNotEmpty == true
            ? customLeaveName!.trim()
            : leaveType);

    final newLeave = AdminLeave(
      id: docRef.id,
      leaveType: leaveType,
      title: resolvedTitle,
      message: message.trim(),
      dates: sortedDates,
      customLeaveName: customLeaveName?.trim(),
      createdByName: adminUser?.name ?? 'Admin',
      createdByUid: adminUser?.id ?? '',
      createdByEmail: adminUser?.email,
      createdAt: now,
      updatedAt: now,
      isActive: true,
    );

    final batch = fs.batch();

    // 1. Save in admin_leaves collection
    batch.set(docRef, newLeave.toFirestore());

    // 2. Dual-write / sync each date to attendance collection for real-time employee app sync
    final prefix = _getAttendanceDocPrefix(leaveType);
    for (final dateKey in sortedDates) {
      final attDocRef = fs.collection(AppConstants.colAttendance).doc('${prefix}_$dateKey');
      batch.set(
        attDocRef,
        {
          'date': dateKey,
          'dateKey': dateKey,
          'status': leaveType,
          'leaveType': leaveType,
          'title': resolvedTitle,
          'message': message.trim(),
          'reason': message.trim(),
          'customLeaveName': customLeaveName?.trim(),
          'isWeekOff': leaveType == AppConstants.leaveTypeWeekOff,
          'isOfficeLeave': leaveType == AppConstants.leaveTypeOfficeLeave,
          'isPublicHoliday': leaveType == AppConstants.leaveTypePublicHoliday,
          'isEmergencyLeave': leaveType == AppConstants.leaveTypeEmergencyLeave,
          'isCustomLeave': leaveType == AppConstants.leaveTypeCustomLeave,
          'isCompanyLeave': true,
          'adminLeaveId': docRef.id,
          'createdBy': adminUser?.name ?? 'Admin',
          'createdByUid': adminUser?.id ?? '',
          'createdAt': Timestamp.fromDate(now),
          'updatedAt': FieldValue.serverTimestamp(),
        },
        SetOptions(merge: true),
      );
    }

    await batch.commit();

    // Optimistically update local cache
    _allLeaves.removeWhere((l) => l.id == newLeave.id);
    _allLeaves.add(newLeave);
    _rebuildDateMap();
    notifyListeners();

    return newLeave;
  }

  /// Update an existing Admin Leave entry
  Future<void> updateAdminLeave({
    required AdminLeave existingLeave,
    required List<String> updatedDates,
    required String updatedLeaveType,
    required String updatedMessage,
    String? updatedTitle,
    String? updatedCustomLeaveName,
    UserModel? adminUser,
  }) async {
    if (updatedDates.isEmpty) {
      throw ArgumentError('At least one date must be selected.');
    }
    if (updatedMessage.trim().isEmpty) {
      throw ArgumentError('Please enter a description or reason for the leave.');
    }

    final fs = _firestore ?? FirebaseFirestore.instance;
    final sortedDates = List<String>.from(updatedDates)..sort();
    final now = DateTime.now();

    final resolvedTitle = updatedTitle?.trim().isNotEmpty == true
        ? updatedTitle!.trim()
        : (updatedLeaveType == AppConstants.leaveTypeCustomLeave &&
                updatedCustomLeaveName?.trim().isNotEmpty == true
            ? updatedCustomLeaveName!.trim()
            : updatedLeaveType);

    final updatedLeave = existingLeave.copyWith(
      leaveType: updatedLeaveType,
      title: resolvedTitle,
      message: updatedMessage.trim(),
      dates: sortedDates,
      customLeaveName: updatedCustomLeaveName?.trim(),
      updatedAt: now,
    );

    final batch = fs.batch();

    // 1. Update document in admin_leaves collection
    final docRef = fs.collection(AppConstants.colAdminLeaves).doc(existingLeave.id);
    batch.set(docRef, updatedLeave.toFirestore(), SetOptions(merge: true));

    // 2. Identify removed dates to delete from attendance collection
    final oldDatesSet = existingLeave.dates.toSet();
    final newDatesSet = sortedDates.toSet();
    final removedDates = oldDatesSet.difference(newDatesSet);

    final oldPrefix = _getAttendanceDocPrefix(existingLeave.leaveType);
    for (final remDate in removedDates) {
      final remDocRef = fs.collection(AppConstants.colAttendance).doc('${oldPrefix}_$remDate');
      batch.delete(remDocRef);
    }

    // 3. Write / update new dates in attendance collection
    final newPrefix = _getAttendanceDocPrefix(updatedLeaveType);
    for (final dateKey in sortedDates) {
      final attDocRef = fs.collection(AppConstants.colAttendance).doc('${newPrefix}_$dateKey');
      batch.set(
        attDocRef,
        {
          'date': dateKey,
          'dateKey': dateKey,
          'status': updatedLeaveType,
          'leaveType': updatedLeaveType,
          'title': resolvedTitle,
          'message': updatedMessage.trim(),
          'reason': updatedMessage.trim(),
          'customLeaveName': updatedCustomLeaveName?.trim(),
          'isWeekOff': updatedLeaveType == AppConstants.leaveTypeWeekOff,
          'isOfficeLeave': updatedLeaveType == AppConstants.leaveTypeOfficeLeave,
          'isPublicHoliday': updatedLeaveType == AppConstants.leaveTypePublicHoliday,
          'isEmergencyLeave': updatedLeaveType == AppConstants.leaveTypeEmergencyLeave,
          'isCustomLeave': updatedLeaveType == AppConstants.leaveTypeCustomLeave,
          'isCompanyLeave': true,
          'adminLeaveId': existingLeave.id,
          'createdBy': adminUser?.name ?? existingLeave.createdByName,
          'createdByUid': adminUser?.id ?? existingLeave.createdByUid,
          'updatedAt': FieldValue.serverTimestamp(),
        },
        SetOptions(merge: true),
      );
    }

    await batch.commit();

    // Optimistically update local cache
    final idx = _allLeaves.indexWhere((l) => l.id == existingLeave.id);
    if (idx >= 0) {
      _allLeaves[idx] = updatedLeave;
    } else {
      _allLeaves.add(updatedLeave);
    }
    _rebuildDateMap();
    notifyListeners();
  }

  /// Delete an Admin Leave entry and remove its dual-written attendance records
  Future<void> deleteAdminLeave(AdminLeave leave) async {
    final fs = _firestore ?? FirebaseFirestore.instance;
    final batch = fs.batch();

    // 1. Delete admin_leaves doc
    final docRef = fs.collection(AppConstants.colAdminLeaves).doc(leave.id);
    batch.delete(docRef);

    // 2. Delete corresponding attendance dual-written docs
    final prefix = _getAttendanceDocPrefix(leave.leaveType);
    for (final dateKey in leave.dates) {
      final attDocRef = fs.collection(AppConstants.colAttendance).doc('${prefix}_$dateKey');
      batch.delete(attDocRef);
    }

    await batch.commit();

    // Optimistically remove from local cache
    _allLeaves.removeWhere((l) => l.id == leave.id);
    _rebuildDateMap();
    notifyListeners();
  }

  @override
  void dispose() {
    _adminLeaveSubscription?.cancel();
    _legacyAttendanceLeaveSub?.cancel();
    super.dispose();
  }
}
