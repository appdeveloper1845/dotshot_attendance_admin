import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import '../../core/constants/app_constants.dart';
import '../../core/exceptions/app_exception.dart';
import '../../core/services/logger_service.dart';
import '../../models/employee.dart';
import '../providers/shared_firestore_streams.dart';

/// Stateless Firestore repository for Employee management.
///
/// Reuses [SharedFirestoreStreams] for real-time reads (zero duplicate
/// listeners on `users`) and enforces strict `uid` identity and role
/// authorization checks before every mutation.
class EmployeeDataRepository {
  final FirebaseFirestore? _firestoreOverride;
  final SharedFirestoreStreams? sharedStreams;

  EmployeeDataRepository({
    FirebaseFirestore? firestore,
    this.sharedStreams,
  }) : _firestoreOverride = firestore;

  FirebaseFirestore? get _firestore =>
      _firestoreOverride ??
      (Firebase.apps.isNotEmpty ? FirebaseFirestore.instance : null);

  bool get hasFirestore => _firestore != null;

  static bool isAdminRole(String? role) {
    final r = (role ?? '').toLowerCase().trim();
    return r == AppConstants.roleAdmin || r == 'super_admin';
  }

  static bool isPrivilegedRole(String? role) {
    final r = (role ?? '').toLowerCase().trim();
    return isAdminRole(r) || r == AppConstants.roleManager;
  }

  /// Creates an employee directory profile in `users/{uid}`.
  ///
  /// Security rules enforced here (in addition to Firestore security rules):
  /// - Always forces `role: 'employee'` so client-side creation can never
  ///   self-provision or escalate admin/manager access.
  /// - Validates required name, email, and employee ID fields.
  Future<Employee> addEmployee(
    Employee employee, {
    required String actorUid,
    required String actorRole,
  }) async {
    if (!isPrivilegedRole(actorRole)) {
      throw AppException.permissionDenied(
        'Only authorized administrators or managers can add employees.',
      );
    }

    final cleanName = employee.name.trim();
    final cleanEmail = employee.email.trim().toLowerCase();
    final cleanId = employee.id.trim().toUpperCase();

    if (cleanName.isEmpty) {
      throw AppException.validation('Employee full name is required.');
    }
    if (cleanEmail.isEmpty || !cleanEmail.contains('@')) {
      throw AppException.validation('A valid work email address is required.');
    }
    if (cleanId.isEmpty) {
      throw AppException.validation('Employee ID is required.');
    }

    final fs = _firestore;
    if (fs == null) {
      throw AppException.network('Database unavailable. Please try again.');
    }

    final docId = employee.uid.trim().isNotEmpty
        ? employee.uid.trim()
        : fs.collection(AppConstants.colUsers).doc().id;

    final safeEmployee = employee.copyWith(
      uid: docId,
      id: cleanId,
      name: cleanName,
      email: cleanEmail,
      role: AppConstants.roleEmployee,
      updatedBy: actorUid,
      updatedByRole: actorRole,
    );

    final payload = safeEmployee.toFirestore()
      ..['role'] = AppConstants.roleEmployee
      ..['updatedBy'] = actorUid
      ..['updatedByRole'] = actorRole
      ..['lastUpdatedBy'] = actorUid
      ..['lastUpdatedByRole'] = actorRole
      ..['createdAt'] = FieldValue.serverTimestamp();

    try {
      await fs
          .collection(AppConstants.colUsers)
          .doc(docId)
          .set(payload, SetOptions(merge: true));
      LoggerService.info(
        'EmployeeRepo',
        'Created employee profile ${LoggerService.redact(docId)}.',
      );
      return safeEmployee;
    } catch (e) {
      LoggerService.error('EmployeeRepo', 'Error adding employee', e);
      rethrow;
    }
  }

