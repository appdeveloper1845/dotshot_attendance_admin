import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:get/get.dart';
import '../constants/app_constants.dart';
import 'logger_service.dart';
import 'push_dispatch_service.dart';

class FirestoreService extends GetxService {
  /// Current DateTime in configured Indian Standard Time (IST, UTC+5:30).
  /// NOTE: For duration differences between two instants, always compare UTC
  /// or local `DateTime.now()` values directly — never subtract a local
  /// Timestamp.toDate() from this shifted wall-clock value.
  static DateTime get nowIst =>
      DateTime.now().toUtc().add(const Duration(hours: 5, minutes: 30));

  static final FirestoreService _instance = FirestoreService._internal();
  factory FirestoreService() => _instance;
  FirestoreService._internal();

  static FirestoreService get to {
    if (Get.isRegistered<FirestoreService>()) {
      return Get.find<FirestoreService>();
    }
    return _instance;
  }

  FirebaseFirestore? get firestore =>
      Firebase.apps.isNotEmpty ? FirebaseFirestore.instance : null;

  PushDispatchService get _pushDispatcher {
    if (Get.isRegistered<PushDispatchService>()) {
      return Get.find<PushDispatchService>();
    }
    return PushDispatchService();
  }

  // Collection references
  CollectionReference<Map<String, dynamic>>? get usersRef =>
      firestore?.collection(AppConstants.colUsers);

  CollectionReference<Map<String, dynamic>>? get attendanceRef =>
      firestore?.collection(AppConstants.colAttendance);

  CollectionReference<Map<String, dynamic>>? get leaveRequestsRef =>
      firestore?.collection(AppConstants.colLeaveRequests);

  CollectionReference<Map<String, dynamic>>? get tasksRef =>
      firestore?.collection(AppConstants.colTasks);

  CollectionReference<Map<String, dynamic>>? get eodReportsRef =>
      firestore?.collection(AppConstants.colEodReports);

  CollectionReference<Map<String, dynamic>>? get chatsRef =>
      firestore?.collection(AppConstants.colChats);

  CollectionReference<Map<String, dynamic>>? userNotificationsRef(String uid) =>
      firestore?.collection(AppConstants.colUsers).doc(uid).collection(AppConstants.colNotifications);

  CollectionReference<Map<String, dynamic>>? chatMessagesRef(String employeeUid) =>
      firestore?.collection(AppConstants.colChats).doc(employeeUid).collection(AppConstants.colMessages);

  /// Safe date parsing from Timestamp, String, DateTime or int
  static DateTime? parseDateTime(dynamic value) {
    if (value == null) return null;
    if (value is Timestamp) return value.toDate();
    if (value is DateTime) return value;
    if (value is int) return DateTime.fromMillisecondsSinceEpoch(value);
    if (value is String && value.isNotEmpty) return DateTime.tryParse(value);
    return null;
  }

