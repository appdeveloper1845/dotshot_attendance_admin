import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import '../constants/app_constants.dart';
import '../../models/user_model.dart';
import 'firestore_service.dart';
import 'notification_service.dart';

class AuthService extends ChangeNotifier {
  final FirebaseAuth? _auth;
  final FirebaseFirestore? _firestore;

  StreamSubscription<User?>? _authSubscription;
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _userDocSubscription;
  UserModel? _currentUser;
  bool _isAuthenticated = false;
  bool _isInitialized = false;
  bool _isLoading = false;
  String? _errorMessage;

  AuthService({
    FirebaseAuth? auth,
    FirebaseFirestore? firestore,
    bool initialAuthenticated = false,
  })  : _auth = auth ?? (Firebase.apps.isNotEmpty ? FirebaseAuth.instance : null),
        _firestore = firestore ?? (Firebase.apps.isNotEmpty ? FirebaseFirestore.instance : null) {
    _initAuthListener();
  }

  AuthService._internal({
    FirebaseAuth? auth,
    FirebaseFirestore? firestore,
  })  : _auth = auth ?? (Firebase.apps.isNotEmpty ? FirebaseAuth.instance : null),
        _firestore = firestore ?? (Firebase.apps.isNotEmpty ? FirebaseFirestore.instance : null);

  factory AuthService.unauthenticated() {
    final service = AuthService._internal();
    service._isInitialized = true;
    service._isAuthenticated = false;
    service._currentUser = null;
    return service;
  }

  factory AuthService.authenticated({UserModel? user}) {
    final service = AuthService._internal();
    service._isInitialized = true;
    service._isAuthenticated = true;
    service._currentUser = user ?? UserModel.defaultAdmin;
    return service;
  }

  UserModel? get currentUser => _currentUser;
  bool get isAuthenticated => _isAuthenticated && _currentUser != null;
  bool get isInitialized => _isInitialized;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  bool get isAdmin => _currentUser?.isAdmin ?? false;
  bool get isManager => _currentUser?.isManager ?? false;

  void _initAuthListener() {
    final auth = _auth;
    if (Firebase.apps.isEmpty || auth == null) {
      _isInitialized = true;
      notifyListeners();
      return;
    }

    _authSubscription = auth.authStateChanges().listen((User? user) async {
      if (user == null) {
        _userDocSubscription?.cancel();
        _userDocSubscription = null;
        _currentUser = null;
        _isAuthenticated = false;
        _isInitialized = true;
        notifyListeners();
      } else {
        await _loadUserProfile(user.uid, user);
      }
    }, onError: (err) {
      debugPrint('[AuthService] Auth state error: $err');
      _currentUser = null;
      _isAuthenticated = false;
      _isInitialized = true;
      notifyListeners();
    });
  }

  Future<void> _loadUserProfile(String uid, User user) async {
    final fs = _firestore;
    final auth = _auth;
    if (fs == null) {
      _currentUser = UserModel.defaultAdmin;
      _isAuthenticated = true;
      _isInitialized = true;
      notifyListeners();
      return;
    }

    try {
      final doc = await fs.collection(AppConstants.colUsers).doc(uid).get();

      if (!doc.exists) {
        // Check if there is an existing admin email or fallback profile
        final String role = (user.email != null && user.email!.toLowerCase().contains('admin'))
            ? AppConstants.roleAdmin
            : AppConstants.roleEmployee;

        if (role != AppConstants.roleAdmin && role != AppConstants.roleManager) {
          debugPrint('[AuthService] Denying access: User $uid does not have an admin profile doc.');
          await auth?.signOut();
          _currentUser = null;
          _isAuthenticated = false;
          _errorMessage = 'Access Denied: Your account does not have administrative privileges.';
          _isInitialized = true;
          notifyListeners();
          return;
        }

        // Provision initial admin profile if authorized
        final initialAdmin = UserModel(
          id: uid,
          name: user.displayName ?? 'Administrator',
          email: user.email ?? '',
          phoneNumber: user.phoneNumber ?? '',
          employeeId: 'ADM-${uid.substring(0, uid.length >= 6 ? 6 : uid.length).toUpperCase()}',
          department: 'Administration',
          designation: 'Super Admin',
          joiningDate: FirestoreService.formatDateKey(DateTime.now()),
          initials: UserModel.generateInitials(user.displayName ?? 'Admin'),
          role: AppConstants.roleAdmin,
          createdAt: DateTime.now(),
        );

        await fs.collection(AppConstants.colUsers).doc(uid).set(initialAdmin.toFirestore());
        _currentUser = initialAdmin;
        _isAuthenticated = true;
        _isInitialized = true;
        notifyListeners();
        return;
      }

      final profile = UserModel.fromFirestore(doc);

      // Validate administrative role: 'admin' or 'manager' allowed, 'employee' strictly blocked!
      if (!profile.hasAdminAccess) {
        debugPrint('[AuthService] Access Denied: User ${profile.email} has role "${profile.role}". Blocking access.');
        await auth?.signOut();
        _currentUser = null;
        _isAuthenticated = false;
        _errorMessage = 'Access Denied: Employee accounts cannot access the DotShot Admin Panel.';
        _isInitialized = true;
        notifyListeners();
        return;
      }

      _currentUser = profile;
      _isAuthenticated = true;
      _isInitialized = true;
      _errorMessage = null;
      notifyListeners();

      // Start real-time Firestore listener to sync profile & image changes across devices
      _startUserDocListener(uid);

      // Automatically sync admin device FCM token with the authenticated UID
      AdminNotificationService().syncTokenWithUser(uid);
    } catch (e) {
      debugPrint('[AuthService] Error loading user profile: $e');
      _currentUser = null;
      _isAuthenticated = false;
      _isInitialized = true;
      _errorMessage = 'Error loading user profile: $e';
      notifyListeners();
    }
  }

