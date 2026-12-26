import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import '../../core/constants/app_constants.dart';
import '../../core/exceptions/app_exception.dart';
import '../../core/services/logger_service.dart';
import '../../core/services/notification_service.dart';
import '../../core/utils/batch_utils.dart';
import '../../models/app_notification.dart';

/// Stateless Firestore repository for Admin Notifications.
///
/// Security & data-integrity guarantees:
/// - Enforces admin/manager role checks before reading or mutating `admin_notifications`.
/// - Preserves `isRead` when writing deterministic event notifications (checks
///   document existence first instead of resetting `isRead: false` via merge).
/// - Uses chunked `BatchUtils.commitChunked` for bulk mark-read / clear-all so
///   operations never fail above Firestore's 500-op batch cap.
/// - Never fabricates notifications or silently swallows errors.
class NotificationDataRepository {
  final FirebaseFirestore? _firestoreOverride;
  final AdminNotificationService? _notificationServiceOverride;

  NotificationDataRepository({
    FirebaseFirestore? firestore,
    AdminNotificationService? notificationService,
  })  : _firestoreOverride = firestore,
        _notificationServiceOverride = notificationService;

  FirebaseFirestore? get _firestore =>
      _firestoreOverride ??
      (Firebase.apps.isNotEmpty ? FirebaseFirestore.instance : null);

  AdminNotificationService get _notificationService =>
      _notificationServiceOverride ?? AdminNotificationService();

  bool get hasFirestore => _firestore != null;

  static bool canAccessAdminNotifications(String? role) {
    final r = (role ?? '').toLowerCase().trim();
    return r == AppConstants.roleAdmin ||
        r == AppConstants.roleManager ||
        r == 'super_admin';
  }

  static bool canDeleteNotifications(String? role) {
    final r = (role ?? '').toLowerCase().trim();
    return r == AppConstants.roleAdmin || r == 'super_admin';
  }

  void _requireAdminAccess(String actorRole) {
    if (!canAccessAdminNotifications(actorRole)) {
      throw AppException.permissionDenied(
        'Only authorized administrators or managers can manage admin notifications.',
      );
    }
  }

  void _requireDeleteAccess(String actorRole) {
    if (!canDeleteNotifications(actorRole)) {
      throw AppException.permissionDenied(
        'Only administrators can permanently delete notifications.',
      );
    }
  }

  /// Bounded real-time stream on `admin_notifications`.
  Stream<QuerySnapshot<Map<String, dynamic>>> streamAdminNotifications({
    int limit = 100,
    bool ordered = true,
  }) {
    final fs = _firestore;
    if (fs == null) return const Stream.empty();
    final ref = fs.collection(AppConstants.colAdminNotifications);
    return (ordered ? ref.orderBy('createdAt', descending: true) : ref)
        .limit(limit)
        .snapshots();
  }

  /// Writes a deterministic event notification ONLY if it does not already exist,
  /// ensuring existing `isRead` / `read` status is NEVER reset to `false`.
  Future<bool> createNotificationIfAbsent({
    required AppNotification notification,
    required String actorRole,
  }) async {
    _requireAdminAccess(actorRole);
    if (notification.isExcluded) return false;

    final fs = _firestore;
    if (fs == null) return false;

    final docRef = fs
        .collection(AppConstants.colAdminNotifications)
        .doc(notification.id);

    try {
      final created = await fs.runTransaction<bool>((tx) async {
        final snap = await tx.get(docRef);
        if (snap.exists) {
          return false; // Preserve existing doc and its isRead state
        }
        tx.set(docRef, notification.toFirestore());
        return true;
      });
      return created;
    } catch (e) {
      LoggerService.error(
        'NotifRepo',
        'Failed to create notification if absent (${LoggerService.redact(notification.id)})',
        e,
      );
      rethrow;
    }
  }

  /// Marks a single notification read/unread without overwriting unrelated fields.
  Future<void> setReadStatus({
    required String id,
    required bool isRead,
    required String actorRole,
  }) async {
    _requireAdminAccess(actorRole);
    if (id.trim().isEmpty) {
      throw AppException.validation('Invalid notification ID.');
    }

    final fs = _firestore;
    if (fs == null) {
      throw AppException.network('Database unavailable. Please try again.');
    }

    try {
      await fs
          .collection(AppConstants.colAdminNotifications)
          .doc(id.trim())
          .update({'isRead': isRead, 'read': isRead});
    } catch (e) {
      LoggerService.error('NotifRepo', 'Error updating read status', e);
      rethrow;
    }
  }

