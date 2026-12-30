import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import '../../core/constants/app_constants.dart';
import '../../core/exceptions/app_exception.dart';
import '../../core/services/logger_service.dart';
import '../../models/late_arrival_notice.dart';
import '../providers/shared_firestore_streams.dart';

/// Stateless Firestore repository for reviewing `late_arrival_notices`.
///
/// Guarantees:
/// - Only authorized `admin`, `super_admin`, or `manager` accounts may review.
/// - Managers CANNOT approve or reject their own late-arrival notice.
/// - `admin` / `super_admin` may review their own notice per business policy.
/// - Updates occur inside a Firestore transaction verifying `status == 'Pending'`
///   so duplicate or conflicting reviews are rejected atomically.
/// - Updates ONLY `status`, `reviewedAt`, `reviewedBy`, and `adminResponse`.
/// - Does NOT modify attendance, leave requests, working hours, or payroll.
class LateArrivalDataRepository {
  final FirebaseFirestore? _firestoreOverride;
  final SharedFirestoreStreams? sharedStreams;

  LateArrivalDataRepository({
    FirebaseFirestore? firestore,
    this.sharedStreams,
  }) : _firestoreOverride = firestore;

  FirebaseFirestore? get _firestore =>
      _firestoreOverride ??
      (Firebase.apps.isNotEmpty ? FirebaseFirestore.instance : null);

  bool get hasFirestore => _firestore != null;

  static String _normalizeRole(String? role) => (role ?? '').trim().toLowerCase();

  static bool isAdminRole(String? role) {
    final r = _normalizeRole(role);
    return r == AppConstants.roleAdmin ||
        r == 'super_admin' ||
        r == 'administrator';
  }

  static bool canReviewRole(String? role) {
    final r = _normalizeRole(role);
    return isAdminRole(r) || r == AppConstants.roleManager;
  }

  /// Checks whether [callerUid] with [callerRole] can review a notice belonging
  /// to [targetUid]. Managers cannot review their own notices.
  static ({bool allowed, String? reason}) checkReviewAuthorization({
    required String callerUid,
    required String? callerRole,
    required String targetUid,
  }) {
    if (callerUid.trim().isEmpty) {
      return (
        allowed: false,
        reason: 'Please sign in again to review late arrival messages.',
      );
    }
    if (!canReviewRole(callerRole)) {
      return (
        allowed: false,
        reason:
            'Only authorized administrators or managers can review late arrival messages.',
      );
    }
    if (targetUid.trim().isNotEmpty &&
        targetUid.trim() == callerUid.trim() &&
        !isAdminRole(callerRole)) {
      return (
        allowed: false,
        reason:
            'Managers cannot approve or reject their own late arrival notice.',
      );
    }
    return (allowed: true, reason: null);
  }

  /// Atomically approves or rejects a `Pending` late arrival notice inside a
  /// Firestore transaction.
  Future<void> reviewNotice({
    required LateArrivalNotice notice,
    required String decision, // 'Approved' | 'Rejected'
    required String actorUid,
    required String actorRole,
    String? adminResponse,
  }) async {
    final authCheck = checkReviewAuthorization(
      callerUid: actorUid,
      callerRole: actorRole,
      targetUid: notice.uid,
    );
    if (!authCheck.allowed) {
      throw AppException.permissionDenied(
        authCheck.reason ?? 'Unauthorized action.',
      );
    }

    if (decision != LateArrivalStatus.approved &&
        decision != LateArrivalStatus.rejected) {
      throw AppException.validation('Invalid decision: $decision.');
    }

    final responseError = LateArrivalNotice.validateAdminResponse(
      decision: decision,
      response: adminResponse,
    );
    if (responseError != null) {
      throw AppException.validation(responseError);
    }

    if (!notice.isPending) {
      throw AppException.validation(
        'This late arrival message has already been ${notice.status.toLowerCase()}.',
      );
    }

    final fs = _firestore;
    if (fs == null) {
      throw AppException.network('Database unavailable. Please try again.');
    }

    final trimmedResponse = adminResponse?.trim() ?? '';
    final persistedResponse = trimmedResponse.isEmpty ? null : trimmedResponse;
    final docRef =
        fs.collection(LateArrivalNotice.collectionName).doc(notice.id);

    try {
      await fs.runTransaction<void>((tx) async {
        final snap = await tx.get(docRef);
        if (!snap.exists || snap.data() == null) {
          throw AppException.validation('Late arrival notice no longer exists.');
        }

        final currentData = snap.data()!;
        final currentOwnerUid = (currentData['uid'] ?? '').toString().trim();
        final txAuthCheck = checkReviewAuthorization(
          callerUid: actorUid,
          callerRole: actorRole,
          targetUid: currentOwnerUid,
        );
        if (!txAuthCheck.allowed) {
          throw AppException.permissionDenied(
            txAuthCheck.reason ?? 'Unauthorized action.',
          );
        }

        final currentStatus =
            LateArrivalStatus.normalize(currentData['status']?.toString());
        if (currentStatus != LateArrivalStatus.pending) {
          throw AppException.validation(
            'This late arrival message has already been ${currentStatus.toLowerCase()}.',
          );
        }

        tx.update(docRef, {
          'status': decision,
          'reviewedAt': FieldValue.serverTimestamp(),
          'reviewedBy': actorUid.trim(),
          'adminResponse': persistedResponse,
        });
      });

      LoggerService.info(
        'LateArrivalRepo',
        'Reviewed notice ${LoggerService.redact(notice.id)} -> $decision.',
      );
    } on AppException {
      rethrow;
    } on FirebaseException catch (e) {
      LoggerService.error(
        'LateArrivalRepo',
        'Firebase error reviewing late arrival notice',
        e,
      );
      if (e.code == 'permission-denied') {
        throw AppException.permissionDenied(
          'Permission denied while updating this late arrival message.',
        );
      }
      if (e.code == 'unavailable') {
        throw AppException.network(
          'Network unavailable. Please check your connection and try again.',
        );
      }
      throw AppException.unknown('Failed to update late arrival message.');
    } catch (e) {
      LoggerService.error(
        'LateArrivalRepo',
        'Unexpected error reviewing late arrival notice',
        e,
      );
      rethrow;
    }
  }
}