  /// Format date as YYYY-MM-DD
  static String formatDateKey(DateTime date) {
    final y = date.year.toString().padLeft(4, '0');
    final m = date.month.toString().padLeft(2, '0');
    final d = date.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  /// Canonical attendance doc ID: {employeeId}_{YYYY-MM-DD}
  static String getAttendanceId(String employeeId, String dateKey) {
    return '${employeeId.trim()}_${dateKey.trim()}';
  }

  /// Atomically approve or reject a leave request:
  /// 1. Updates leave_requests/{requestId}
  /// 2. If approved, updates/creates attendance/{empId_date} for all covered dates
  /// 3. Creates an in-app notification in users/{userId}/notifications
  Future<void> processLeaveDecision({
    required String requestId,
    required String userId,
    required String employeeId,
    String? employeeName,
    required List<String> dates,
    required String decision, // 'Approved' or 'Rejected'
    required String adminUid,
    required String adminName,
    String? adminRemarks,
    String leaveType = 'Leave',
  }) async {
    final fs = firestore;
    if (fs == null) {
      LoggerService.warn('FirestoreService', 'Firestore uninitialized. Skipping processLeaveDecision.');
      return;
    }

    final batch = fs.batch();
    final now = FieldValue.serverTimestamp();

    String targetUid = userId.trim();
    if (targetUid.isEmpty && employeeId.trim().isNotEmpty) {
      try {
        final userSnap = await fs
            .collection(AppConstants.colUsers)
            .where('employeeId', isEqualTo: employeeId.trim())
            .limit(1)
            .get();
        if (userSnap.docs.isNotEmpty) {
          targetUid = userSnap.docs.first.id;
        }
      } catch (e) {
        LoggerService.warn('FirestoreService', 'Could not lookup user by employeeId', e);
      }
    }

    // 1. Update leave request document immediately in Cloud Firestore
    final leaveDocRef = fs.collection(AppConstants.colLeaveRequests).doc(requestId);
    batch.update(leaveDocRef, {
      'status': decision,
      'actionBy': adminUid,
      'reviewedBy': adminName,
      'adminRemarks': adminRemarks ?? '',
      'adminComment': adminRemarks ?? '',
      if (decision == 'Rejected') 'rejectionReason': adminRemarks ?? '',
      'reviewedAt': now,
      'updatedAt': now,
      if (decision == 'Approved') 'approvedAt': now,
      if (decision == 'Rejected') 'rejectedAt': now,
    });

    // 2. Synchronize attendance records atomically
    if (decision == 'Approved') {
      for (final date in dates) {
        if (date.trim().isEmpty) continue;
        final attendanceId = getAttendanceId(employeeId, date.trim());
        final attDocRef = fs.collection(AppConstants.colAttendance).doc(attendanceId);

        batch.set(
          attDocRef,
          {
            'employeeId': employeeId.trim(),
            'empId': employeeId.trim(),
            'uid': targetUid.isNotEmpty ? targetUid : userId.trim(),
            'userId': targetUid.isNotEmpty ? targetUid : userId.trim(),
            if (employeeName != null && employeeName.trim().isNotEmpty) ...{
              'employeeName': employeeName.trim(),
              'name': employeeName.trim(),
              'Username': employeeName.trim(),
              'displayName': employeeName.trim(),
            },
            'date': date.trim(),
            'status': AppConstants.statusLeave,
            'leaveType': leaveType,
            'leaveReason': adminRemarks ?? 'Approved by Admin',
            'leaveStatus': 'Approved',
            'workingHours': '00h 00m',
            'updatedAt': now,
          },
          SetOptions(merge: true),
        );
      }
    } else if (decision == 'Rejected') {
      for (final date in dates) {
        if (date.trim().isEmpty) continue;
        final attendanceId = getAttendanceId(employeeId, date.trim());
        final attDocRef = fs.collection(AppConstants.colAttendance).doc(attendanceId);

        // Preserve any valid check-in record if the employee actually worked that day.
        bool hasExistingPunch = false;
        try {
          final existing = await attDocRef.get();
          if (existing.exists) {
            final d = existing.data();
            hasExistingPunch = d?['checkInTime'] != null || d?['checkIn'] != null;
          }
        } catch (e) {
          LoggerService.warn('FirestoreService', 'Could not inspect existing attendance doc', e);
        }

        final rejectionPatch = <String, dynamic>{
          'employeeId': employeeId.trim(),
          'empId': employeeId.trim(),
          'uid': targetUid.isNotEmpty ? targetUid : userId.trim(),
          'userId': targetUid.isNotEmpty ? targetUid : userId.trim(),
          if (employeeName != null && employeeName.trim().isNotEmpty) ...{
            'employeeName': employeeName.trim(),
            'name': employeeName.trim(),
            'Username': employeeName.trim(),
            'displayName': employeeName.trim(),
          },
          'date': date.trim(),
          'leaveStatus': 'Rejected',
          'rejectionReason': adminRemarks ?? 'Declined by Admin',
          'adminRemarks': adminRemarks ?? 'Declined by Admin',
          'updatedAt': now,
          if (!hasExistingPunch) 'status': AppConstants.statusAbsent,
          if (!hasExistingPunch) 'workingHours': '00h 00m',
        };

        batch.set(attDocRef, rejectionPatch, SetOptions(merge: true));
      }
    }

    // 3. Create deterministic in-app notification for the employee using resolved targetUid.
    // Never overwrite an existing notification so `isRead` is never reset to false.
    if (targetUid.isNotEmpty) {
      final notifDocId = 'leave_decision_${requestId}_${decision.toLowerCase()}';
      final notifDocRef = fs
          .collection(AppConstants.colUsers)
          .doc(targetUid)
          .collection(AppConstants.colNotifications)
          .doc(notifDocId);

      bool alreadyExists = false;
      try {
        final existingNotif = await notifDocRef.get();
        alreadyExists = existingNotif.exists;
      } catch (e) {
        LoggerService.warn('FirestoreService', 'Could not check existing leave notification', e);
      }

      if (!alreadyExists) {
        batch.set(notifDocRef, {
          'id': notifDocId,
          'title': 'Leave Request $decision',
          'message': decision == 'Approved'
              ? 'Your leave request for ${dates.join(", ")} has been approved by $adminName.'
              : 'Your leave request for ${dates.join(", ")} was declined. Reason: ${adminRemarks ?? "Not specified"}.',
          'type': 'leave_request_updated',
          'isRead': false,
          'createdAt': now,
          'data': {
            'requestId': requestId,
            'status': decision,
            'dates': dates,
          },
        });
      }
    }

    await batch.commit();
    LoggerService.info('FirestoreService', 'Processed leave decision: $requestId -> $decision');

    // Enqueue Spark-compatible push dispatch job (no client-side private key)
    if (targetUid.isNotEmpty) {
      unawaited(
        _pushDispatcher.enqueueToUser(
          targetUserId: targetUid,
          senderUidOverride: adminUid,
          title: 'Leave Request $decision',
          body: decision == 'Approved'
              ? 'Your leave request for ${dates.join(", ")} has been approved by $adminName.'
              : 'Your leave request for ${dates.join(", ")} was declined. Reason: ${adminRemarks ?? "Not specified"}.',
          channelId: 'attendance_notifications',
          data: {
            'type': 'leave_request_updated',
            'targetPage': 'leave_requests',
            'status': decision,
            'requestId': requestId,
          },
        ),
      );
    }
  }

  /// Create a task and notify the assigned employee
  Future<String> createTaskWithNotification({
    required String title,
    required String project,
    required String description,
    required String priority,
    required String assignedToUid,
    String? assignedToName,
    required String assignedByUid,
    required String assignedByName,
    required String dueDate,
  }) async {
    final fs = firestore;
    if (fs == null) {
      LoggerService.warn('FirestoreService', 'Firestore uninitialized. Skipping createTaskWithNotification.');
      return 'task_${DateTime.now().millisecondsSinceEpoch}';
    }

    final batch = fs.batch();
    final taskDocRef = fs.collection(AppConstants.colTasks).doc();
    final now = FieldValue.serverTimestamp();
    final targetAssigneeName = (assignedToName != null && assignedToName.trim().isNotEmpty)
        ? assignedToName.trim()
        : 'Team member';

    batch.set(taskDocRef, {
      'title': title.trim(),
      'project': project.trim().isNotEmpty ? project.trim() : 'General',
      'description': description.trim(),
      'priority': priority,
      'status': 'Pending',
      'assignedTo': assignedToUid.trim(),
      'assignedToUid': assignedToUid.trim(),
      'assignedEmployeeId': assignedToUid.trim(),
      'assignedEmployeeName': targetAssigneeName,
      'assignedToName': targetAssigneeName,
      'assigneeName': targetAssigneeName,
      'employeeName': targetAssigneeName,
      'assignedBy': assignedByName.trim(),
      'assignedByUid': assignedByUid.trim(),
      'dueDate': dueDate.trim(),
      'createdAt': now,
      'updatedAt': now,
    });

    if (assignedToUid.trim().isNotEmpty) {
      final notifDocRef = fs
          .collection(AppConstants.colUsers)
          .doc(assignedToUid.trim())
          .collection(AppConstants.colNotifications)
          .doc();
      batch.set(notifDocRef, {
        'id': notifDocRef.id,
        'title': 'New Task Assigned',
        'message': '$assignedByName assigned you: "$title" (${priority.toUpperCase()} priority, due: $dueDate)',
        'type': 'task_added',
        'isRead': false,
        'createdAt': now,
        'data': {
          'taskId': taskDocRef.id,
          'title': title,
          'priority': priority,
        },
      });
    }

    await batch.commit();

    // Enqueue Spark-compatible push dispatch job
    if (assignedToUid.trim().isNotEmpty) {
      unawaited(
        _pushDispatcher.enqueueToUser(
          targetUserId: assignedToUid.trim(),
          senderUidOverride: assignedByUid,
          title: 'New Task Assigned',
          body: '$assignedByName assigned you: "$title" (${priority.toUpperCase()} priority, due: $dueDate)',
          channelId: 'attendance_notifications',
          data: {
            'type': 'task_added',
            'targetPage': 'tasks',
            'taskId': taskDocRef.id,
          },
        ),
      );
    }

    return taskDocRef.id;
  }
}