  /// Marks all provided unread notifications as read in chunked batches.
  Future<void> markAllAsRead({
    required List<String> unreadIds,
    required String actorRole,
  }) async {
    _requireAdminAccess(actorRole);
    if (unreadIds.isEmpty) return;

    final fs = _firestore;
    if (fs == null) {
      throw AppException.network('Database unavailable. Please try again.');
    }

    try {
      final ops = <void Function(WriteBatch batch)>[
        for (final id in unreadIds)
          (batch) => batch.update(
                fs.collection(AppConstants.colAdminNotifications).doc(id),
                {'isRead': true, 'read': true},
              ),
      ];
      await BatchUtils.commitChunked(fs, ops);
      LoggerService.info(
        'NotifRepo',
        'Marked ${unreadIds.length} notifications as read.',
      );
    } catch (e) {
      LoggerService.error('NotifRepo', 'Error marking all read', e);
      rethrow;
    }
  }

  /// Deletes a single notification (admin-only).
  Future<void> deleteNotification({
    required String id,
    required String actorRole,
  }) async {
    _requireDeleteAccess(actorRole);
    if (id.trim().isEmpty) {
      throw AppException.validation('Invalid notification ID.');
    }

    final fs = _firestore;
    if (fs == null) {
      throw AppException.network('Database unavailable. Please try again.');
    }

    try {
      await fs
          .collection(AppConstants.colAdminNotifications)
          .doc(id.trim())
          .delete();
      LoggerService.info(
        'NotifRepo',
        'Deleted notification ${LoggerService.redact(id)}.',
      );
    } catch (e) {
      LoggerService.error('NotifRepo', 'Error deleting notification', e);
      rethrow;
    }
  }

  /// Clears all admin notifications in chunked batches (admin-only).
  Future<void> clearAllNotifications({required String actorRole}) async {
    _requireDeleteAccess(actorRole);

    final fs = _firestore;
    if (fs == null) {
      throw AppException.network('Database unavailable. Please try again.');
    }

    try {
      final snap = await fs.collection(AppConstants.colAdminNotifications).get();
      if (snap.docs.isEmpty) return;
      final ops = <void Function(WriteBatch batch)>[
        for (final doc in snap.docs) (batch) => batch.delete(doc.reference),
      ];
      await BatchUtils.commitChunked(fs, ops);
      LoggerService.info(
        'NotifRepo',
        'Cleared ${snap.docs.length} admin notifications.',
      );
    } catch (e) {
      LoggerService.error('NotifRepo', 'Error clearing notifications', e);
      rethrow;
    }
  }

  /// Sends a validated broadcast or targeted notification under the verified actor.
  Future<AppNotification> sendNotification({
    required String title,
    required String message,
    required String type,
    required String actorUid,
    required String actorName,
    required String actorRole,
    String? eventType,
    String? targetUid,
  }) async {
    _requireAdminAccess(actorRole);
    if (actorUid.trim().isEmpty) {
      throw AppException.unauthenticated(
        'Cannot send notification without a verified user UID.',
      );
    }
    if (title.trim().isEmpty || message.trim().isEmpty) {
      throw AppException.validation('Title and message are required.');
    }

    final now = DateTime.now().toUtc();
    final newId = 'admin_broadcast_${now.millisecondsSinceEpoch}';
    final cleanTarget = targetUid?.trim();
    final isBroadcast = cleanTarget == null ||
        cleanTarget.isEmpty ||
        cleanTarget == 'All Employees';

    final notif = AppNotification(
      id: newId,
      type: type.trim().isNotEmpty ? type.trim() : 'system',
      eventType: eventType ?? 'system_broadcast',
      title: title.trim(),
      description: message.trim(),
      time: 'Just now',
      userId: isBroadcast ? actorUid.trim() : cleanTarget,
      employeeName: actorName.trim().isNotEmpty ? actorName.trim() : 'Admin',
      isRead: false,
      targetPage: type.trim().isNotEmpty ? type.trim() : 'notifications',
      createdAt: now,
      dateKey: AppNotification.formatIstDateKey(now),
      metadata: {
        'senderUid': actorUid.trim(),
        'senderRole': actorRole.trim().toLowerCase(),
        'broadcast': isBroadcast,
      },
    );

    final fs = _firestore;
    if (fs == null) {
      throw AppException.network('Database unavailable. Please try again.');
    }

    try {
      await fs
          .collection(AppConstants.colAdminNotifications)
          .doc(newId)
          .set(notif.toFirestore());

      if (isBroadcast) {
        await _notificationService.sendBroadcastNotification(
          title: notif.title,
          message: notif.description,
          senderName: notif.employeeName ?? 'Admin',
          data: {'type': notif.type, 'eventType': notif.eventType},
        );
      } else {
        await _notificationService.sendNotificationToUser(
          targetUid: cleanTarget,
          title: notif.title,
          message: notif.description,
          type: notif.type,
          data: {'sender': notif.employeeName ?? 'Admin', 'eventType': notif.eventType},
        );
      }

      return notif;
    } catch (e) {
      LoggerService.error('NotifRepo', 'Error sending notification', e);
      rethrow;
    }
  }
}
