import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:get/get.dart';
import '../constants/app_constants.dart';
import '../utils/batch_utils.dart';
import 'logger_service.dart';

/// Spark-tier compatible push notification dispatcher.
///
/// Replaces the removed client-side Admin SDK `FcmSenderService`. Instead of
/// embedding privileged credentials in the Flutter client, this service writes
/// authorized push job documents into `push_dispatch_queue`, which are picked up
/// and delivered by the project's server-side dispatcher
/// (`backend/fcm_dispatcher/fcm_dispatcher.js` via GitHub Actions).
class PushDispatchService extends GetxService {
  final FirebaseFirestore? _firestoreOverride;
  final FirebaseAuth? _authOverride;

  PushDispatchService({
    FirebaseFirestore? firestore,
    FirebaseAuth? auth,
  })  : _firestoreOverride = firestore,
        _authOverride = auth;

  static PushDispatchService get to => Get.find<PushDispatchService>();

  static const int maxTitleLength = 200;
  static const int maxBodyLength = 1000;

  FirebaseFirestore? get _firestore =>
      _firestoreOverride ?? (Firebase.apps.isNotEmpty ? FirebaseFirestore.instance : null);

  FirebaseAuth? get _auth =>
      _authOverride ?? (Firebase.apps.isNotEmpty ? FirebaseAuth.instance : null);

  /// Builds a validated `push_dispatch_queue` payload compatible with the
  /// companion employee app's `fcm_dispatcher.js` and `firestore.rules`.
  static Map<String, dynamic> buildJobPayload({
    required String senderUid,
    required String targetScope, // 'user' or 'admins'
    String? targetUserId,
    required String title,
    required String body,
    String channelId = 'attendance_notifications',
    Map<String, dynamic>? data,
    bool isAdmin = true,
    Object? createdAt,
  }) {
    final trimmedTitle = title.trim();
    final safeTitle = trimmedTitle.length > maxTitleLength
        ? trimmedTitle.substring(0, maxTitleLength)
        : trimmedTitle;
    final trimmedBody = body.trim();
    final safeBody = trimmedBody.length > maxBodyLength
        ? trimmedBody.substring(0, maxBodyLength)
        : trimmedBody;

    final stringData = <String, String>{};
    if (data != null) {
      data.forEach((k, v) {
        if (v != null) stringData[k] = v.toString();
      });
    }

    return <String, dynamic>{
      'senderUid': senderUid.trim(),
      'isAdmin': isAdmin,
      'targetScope': targetScope,
      if (targetUserId != null && targetUserId.trim().isNotEmpty)
        'targetUserId': targetUserId.trim(),
      'title': safeTitle,
      'body': safeBody,
      'channelId': channelId,
      'data': stringData,
      'status': 'pending',
      'createdAt': createdAt ?? FieldValue.serverTimestamp(),
    };
  }

  /// Enqueue a push notification job targeting a single employee UID.
  Future<bool> enqueueToUser({
    required String targetUserId,
    required String title,
    required String body,
    String channelId = 'attendance_notifications',
    Map<String, dynamic>? data,
    String? senderUidOverride,
  }) async {
    final target = targetUserId.trim();
    if (target.isEmpty || title.trim().isEmpty) return false;

    final fs = _firestore;
    final senderUid = senderUidOverride?.trim().isNotEmpty == true
        ? senderUidOverride!.trim()
        : (_auth?.currentUser?.uid ?? '');

    if (fs == null || senderUid.isEmpty) {
      LoggerService.warn(
        'PushDispatch',
        'Skipped push enqueue: Firestore unavailable or unauthenticated.',
      );
      return false;
    }

    try {
      final docRef = fs.collection(AppConstants.colPushDispatchQueue).doc();
      final payload = buildJobPayload(
        senderUid: senderUid,
        targetScope: 'user',
        targetUserId: target,
        title: title,
        body: body,
        channelId: channelId,
        data: data,
      );
      await docRef.set(payload);
      LoggerService.info(
        'PushDispatch',
        'Enqueued push job ${docRef.id} for user ${LoggerService.redact(target)}.',
      );
      return true;
    } catch (e) {
      LoggerService.error('PushDispatch', 'Failed to enqueue user push job', e);
      return false;
    }
  }

  /// Enqueue individual push jobs for multiple recipients using chunked batches.
  /// Uses `targetScope: 'user'` per recipient so it works seamlessly with the
  /// existing `backend/fcm_dispatcher/fcm_dispatcher.js` without backend changes.
  Future<int> enqueueToUsers({
    required Iterable<String> targetUserIds,
    required String title,
    required String body,
    String channelId = 'attendance_notifications',
    Map<String, dynamic>? data,
    String? senderUidOverride,
  }) async {
    final uniqueTargets = targetUserIds
        .map((id) => id.trim())
        .where((id) => id.isNotEmpty)
        .toSet()
        .toList();

    if (uniqueTargets.isEmpty || title.trim().isEmpty) return 0;

    final fs = _firestore;
    final senderUid = senderUidOverride?.trim().isNotEmpty == true
        ? senderUidOverride!.trim()
        : (_auth?.currentUser?.uid ?? '');

    if (fs == null || senderUid.isEmpty) {
      LoggerService.warn(
        'PushDispatch',
        'Skipped batch push enqueue: Firestore unavailable or unauthenticated.',
      );
      return 0;
    }

    try {
      final col = fs.collection(AppConstants.colPushDispatchQueue);
      final ops = uniqueTargets.map((uid) {
        final docRef = col.doc();
        final payload = buildJobPayload(
          senderUid: senderUid,
          targetScope: 'user',
          targetUserId: uid,
          title: title,
          body: body,
          channelId: channelId,
          data: data,
        );
        return (WriteBatch batch) => batch.set(docRef, payload);
      }).toList();

      final count = await BatchUtils.commitChunked(fs, ops);
      LoggerService.info('PushDispatch', 'Enqueued $count push job(s).');
      return count;
    } catch (e) {
      LoggerService.error('PushDispatch', 'Failed to enqueue batch push jobs', e);
      return 0;
    }
  }

  /// Enqueue a push notification job targeting all registered admin devices.
  Future<bool> enqueueToAdmins({
    required String title,
    required String body,
    String channelId = 'admin_notifications',
    Map<String, dynamic>? data,
    String? senderUidOverride,
  }) async {
    if (title.trim().isEmpty) return false;
    final fs = _firestore;
    final senderUid = senderUidOverride?.trim().isNotEmpty == true
        ? senderUidOverride!.trim()
        : (_auth?.currentUser?.uid ?? '');

    if (fs == null || senderUid.isEmpty) {
      LoggerService.warn(
        'PushDispatch',
        'Skipped admin push enqueue: Firestore unavailable or unauthenticated.',
      );
      return false;
    }

    try {
      final docRef = fs.collection(AppConstants.colPushDispatchQueue).doc();
      final payload = buildJobPayload(
        senderUid: senderUid,
        targetScope: 'admins',
        title: title,
        body: body,
        channelId: channelId,
        data: data,
      );
      await docRef.set(payload);
      LoggerService.info('PushDispatch', 'Enqueued admin push job ${docRef.id}.');
      return true;
    } catch (e) {
      LoggerService.error('PushDispatch', 'Failed to enqueue admin push job', e);
      return false;
    }
  }
}
