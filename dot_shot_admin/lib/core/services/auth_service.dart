import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:get/get.dart';
import '../constants/app_constants.dart';
import '../exceptions/app_exception.dart';
import '../../models/user_model.dart';
import 'logger_service.dart';
import 'notification_service.dart';

/// Hardened GetX authentication service managing Firebase Auth state, role-based
/// admin/manager verification, and live profile synchronization.
///
/// Security guarantees:
/// - No offline mock login bypass when Firebase is uninitialized.
/// - No email-substring auto-provisioning of admin profiles.
/// - Public admin self-signup is disabled (invite-only / authorized provisioning).
/// - Missing or non-privileged Firestore roles fail closed (access denied).
/// - Password changes require re-authentication with the current password.
class AuthService extends GetxService {
  final FirebaseAuth? _auth;
  final FirebaseFirestore? _firestore;

  StreamSubscription<User?>? _authSubscription;
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _userDocSubscription;

  final Rxn<UserModel> currentUserRx = Rxn<UserModel>();
  final RxBool isAuthenticatedRx = false.obs;
  final RxBool isInitializedRx = false.obs;
  final RxBool isLoadingRx = false.obs;
  final RxnString errorMessageRx = RxnString();

  AuthService({
    FirebaseAuth? auth,
    FirebaseFirestore? firestore,
  })  : _auth = auth ?? (Firebase.apps.isNotEmpty ? FirebaseAuth.instance : null),
        _firestore = firestore ?? (Firebase.apps.isNotEmpty ? FirebaseFirestore.instance : null) {
    _initAuthListener();
  }

  AuthService._internal({
    FirebaseAuth? auth,
    FirebaseFirestore? firestore,
  })  : _auth = auth ?? (Firebase.apps.isNotEmpty ? FirebaseAuth.instance : null),
        _firestore = firestore ?? (Firebase.apps.isNotEmpty ? FirebaseFirestore.instance : null);

  /// Creates an initialized, unauthenticated AuthService for isolated tests.
  @visibleForTesting
  factory AuthService.unauthenticated() {
    final service = AuthService._internal();
    service.isInitializedRx.value = true;
    service.isAuthenticatedRx.value = false;
    service.currentUserRx.value = null;
    return service;
  }

  /// Creates an initialized, authenticated AuthService for isolated tests.
  @visibleForTesting
  factory AuthService.authenticated({required UserModel user}) {
    final service = AuthService._internal();
    service.isInitializedRx.value = true;
    service.isAuthenticatedRx.value = true;
    service.currentUserRx.value = user;
    return service;
  }

  static AuthService get to => Get.find<AuthService>();

  UserModel? get currentUser => currentUserRx.value;
  bool get isAuthenticated => isAuthenticatedRx.value && currentUserRx.value != null;
  bool get isInitialized => isInitializedRx.value;
  bool get isLoading => isLoadingRx.value;
  String? get errorMessage => errorMessageRx.value;
  bool get isAdmin => currentUserRx.value?.isAdmin ?? false;
  bool get isManager => currentUserRx.value?.isManager ?? false;

  void _initAuthListener() {
    final auth = _auth;
    if (Firebase.apps.isEmpty || auth == null) {
      isInitializedRx.value = true;
      return;
    }

    _authSubscription = auth.authStateChanges().listen(
      (User? user) async {
        if (user == null) {
          await _userDocSubscription?.cancel();
          _userDocSubscription = null;
          currentUserRx.value = null;
          isAuthenticatedRx.value = false;
          isInitializedRx.value = true;
        } else {
          await _loadUserProfile(user.uid);
        }
      },
      onError: (err) {
        LoggerService.error('AuthService', 'Auth state stream error', err);
        currentUserRx.value = null;
        isAuthenticatedRx.value = false;
        isInitializedRx.value = true;
      },
    );
  }

