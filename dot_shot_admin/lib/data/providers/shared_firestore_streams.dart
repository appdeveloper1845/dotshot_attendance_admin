import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:get/get.dart';
import '../../core/constants/app_constants.dart';
import '../../core/services/logger_service.dart';

/// Centralized Firestore broadcast stream manager so multiple repositories and
/// controllers share a single real-time listener per core collection instead of
/// opening duplicate `.snapshots()` subscriptions on app startup.
class SharedFirestoreStreams extends GetxService {
  final FirebaseFirestore? _firestoreOverride;

  SharedFirestoreStreams({FirebaseFirestore? firestore})
      : _firestoreOverride = firestore;

  static SharedFirestoreStreams get to => Get.find<SharedFirestoreStreams>();

  FirebaseFirestore? get _firestore =>
      _firestoreOverride ?? (Firebase.apps.isNotEmpty ? FirebaseFirestore.instance : null);

  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _usersSub;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _leavesSub;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _adminLeavesSub;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _lateArrivalsSub;

  final Rxn<QuerySnapshot<Map<String, dynamic>>> usersSnapshot =
      Rxn<QuerySnapshot<Map<String, dynamic>>>();
  final Rxn<QuerySnapshot<Map<String, dynamic>>> leaveRequestsSnapshot =
      Rxn<QuerySnapshot<Map<String, dynamic>>>();
  final Rxn<QuerySnapshot<Map<String, dynamic>>> adminLeavesSnapshot =
      Rxn<QuerySnapshot<Map<String, dynamic>>>();
  final Rxn<QuerySnapshot<Map<String, dynamic>>> lateArrivalNoticesSnapshot =
      Rxn<QuerySnapshot<Map<String, dynamic>>>();

  final RxnString usersError = RxnString();
  final RxnString leavesError = RxnString();
  final RxnString adminLeavesError = RxnString();
  final RxnString lateArrivalsError = RxnString();

  final RxBool isActive = false.obs;

  /// Number of live shared Firestore subscriptions currently attached.
  int get activeListenerCount {
    int count = 0;
    if (_usersSub != null) count++;
    if (_leavesSub != null) count++;
    if (_adminLeavesSub != null) count++;
    if (_lateArrivalsSub != null) count++;
    return count;
  }

  /// Starts shared listeners once an admin session is authenticated.
  void start() {
    final fs = _firestore;
    if (fs == null || isActive.value) return;
    isActive.value = true;

    _usersSub = fs
        .collection(AppConstants.colUsers)
        .snapshots()
        .listen(
          (snap) {
            usersError.value = null;
            usersSnapshot.value = snap;
          },
          onError: (err) {
            usersError.value = err.toString();
            LoggerService.error('SharedStreams', 'users listener error', err);
          },
        );

    _leavesSub = fs
        .collection(AppConstants.colLeaveRequests)
        .orderBy('appliedAt', descending: true)
        .limit(500)
        .snapshots()
        .listen(
          (snap) {
            leavesError.value = null;
            leaveRequestsSnapshot.value = snap;
          },
          onError: (err) {
            leavesError.value = err.toString();
            LoggerService.error('SharedStreams', 'leave_requests listener error', err);
          },
        );

    _adminLeavesSub = fs
        .collection(AppConstants.colAdminLeaves)
        .snapshots()
        .listen(
          (snap) {
            adminLeavesError.value = null;
            adminLeavesSnapshot.value = snap;
          },
          onError: (err) {
            adminLeavesError.value = err.toString();
            LoggerService.error('SharedStreams', 'admin_leaves listener error', err);
          },
        );

    _lateArrivalsSub = fs
        .collection(AppConstants.colLateArrivalNotices)
        .orderBy('submittedAt', descending: true)
        .limit(500)
        .snapshots()
        .listen(
          (snap) {
            lateArrivalsError.value = null;
            lateArrivalNoticesSnapshot.value = snap;
          },
          onError: (err) {
            lateArrivalsError.value = err.toString();
            LoggerService.error(
              'SharedStreams',
              'late_arrival_notices listener error',
              err,
            );
          },
        );

    LoggerService.info(
      'SharedStreams',
      'Started $activeListenerCount shared Firestore listeners.',
    );
  }

  /// Cancels all shared listeners (e.g., on logout or disposal).
  void stop() {
    _usersSub?.cancel();
    _usersSub = null;
    _leavesSub?.cancel();
    _leavesSub = null;
    _adminLeavesSub?.cancel();
    _adminLeavesSub = null;
    _lateArrivalsSub?.cancel();
    _lateArrivalsSub = null;

    usersSnapshot.value = null;
    leaveRequestsSnapshot.value = null;
    adminLeavesSnapshot.value = null;
    lateArrivalNoticesSnapshot.value = null;
    usersError.value = null;
    leavesError.value = null;
    adminLeavesError.value = null;
    lateArrivalsError.value = null;
    isActive.value = false;
    LoggerService.info('SharedStreams', 'Stopped shared Firestore listeners.');
  }

  @override
  void onClose() {
    stop();
    super.onClose();
  }
}
