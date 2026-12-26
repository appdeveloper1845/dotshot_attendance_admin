import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import '../../core/constants/app_constants.dart';
import '../../core/exceptions/app_exception.dart';
import '../../core/services/firestore_service.dart';
import '../../core/services/logger_service.dart';
import '../../models/leave_request.dart';
import '../providers/shared_firestore_streams.dart';

/// Stateless Firestore repository for Leave Requests.
///
/// Reuses [SharedFirestoreStreams] for real-time reads (zero duplicate
/// listeners on `leave_requests`) and delegates atomic leave decisions to
/// [FirestoreService.processLeaveDecision].
class LeaveDataRepository {
  final FirebaseFirestore? _firestoreOverride;
  final FirestoreService? _firestoreServiceOverride;
  final SharedFirestoreStreams? sharedStreams;

  LeaveDataRepository({
    FirebaseFirestore? firestore,
    FirestoreService? firestoreService,
    this.sharedStreams,
  })  : _firestoreOverride = firestore,
        _firestoreServiceOverride = firestoreService;

  FirebaseFirestore? get _firestore =>
      _firestoreOverride ??
      (Firebase.apps.isNotEmpty ? FirebaseFirestore.instance : null);

  FirestoreService get _firestoreService =>
      _firestoreServiceOverride ?? FirestoreService.to;

  bool get hasFirestore => _firestore != null;

  static bool canProcessLeaves(String? role) {
    final r = (role ?? '').toLowerCase().trim();
    return r == AppConstants.roleAdmin ||
        r == AppConstants.roleManager ||
        r == 'super_admin';
  }

  /// Processes a leave approval or rejection with strict role & transition checks.
  Future<void> processDecision({
    required LeaveRequest request,
    required String decision, // 'Approved' or 'Rejected'
    required String actorUid,
    required String actorName,
    required String actorRole,
    String? adminRemarks,
  }) async {
    if (!canProcessLeaves(actorRole)) {
      throw AppException.permissionDenied(
        'Only authorized administrators or managers can review leave requests.',
      );
    }

    if (decision != 'Approved' && decision != 'Rejected') {
      throw AppException.validation('Invalid leave decision: $decision.');
    }

    if (!request.isPending) {
      throw AppException.validation(
        'Leave request has already been ${request.status.toLowerCase()}.',
      );
    }

    final fs = _firestore;
    if (fs == null) {
      throw AppException.network('Database unavailable. Please try again.');
    }

    try {
      await _firestoreService.processLeaveDecision(
        requestId: request.id,
        userId: request.userId ?? '',
        employeeId: request.employeeId,
        employeeName: request.employeeName,
        dates: request.dates,
        decision: decision,
        adminUid: actorUid,
        adminName: actorName,
        adminRemarks: adminRemarks,
        leaveType: request.leaveType,
      );
      LoggerService.info(
        'LeaveRepo',
        'Processed leave ${LoggerService.redact(request.id)} -> $decision.',
      );
    } catch (e) {
      LoggerService.error('LeaveRepo', 'Error processing leave decision', e);
      rethrow;
    }
  }
}