  /// Updates an existing employee profile strictly by Firestore document `uid`.
  /// Strips `role` mutations unless the actor is an authorized `admin`.
  Future<void> updateEmployee(
    Employee updated, {
    required String actorUid,
    required String actorRole,
  }) async {
    if (!isPrivilegedRole(actorRole)) {
      throw AppException.permissionDenied(
        'Only authorized administrators or managers can edit employees.',
      );
    }

    final targetUid = updated.uid.trim();
    if (targetUid.isEmpty) {
      throw AppException.validation(
        'Missing employee account UID. Refusing to update by employee code.',
      );
    }

    if (updated.name.trim().isEmpty) {
      throw AppException.validation('Employee full name cannot be empty.');
    }

    final fs = _firestore;
    if (fs == null) {
      throw AppException.network('Database unavailable. Please try again.');
    }

    final data = updated.toFirestore()
      ..['updatedBy'] = actorUid
      ..['updatedByRole'] = actorRole
      ..['lastUpdatedBy'] = actorUid
      ..['lastUpdatedByRole'] = actorRole;

    // Never allow non-admins to change or escalate role assignments.
    if (!isAdminRole(actorRole)) {
      data.remove('role');
    } else {
      final requestedRole = updated.role.toLowerCase().trim();
      if (requestedRole != AppConstants.roleEmployee &&
          requestedRole != AppConstants.roleManager &&
          requestedRole != AppConstants.roleAdmin) {
        data['role'] = AppConstants.roleEmployee;
      } else {
        data['role'] = requestedRole;
      }
    }

    try {
      await fs
          .collection(AppConstants.colUsers)
          .doc(targetUid)
          .set(data, SetOptions(merge: true));
      LoggerService.info(
        'EmployeeRepo',
        'Updated employee profile ${LoggerService.redact(targetUid)}.',
      );
    } catch (e) {
      LoggerService.error('EmployeeRepo', 'Error updating employee', e);
      rethrow;
    }
  }

  /// Activates or deactivates an employee strictly by Firestore document `uid`.
  Future<void> toggleEmployeeStatus({
    required String uid,
    required bool makeActive,
    required String actorUid,
    required String actorRole,
  }) async {
    if (!isPrivilegedRole(actorRole)) {
      throw AppException.permissionDenied(
        'Only authorized administrators or managers can change employee status.',
      );
    }

    final targetUid = uid.trim();
    if (targetUid.isEmpty) {
      throw AppException.validation(
        'Missing employee account UID. Refusing to toggle status by employee code.',
      );
    }

    final fs = _firestore;
    if (fs == null) {
      throw AppException.network('Database unavailable. Please try again.');
    }

    try {
      await fs.collection(AppConstants.colUsers).doc(targetUid).update({
        'status': makeActive ? 'Active' : 'Inactive',
        'isActive': makeActive,
        'updatedBy': actorUid,
        'updatedByRole': actorRole,
        'lastUpdatedBy': actorUid,
        'lastUpdatedByRole': actorRole,
        'updatedAt': FieldValue.serverTimestamp(),
      });
      LoggerService.info(
        'EmployeeRepo',
        'Toggled employee status (${makeActive ? "Active" : "Inactive"}) for ${LoggerService.redact(targetUid)}.',
      );
    } catch (e) {
      LoggerService.error('EmployeeRepo', 'Error toggling employee status', e);
      rethrow;
    }
  }

  /// Permanently deletes an employee Firestore document strictly by `uid`.
  /// Restricted exclusively to `admin` role.
  Future<void> deleteEmployee({
    required String uid,
    required String actorUid,
    required String actorRole,
  }) async {
    if (!isAdminRole(actorRole)) {
      throw AppException.permissionDenied(
        'Only administrators can delete employee records.',
      );
    }

    final targetUid = uid.trim();
    if (targetUid.isEmpty) {
      throw AppException.validation(
        'Missing employee account UID. Refusing to delete by employee code.',
      );
    }

    if (targetUid == actorUid.trim()) {
      throw AppException.validation('You cannot delete your own active account.');
    }

    final fs = _firestore;
    if (fs == null) {
      throw AppException.network('Database unavailable. Please try again.');
    }

    try {
      await fs.collection(AppConstants.colUsers).doc(targetUid).delete();
      LoggerService.info(
        'EmployeeRepo',
        'Deleted employee profile ${LoggerService.redact(targetUid)}.',
      );
    } catch (e) {
      LoggerService.error('EmployeeRepo', 'Error deleting employee', e);
      rethrow;
    }
  }
}