  Future<void> _loadUserProfile(String uid) async {
    final fs = _firestore;
    final auth = _auth;
    if (fs == null) {
      currentUserRx.value = null;
      isAuthenticatedRx.value = false;
      errorMessageRx.value = 'Firebase is not initialized. Unable to verify account.';
      isInitializedRx.value = true;
      return;
    }

    try {
      final doc = await fs.collection(AppConstants.colUsers).doc(uid).get();

      if (!doc.exists) {
        LoggerService.warn(
          'AuthService',
          'Denied access: profile doc missing for ${LoggerService.redact(uid)}.',
        );
        await auth?.signOut();
        currentUserRx.value = null;
        isAuthenticatedRx.value = false;
        errorMessageRx.value =
            'Access Denied: No authorized administrator profile exists for this account.';
        isInitializedRx.value = true;
        return;
      }

      final profile = UserModel.fromFirestore(doc);

      // Fail-closed role validation: only 'admin' or 'manager' may enter.
      if (!profile.hasAdminAccess) {
        LoggerService.warn(
          'AuthService',
          'Denied access for role "${profile.role}".',
        );
        await auth?.signOut();
        currentUserRx.value = null;
        isAuthenticatedRx.value = false;
        errorMessageRx.value =
            'Access Denied: Employee accounts cannot access the DotShot Admin Panel.';
        isInitializedRx.value = true;
        return;
      }

      currentUserRx.value = profile;
      isAuthenticatedRx.value = true;
      errorMessageRx.value = null;
      isInitializedRx.value = true;

      _startUserDocListener(uid);
      AdminNotificationService().syncTokenWithUser(uid);
    } catch (e) {
      LoggerService.error('AuthService', 'Error loading user profile', e);
      currentUserRx.value = null;
      isAuthenticatedRx.value = false;
      errorMessageRx.value = 'Unable to verify your account profile. Please try again.';
      isInitializedRx.value = true;
    }
  }

  /// Listen to the active admin's Firestore profile in real-time.
  /// Signs out immediately if admin/manager privileges are revoked server-side.
  void _startUserDocListener(String uid) {
    _userDocSubscription?.cancel();
    final fs = _firestore;
    if (fs == null || Firebase.apps.isEmpty) return;

    _userDocSubscription = fs
        .collection(AppConstants.colUsers)
        .doc(uid)
        .snapshots()
        .listen(
          (doc) async {
            if (!doc.exists) {
              LoggerService.warn('AuthService', 'Active admin profile removed. Signing out.');
              await logout();
              return;
            }
            try {
              final profile = UserModel.fromFirestore(doc);
              if (!profile.hasAdminAccess) {
                LoggerService.warn('AuthService', 'Admin access revoked. Signing out.');
                await logout();
                errorMessageRx.value =
                    'Your administrative privileges have been revoked.';
                return;
              }
              currentUserRx.value = profile;
              isAuthenticatedRx.value = true;
            } catch (e) {
              LoggerService.error('AuthService', 'Error parsing live user profile', e);
            }
          },
          onError: (err) {
            LoggerService.error('AuthService', 'User doc snapshot error', err);
          },
        );
  }

