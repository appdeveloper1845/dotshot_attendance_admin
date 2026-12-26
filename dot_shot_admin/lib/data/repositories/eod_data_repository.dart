import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import '../../core/constants/app_constants.dart';
import '../../core/exceptions/app_exception.dart';
import '../../core/services/logger_service.dart';

/// Stateless Firestore repository for EOD Reports.
///
/// Uses bounded month-range queries (`YYYY-MM-01` .. `YYYY-MM-31`) instead of
/// streaming the entire `eod_reports` collection, and preserves all
/// employee-submitted report fields during admin review.
class EodDataRepository {
  final FirebaseFirestore? _firestoreOverride;

  EodDataRepository({FirebaseFirestore? firestore})
      : _firestoreOverride = firestore;

  FirebaseFirestore? get _firestore =>
      _firestoreOverride ??
      (Firebase.apps.isNotEmpty ? FirebaseFirestore.instance : null);

  bool get hasFirestore => _firestore != null;

  static bool canReviewReports(String? role) {
    final r = (role ?? '').toLowerCase().trim();
    return r == AppConstants.roleAdmin ||
        r == AppConstants.roleManager ||
        r == 'super_admin';
  }

  /// Streams EOD reports bounded to a single calendar month (`monthKey` = `YYYY-MM`).
  Stream<QuerySnapshot<Map<String, dynamic>>> streamReportsForMonth(
    String monthKey, {
    int limit = 500,
  }) {
    final fs = _firestore;
    if (fs == null) {
      return const Stream.empty();
    }
    return fs
        .collection(AppConstants.colEodReports)
        .where('date', isGreaterThanOrEqualTo: '$monthKey-01')
        .where('date', isLessThanOrEqualTo: '$monthKey-31')
        .orderBy('date', descending: true)
        .limit(limit)
        .snapshots();
  }

  /// Marks an employee-submitted report as reviewed without mutating any
  /// original report content (`tasks`, `remark`, `tomorrow`, `hours`, `date`).
  Future<void> reviewReport({
    required String docId,
    required String actorUid,
    required String actorName,
    required String actorRole,
  }) async {
    if (!canReviewReports(actorRole)) {
      throw AppException.permissionDenied(
        'Only authorized administrators or managers can review EOD reports.',
      );
    }
    if (docId.trim().isEmpty) {
      throw AppException.validation('Invalid report ID.');
    }

    final fs = _firestore;
    if (fs == null) {
      throw AppException.network('Database unavailable. Please try again.');
    }

    final reviewer = actorName.trim().isNotEmpty
        ? actorName.trim()
        : (actorUid.trim().isNotEmpty ? actorUid.trim() : 'Admin');

    try {
      await fs.collection(AppConstants.colEodReports).doc(docId).update({
        'reviewedBy': reviewer,
        'reviewedByUid': actorUid.trim(),
        'reviewedAt': FieldValue.serverTimestamp(),
      });
      LoggerService.info(
        'EodRepo',
        'Marked EOD report ${LoggerService.redact(docId)} as reviewed.',
      );
    } catch (e) {
      LoggerService.error('EodRepo', 'Error reviewing EOD report', e);
      rethrow;
    }
  }
}
