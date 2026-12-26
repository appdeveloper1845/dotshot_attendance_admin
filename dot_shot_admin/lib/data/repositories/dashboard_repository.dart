import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:intl/intl.dart';
import '../../core/constants/app_constants.dart';
import '../../core/services/firestore_service.dart';
import '../../core/services/logger_service.dart';
import '../providers/shared_firestore_streams.dart';

/// Stateless Firestore data repository for the Dashboard module.
///
/// Reuses [SharedFirestoreStreams] for `users`, `leave_requests`, and
/// `admin_leaves` so Dashboard creates ZERO duplicate listeners for shared
/// collections. Owns only Dashboard-specific bounded streams (today attendance,
/// selected month + 7-day cross-month window, tasks, current-month EOD reports,
/// and latest admin notifications).
class DashboardRepository {
  final FirebaseFirestore? _firestoreOverride;
  final SharedFirestoreStreams? _sharedStreamsOverride;

  DashboardRepository({
    FirebaseFirestore? firestore,
    SharedFirestoreStreams? sharedStreams,
  })  : _firestoreOverride = firestore,
        _sharedStreamsOverride = sharedStreams;

  FirebaseFirestore? get _firestore =>
      _firestoreOverride ??
      (Firebase.apps.isNotEmpty ? FirebaseFirestore.instance : null);

  bool get hasFirestore => _firestore != null;

  SharedFirestoreStreams? get sharedStreams => _sharedStreamsOverride;

  /// Stream of attendance documents for a single IST date (`YYYY-MM-DD`).
  Stream<QuerySnapshot<Map<String, dynamic>>>? streamAttendanceForDate(
    String dateKey,
  ) {
    final fs = _firestore;
    if (fs == null) return null;
    return fs
        .collection(AppConstants.colAttendance)
        .where('date', isEqualTo: dateKey)
        .snapshots();
  }

  /// Stream of attendance documents spanning an inclusive date range
  /// (`YYYY-MM-DD` strings). Used for the 7-day overview chart including
  /// cross-month boundaries.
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

  /// Stream of recent tasks (bounded to protect read costs on large teams).
  Stream<QuerySnapshot<Map<String, dynamic>>>? streamTasks({int limit = 250}) {
    final fs = _firestore;
    if (fs == null) return null;
    return fs
        .collection(AppConstants.colTasks)
        .orderBy('createdAt', descending: true)
        .limit(limit)
        .snapshots();
  }

  /// Stream of EOD reports for a given month prefix (`YYYY-MM`).
  Stream<QuerySnapshot<Map<String, dynamic>>>? streamEodReportsForMonth(
    String monthKey,
  ) {
    final fs = _firestore;
    if (fs == null) return null;
    return fs
        .collection(AppConstants.colEodReports)
        .where('date', isGreaterThanOrEqualTo: '$monthKey-01')
        .where('date', isLessThanOrEqualTo: '$monthKey-31')
        .snapshots();
  }

  /// Stream of latest admin notifications ordered newest-first.
  Stream<QuerySnapshot<Map<String, dynamic>>>? streamRecentNotifications({
    int limit = 100,
  }) {
    final fs = _firestore;
    if (fs == null) return null;
    return fs
        .collection(AppConstants.colAdminNotifications)
        .orderBy('createdAt', descending: true)
        .limit(limit)
        .snapshots();
  }

  /// Marks a single admin notification read without resetting unrelated fields.
  Future<void> markNotificationRead(String notificationId) async {
    final fs = _firestore;
    final id = notificationId.trim();
    if (fs == null || id.isEmpty) return;
    try {
      await fs.collection(AppConstants.colAdminNotifications).doc(id).update({
        'isRead': true,
        'read': true,
        'readAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      LoggerService.warn('DashboardRepo', 'Failed to mark notification read', e);
    }
  }

  /// Parses `"MMMM yyyy"` (e.g. `"December 2026"`) into a month-start [DateTime].
  static DateTime parseMonthLabel(String monthLabel) {
    try {
      return DateFormat('MMMM yyyy').parse(monthLabel.trim());
    } catch (_) {
      final now = FirestoreService.nowIst;
      return DateTime(now.year, now.month, 1);
    }
  }

  /// Formats a [DateTime] into `"MMMM yyyy"`.
  static String formatMonthLabel(DateTime date) =>
      DateFormat('MMMM yyyy').format(date);

  /// Computes an inclusive `(startDateKey, endDateKey)` range covering the
  /// entire [monthLabel] PLUS the preceding 6 days so cross-month 7-day charts
  /// never show zeroed adjacent-month days.
  static ({String start, String end, DateTime monthStart, DateTime monthEnd})
      chartDateRangeForMonth(String monthLabel) {
    final monthStart = parseMonthLabel(monthLabel);
    final monthEnd = DateTime(monthStart.year, monthStart.month + 1, 0);
    final rangeStart = monthStart.subtract(const Duration(days: 6));
    return (
      start: FirestoreService.formatDateKey(rangeStart),
      end: FirestoreService.formatDateKey(monthEnd),
      monthStart: monthStart,
      monthEnd: monthEnd,
    );
  }
}