  /// Authenticate via Firebase Auth and verify admin/manager role in Firestore.
  Future<bool> login({
    required String email,
    required String password,
    bool rememberMe = true,
  }) async {
    isLoadingRx.value = true;
    errorMessageRx.value = null;

    final normalizedEmail = email.trim().toLowerCase();
    final auth = _auth;
    final fs = _firestore;

    if (Firebase.apps.isEmpty || auth == null || fs == null) {
      isLoadingRx.value = false;
      errorMessageRx.value =
          'Authentication service is unavailable. Please check your configuration and connection.';
      return false;
    }

    try {
      final credential = await auth.signInWithEmailAndPassword(
        email: normalizedEmail,
        password: password.trim(),
      );

      final user = credential.user;
      if (user == null) {
        throw AppException.unauthenticated('Authentication failed. No user record returned.');
      }

      final doc = await fs.collection(AppConstants.colUsers).doc(user.uid).get();
      if (!doc.exists) {
        await auth.signOut();
        throw AppException.permissionDenied(
          'Access Denied: No authorized administrator profile found for this account.',
        );
      }

      final profile = UserModel.fromFirestore(doc);
      if (!profile.hasAdminAccess) {
        await auth.signOut();
        throw AppException.permissionDenied(
          'Access Denied: Your account role does not have admin privileges.',
        );
      }

      currentUserRx.value = profile;
      isAuthenticatedRx.value = true;
      isLoadingRx.value = false;
      _startUserDocListener(user.uid);
      return true;
    } on FirebaseAuthException catch (e) {
      isLoadingRx.value = false;
      errorMessageRx.value = _mapAuthException(e);
      return false;
    } on AppException catch (e) {
      isLoadingRx.value = false;
      errorMessageRx.value = e.message;
      return false;
    } catch (e) {
      LoggerService.error('AuthService', 'Unexpected login error', e);
      isLoadingRx.value = false;
      errorMessageRx.value = 'Login failed. Please try again.';
      return false;
    }
  }

  /// Public admin self-signup is intentionally disabled.
  /// Admin and manager accounts must be provisioned by an authorized operator.
  Future<bool> signUp({
    required String name,
    required String email,
    required String password,
    required String phoneNumber,
    String? department,
    String? designation,
    String role = AppConstants.roleEmployee,
  }) =>
      registerAdmin(
        name: name,
        email: email,
        password: password,
        phoneNumber: phoneNumber,
        department: department,
        designation: designation,
        role: role,
      );

  /// Always throws [AppException.featureDisabled] because public admin
  /// self-registration is disabled for security.
  Future<bool> registerAdmin({
    required String name,
    required String email,
    required String password,
    required String phoneNumber,
    String? department,
    String? designation,
    String role = AppConstants.roleEmployee,
  }) async {
    const message =
        'Self-registration is disabled. Administrator accounts are invite-only and must be provisioned by an authorized owner.';
    errorMessageRx.value = message;
    throw AppException.featureDisabled(message);
  }

  /// Send a Firebase password reset link to the user's registered email address.
  Future<bool> resetPassword(String email) async {
    isLoadingRx.value = true;
    errorMessageRx.value = null;

    final normalizedEmail = email.trim().toLowerCase();
    final auth = _auth;

    if (Firebase.apps.isEmpty || auth == null) {
      isLoadingRx.value = false;
      final msg = 'Password reset service is unavailable. Please check your connection.';
      errorMessageRx.value = msg;
      throw AppException.network(msg);
    }

    try {
      await auth.sendPasswordResetEmail(email: normalizedEmail);
      isLoadingRx.value = false;
      return true;
    } on FirebaseAuthException catch (e) {
      isLoadingRx.value = false;
      final msg = _mapAuthException(e);
      errorMessageRx.value = msg;
      throw AppException(code: e.code, message: msg, cause: e);
    } catch (e) {
      isLoadingRx.value = false;
      final msg = 'Failed to send password reset email. Please try again.';
      errorMessageRx.value = msg;
      throw AppException.unknown(msg, cause: e);
    }
  }

  /// Re-authenticates the active administrator and updates their password.
  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    final user = _auth?.currentUser;
    if (user == null || user.email == null || user.email!.isEmpty) {
      throw AppException.unauthenticated();
    }

    final trimmedNew = newPassword.trim();
    if (trimmedNew.length < 8) {
      throw AppException.validation('New password must be at least 8 characters long.');
    }