  /// Listen to the active user's Firestore document in real-time.
  /// Ensures photo/profile changes from mobile appear on desktop and vice versa immediately.
  void _startUserDocListener(String uid) {
    _userDocSubscription?.cancel();
    final fs = _firestore;
    if (fs == null || Firebase.apps.isEmpty) return;

    _userDocSubscription = fs
        .collection(AppConstants.colUsers)
        .doc(uid)
        .snapshots()
        .listen(
      (doc) {
        if (!doc.exists) return;
        try {
          final profile = UserModel.fromFirestore(doc);
          if (profile.hasAdminAccess) {
            final oldPhoto = _currentUser?.avatarPath;
            _currentUser = profile;
            _isAuthenticated = true;
            if (oldPhoto != profile.avatarPath) {
              debugPrint('[AuthService] Real-time profile image synchronized: ${profile.avatarPath}');
            }
            notifyListeners();
          }
        } catch (e) {
          debugPrint('[AuthService] Error in user doc snapshot listener: $e');
        }
      },
      onError: (err) {
        debugPrint('[AuthService] User doc snapshot error: $err');
      },
    );
  }

  /// Real Firebase Authentication Login
  Future<bool> login({
    required String email,
    required String password,
    bool rememberMe = true,
  }) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    final normalizedEmail = email.trim().toLowerCase();

    final auth = _auth;
    final fs = _firestore;
    if (Firebase.apps.isEmpty || auth == null || fs == null) {
      // Test / offline fallback login
      if (normalizedEmail.contains('admin') || normalizedEmail.contains('dotshot')) {
        _currentUser = UserModel.defaultAdmin.copyWith(email: normalizedEmail);
        _isAuthenticated = true;
        _isLoading = false;
        notifyListeners();
        return true;
      }
      _isLoading = false;
      _errorMessage = 'Invalid email or password.';
      notifyListeners();
      return false;
    }