    try {
      final credential = EmailAuthProvider.credential(
        email: user.email!,
        password: currentPassword.trim(),
      );
      await user.reauthenticateWithCredential(credential);
      await user.updatePassword(trimmedNew);
    } on FirebaseAuthException catch (e) {
      throw AppException(code: e.code, message: _mapAuthException(e), cause: e);
    }
  }

  /// Update administrator profile fields in Firestore (never elevates `role`).
  Future<void> updateProfile(UserModel updatedUser) async {
    final fs = _firestore;
    final activeRole = currentUserRx.value?.role ?? updatedUser.role;
    final safeUser = updatedUser.copyWith(role: activeRole);

    if (Firebase.apps.isEmpty || fs == null) {
      throw AppException.network('Unable to save profile while offline.');
    }

    try {
      final payload = safeUser.toFirestore()..remove('role');
      await fs
          .collection(AppConstants.colUsers)
          .doc(safeUser.id)
          .set(payload, SetOptions(merge: true));

      currentUserRx.value = safeUser;
    } catch (e) {
      LoggerService.error('AuthService', 'Error updating profile', e);
      rethrow;
    }
  }

  /// Logout from Firebase Authentication and remove this device's FCM token.
  Future<void> logout() async {
    try {
      await _userDocSubscription?.cancel();
      _userDocSubscription = null;
      await _removeDeviceFcmToken();
      await _auth?.signOut();
    } catch (e) {
      LoggerService.error('AuthService', 'Sign out error', e);
    } finally {
      currentUserRx.value = null;
      isAuthenticatedRx.value = false;
      errorMessageRx.value = null;
    }
  }

  Future<void> _removeDeviceFcmToken() async {
    try {
      final notifService = AdminNotificationService();
      final token = notifService.fcmToken;
      final uid = _auth?.currentUser?.uid;
      final fs = _firestore;

      if (token != null && token.isNotEmpty && fs != null) {
        final tokenId = token.replaceAll('/', '_').replaceAll(':', '_');

        await fs
            .collection(AppConstants.colAdminTokens)
            .doc(tokenId)
            .delete()
            .catchError((_) {});

        if (uid != null && uid.isNotEmpty) {
          await fs
              .collection(AppConstants.colAdminUsers)
              .doc(uid)
              .collection(AppConstants.colFcmTokens)
              .doc(tokenId)
              .delete()
              .catchError((_) {});

          await fs
              .collection(AppConstants.colUsers)
              .doc(uid)
              .collection(AppConstants.colFcmTokens)
              .doc(tokenId)
              .delete()
              .catchError((_) {});

          await fs.collection(AppConstants.colUsers).doc(uid).update({
            'fcmTokens': FieldValue.arrayRemove([token]),
          }).catchError((_) {});
        }

        LoggerService.info('AuthService', 'FCM token cleaned up from Firestore.');
      }

      if (Firebase.apps.isNotEmpty) {
        try {
          await FirebaseMessaging.instance.deleteToken();
          LoggerService.info('AuthService', 'FCM token deleted from device.');
        } catch (e) {
          LoggerService.warn('AuthService', 'Could not delete FCM token', e);
        }
      }
    } catch (e) {
      LoggerService.warn('AuthService', 'Error removing FCM token', e);
    }
  }

  String _mapAuthException(FirebaseAuthException e) {
    switch (e.code) {
      case 'user-not-found':
        return 'No account found with this email address.';
      case 'wrong-password':
      case 'invalid-credential':
        return 'Incorrect email or password. Please try again.';
      case 'user-disabled':
        return 'This account has been disabled. Contact your administrator.';
      case 'too-many-requests':
        return 'Too many failed attempts. Please try again later.';
      case 'network-request-failed':
        return 'Network error. Please check your internet connection.';
      case 'invalid-email':
        return 'Please enter a valid email address.';
      case 'requires-recent-login':
        return 'For security, please sign out and sign back in before changing your password.';
      case 'weak-password':
        return 'Password is too weak. Use at least 8 characters.';
      default:
        return e.message ?? 'Authentication failed. Please try again.';
    }
  }

  @override
  void onClose() {
    _authSubscription?.cancel();
    _userDocSubscription?.cancel();
    super.onClose();
  }
}