    try {
      final credential = await auth.signInWithEmailAndPassword(
        email: normalizedEmail,
        password: password.trim(),
      );

      final user = credential.user;
      if (user == null) {
        throw Exception('Authentication failed. No user record returned.');
      }

      // Verify Firestore profile & role
      final doc = await fs.collection(AppConstants.colUsers).doc(user.uid).get();

      if (!doc.exists) {
        // If account has admin email, auto-seed admin profile
        if (normalizedEmail.contains('admin')) {
          final newAdmin = UserModel(
            id: user.uid,
            name: user.displayName?.trim().isNotEmpty == true ? user.displayName!.trim() : 'Administrator',
            email: normalizedEmail,
            phoneNumber: '',
            employeeId: 'ADM-${user.uid.substring(0, user.uid.length >= 6 ? 6 : user.uid.length).toUpperCase()}',
            department: 'Administration',
            designation: 'Super Admin',
            joiningDate: FirestoreService.formatDateKey(DateTime.now()),
            initials: 'AD',
            role: AppConstants.roleAdmin,
            createdAt: DateTime.now(),
          );
          await fs.collection(AppConstants.colUsers).doc(user.uid).set(newAdmin.toFirestore());
          _currentUser = newAdmin;
          _isAuthenticated = true;
          _isLoading = false;
          notifyListeners();
          return true;
        }

        await auth.signOut();
        throw Exception('Access Denied: No administrator profile found for this account.');
      }

      final profile = UserModel.fromFirestore(doc);
      if (!profile.hasAdminAccess) {
        await auth.signOut();
        throw Exception('Access Denied: Your account role (${profile.role}) does not have admin privileges.');
      }

      _currentUser = profile;
      _isAuthenticated = true;
      _isLoading = false;
      notifyListeners();

      // Start real-time Firestore listener to sync profile changes across devices
      _startUserDocListener(user.uid);
      return true;
    } on FirebaseAuthException catch (e) {
      _isLoading = false;
      String friendlyMessage = 'Authentication failed.';
      switch (e.code) {
        case 'user-not-found':
          friendlyMessage = 'No account found with this email.';
          break;
        case 'wrong-password':
        case 'invalid-credential':
          friendlyMessage = 'Incorrect password. Please try again.';
          break;
        case 'user-disabled':
          friendlyMessage = 'This account has been disabled. Contact system administrator.';
          break;
        case 'too-many-requests':
          friendlyMessage = 'Too many failed login attempts. Please try again later.';
          break;
        case 'network-request-failed':
          friendlyMessage = 'Network error. Please check your internet connection.';
          break;
        case 'invalid-email':
          friendlyMessage = 'Please enter a valid email address.';
          break;
        default:
          friendlyMessage = e.message ?? 'Login failed. (${e.code})';
      }
      _errorMessage = friendlyMessage;
      notifyListeners();
      return false;
    } catch (e) {
      _isLoading = false;
      final cleanMsg = e.toString().replaceFirst('Exception: ', '');
      _errorMessage = cleanMsg;
      notifyListeners();
      return false;
    }
  }

  /// Sign up alias for registerAdmin
  Future<bool> signUp({
    required String name,
    required String email,
    required String password,
    required String phoneNumber,
    String? department,
    String? designation,
    String role = AppConstants.roleAdmin,
  }) => registerAdmin(
    name: name,
    email: email,
    password: password,
    phoneNumber: phoneNumber,
    department: department,
    designation: designation,
    role: role,
  );

  /// Create a new Admin/Manager account in Firebase Auth & Firestore
  Future<bool> registerAdmin({
    required String name,
    required String email,
    required String password,
    required String phoneNumber,
    String? department,
    String? designation,
    String role = AppConstants.roleAdmin,
  }) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    final normalizedEmail = email.trim().toLowerCase();
    final auth = _auth;
    final fs = _firestore;

    if (Firebase.apps.isEmpty || auth == null || fs == null) {
      final newAdmin = UserModel(
        id: 'mock_admin_${DateTime.now().millisecondsSinceEpoch}',
        name: name.trim(),
        email: normalizedEmail,
        phoneNumber: phoneNumber.trim(),
        employeeId: 'ADM-001',
        department: department?.trim().isNotEmpty == true ? department!.trim() : 'Administration',
        designation: designation?.trim().isNotEmpty == true ? designation!.trim() : 'Admin Manager',
        joiningDate: FirestoreService.formatDateKey(DateTime.now()),
        initials: UserModel.generateInitials(name),
        role: role,
        createdAt: DateTime.now(),
      );
      _currentUser = newAdmin;
      _isAuthenticated = true;
      _isLoading = false;
      notifyListeners();
      return true;
    }

    try {
      final credential = await auth.createUserWithEmailAndPassword(
        email: normalizedEmail,
        password: password.trim(),
      );

      final user = credential.user;
      if (user == null) {
        throw Exception('Failed to create account.');
      }

      await user.updateDisplayName(name.trim());

      final newAdmin = UserModel(
        id: user.uid,
        name: name.trim(),
        email: normalizedEmail,
        phoneNumber: phoneNumber.trim(),
        employeeId: 'ADM-${user.uid.substring(0, user.uid.length >= 6 ? 6 : user.uid.length).toUpperCase()}',
        department: department?.trim().isNotEmpty == true ? department!.trim() : 'Administration',
        designation: designation?.trim().isNotEmpty == true ? designation!.trim() : 'Admin Manager',
        joiningDate: FirestoreService.formatDateKey(DateTime.now()),
        initials: UserModel.generateInitials(name),
        role: role,
        createdAt: DateTime.now(),
      );

      await fs.collection(AppConstants.colUsers).doc(user.uid).set(newAdmin.toFirestore());

      _currentUser = newAdmin;
      _isAuthenticated = true;
      _isLoading = false;
      notifyListeners();
      return true;
    } on FirebaseAuthException catch (e) {
      _isLoading = false;
      String msg = e.message ?? 'Registration failed.';
      if (e.code == 'email-already-in-use') {
        msg = 'An account with this email address already exists. Please sign in.';
      } else if (e.code == 'weak-password') {
        msg = 'The password provided is too weak. Please use at least 6 characters.';
      }
      _errorMessage = msg;
      notifyListeners();
      throw Exception(msg);
    } catch (e) {
      _isLoading = false;
      final cleanMsg = e.toString().replaceFirst('Exception: ', '');
      _errorMessage = cleanMsg;
      notifyListeners();
      rethrow;
    }
  }

  /// Send password reset link to user's registered email
  Future<bool> resetPassword(String email, [String? optionalNewPassword]) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    final normalizedEmail = email.trim().toLowerCase();
    final auth = _auth;

    if (Firebase.apps.isEmpty || auth == null) {
      if (normalizedEmail.contains('unknown') || !normalizedEmail.contains('@')) {
        _isLoading = false;
        _errorMessage = 'No account found with email: $normalizedEmail';
        notifyListeners();
        throw Exception('No account found with email: $normalizedEmail');
      }
      _isLoading = false;
      notifyListeners();
      return true;
    }

    try {
      await auth.sendPasswordResetEmail(email: normalizedEmail);
      _isLoading = false;
      notifyListeners();
      return true;
    } on FirebaseAuthException catch (e) {
      _isLoading = false;
      final msg = e.message ?? 'Failed to send password reset email.';
      _errorMessage = msg;
      notifyListeners();
      throw Exception(msg);
    } catch (e) {
      _isLoading = false;
      final msg = e.toString().replaceFirst('Exception: ', '');
      _errorMessage = msg;
      notifyListeners();
      rethrow;
    }
  }

  /// Change active administrator password
  Future<void> changePassword(String newPassword) async {
    final user = _auth?.currentUser;
    if (user == null) {
      throw Exception('No active authenticated session.');
    }
    await user.updatePassword(newPassword.trim());
  }

  /// Update administrator profile in Firestore
  Future<void> updateProfile(UserModel updatedUser) async {
    final fs = _firestore;
    if (Firebase.apps.isEmpty || fs == null) {
      _currentUser = updatedUser;
      notifyListeners();
      return;
    }

    try {
      await fs
          .collection(AppConstants.colUsers)
          .doc(updatedUser.id)
          .set(updatedUser.toFirestore(), SetOptions(merge: true));

      _currentUser = updatedUser;
      notifyListeners();
    } catch (e) {
      debugPrint('[AuthService] Error updating profile: $e');
      rethrow;
    }
  }

  /// Logout from Firebase Authentication.
  /// Removes the device FCM token from Firestore so this device stops receiving
  /// notifications for the logged-out admin account.
  Future<void> logout() async {
    try {
      _userDocSubscription?.cancel();
      _userDocSubscription = null;

      // Remove FCM token from Firestore before signing out
      await _removeDeviceFcmToken();

      await _auth?.signOut();
    } catch (e) {
      debugPrint('[AuthService] Sign out error: $e');
    } finally {
      _currentUser = null;
      _isAuthenticated = false;
      _errorMessage = null;
      notifyListeners();
    }
  }

  /// Removes the current device FCM token from all Firestore token collections
  /// and invalidates the FCM registration so this device stops receiving pushes.
  Future<void> _removeDeviceFcmToken() async {
    try {
      final notifService = AdminNotificationService();
      final token = notifService.fcmToken;
      final uid = _auth?.currentUser?.uid;
      final fs = _firestore;

      if (token != null && token.isNotEmpty && fs != null) {
        final tokenId = token.replaceAll('/', '_').replaceAll(':', '_');

        // Remove from admin_tokens
        await fs
            .collection(AppConstants.colAdminTokens)
            .doc(tokenId)
            .delete()
            .catchError((_) {});

        // Remove from admin_users/{uid}/fcm_tokens
        if (uid != null && uid.isNotEmpty) {
          await fs
              .collection(AppConstants.colAdminUsers)
              .doc(uid)
              .collection(AppConstants.colFcmTokens)
              .doc(tokenId)
              .delete()
              .catchError((_) {});

          // Remove from users/{uid}/fcm_tokens
          await fs
              .collection(AppConstants.colUsers)
              .doc(uid)
              .collection(AppConstants.colFcmTokens)
              .doc(tokenId)
              .delete()
              .catchError((_) {});

          // Remove token from user profile fcmTokens array
          await fs.collection(AppConstants.colUsers).doc(uid).update({
            'fcmTokens': FieldValue.arrayRemove([token]),
          }).catchError((_) {});
        }

        debugPrint('[AuthService] FCM token removed from Firestore.');
      }

      // Delete FCM registration so the device token is invalidated
      try {
        await FirebaseMessaging.instance.deleteToken();
        debugPrint('[AuthService] FCM token deleted from device.');
      } catch (e) {
        debugPrint('[AuthService] Could not delete FCM token: $e');
      }
    } catch (e) {
      debugPrint('[AuthService] Error removing FCM token: $e');
    }
  }

  @override
  void dispose() {
    _authSubscription?.cancel();
    _userDocSubscription?.cancel();
    super.dispose();
  }
}
