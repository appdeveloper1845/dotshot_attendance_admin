import 'dart:typed_data';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_storage/firebase_storage.dart';
import '../../core/constants/app_constants.dart';
import '../../core/exceptions/app_exception.dart';
import '../../core/services/logger_service.dart';
import '../../models/user_model.dart';

/// Stateless Firestore + Storage repository for the authenticated user's Profile.
///
/// Security guarantees:
/// - Always derives acting UID from Firebase Auth (or explicit test provider) and
///   refuses to modify any other user's profile.
/// - Allowlists ONLY safe editable profile fields; strips `role`, `isAdmin`,
///   `permissions`, `employeeId`, `email`, `status`, `joiningDate`, and `uid`.
/// - Uploads profile images strictly to `profile_images/{uid}.jpg` matching
///   `storage.rules` (max 5 MB, `image/*`), with ZERO base64 Firestore fallback.
class ProfileDataRepository {
  static const int maxProfileImageBytes = 5 * 1024 * 1024; // 5 MB
  static final RegExp _phoneRegex = RegExp(r'^[0-9+\-\s()]{7,20}$');

  final FirebaseFirestore? _firestoreOverride;
  final FirebaseStorage? _storageOverride;
  final String? Function()? _authUidOverride;

  ProfileDataRepository({
    FirebaseFirestore? firestore,
    FirebaseStorage? storage,
    String? Function()? authUidProvider,
  })  : _firestoreOverride = firestore,
        _storageOverride = storage,
        _authUidOverride = authUidProvider;

  FirebaseFirestore? get _firestore =>
      _firestoreOverride ??
      (Firebase.apps.isNotEmpty ? FirebaseFirestore.instance : null);

  FirebaseStorage? get _storage =>
      _storageOverride ??
      (Firebase.apps.isNotEmpty ? FirebaseStorage.instance : null);

  String? get authenticatedUid {
    if (_authUidOverride != null) return _authUidOverride();
    if (Firebase.apps.isNotEmpty) {
      return FirebaseAuth.instance.currentUser?.uid;
    }
    return null;
  }

  static String? validateProfileFields({
    required String name,
    required String phoneNumber,
    required String department,
    required String designation,
  }) {
    final cleanName = name.trim();
    if (cleanName.length < 2) {
      return 'Full name must be at least 2 characters.';
    }
    final cleanPhone = phoneNumber.trim();
    if (cleanPhone.isEmpty || !_phoneRegex.hasMatch(cleanPhone)) {
      return 'Please enter a valid phone number (7–20 digits).';
    }
    if (department.trim().isEmpty) {
      return 'Department is required.';
    }
    if (designation.trim().length < 2) {
      return 'Designation must be at least 2 characters.';
    }
    return null;
  }

  static String? validateProfileImage({
    required Uint8List bytes,
    required String contentType,
  }) {
    if (bytes.isEmpty) {
      return 'Selected image file is empty.';
    }
    if (bytes.length > maxProfileImageBytes) {
      return 'Profile image exceeds the 5 MB size limit.';
    }
    if (!contentType.toLowerCase().trim().startsWith('image/')) {
      return 'Profile image must be a valid image file.';
    }
    return null;
  }

  /// Uploads a validated profile image strictly to `profile_images/{uid}.jpg`.
  /// Never falls back to base64 strings inside Firestore.
  Future<String> uploadProfileImage({
    required String targetUid,
    required Uint8List bytes,
    String contentType = 'image/jpeg',
  }) async {
    final actUid = authenticatedUid?.trim() ?? '';
    if (actUid.isEmpty) {
      throw AppException.unauthenticated(
        'Sign in required to upload a profile image.',
      );
    }
    if (targetUid.trim() != actUid) {
      throw AppException.permissionDenied(
        'You can only upload a profile image for your own account.',
      );
    }

    final validationError = validateProfileImage(
      bytes: bytes,
      contentType: contentType,
    );
    if (validationError != null) {
      throw AppException.validation(validationError);
    }

    final st = _storage;
    if (st == null) {
      throw AppException.network(
        'Firebase Storage is unavailable. Image was not uploaded.',
      );
    }

    try {
      final ref = st
          .ref()
          .child(AppConstants.storageProfileImages)
          .child('$actUid.jpg');
      final metadata = SettableMetadata(
        contentType: contentType,
        customMetadata: {'uid': actUid},
      );
      final task = await ref.putData(bytes, metadata);
      final url = await task.ref.getDownloadURL();
      if (url.trim().isEmpty) {
        throw AppException.network(
          'Upload succeeded but download URL could not be retrieved.',
        );
      }
      return url;
    } on AppException {
      rethrow;
    } on FirebaseException catch (e) {
      LoggerService.error('ProfileRepo', 'Storage upload error: ${e.code}', e);
      if (e.code == 'unauthorized' || e.code == 'permission-denied') {
        throw AppException.permissionDenied(
          'Profile image upload was denied by Firebase Storage security rules.',
        );
      }
      throw AppException.network(
        'Failed to upload profile image: ${e.message ?? e.code}',
      );
    } catch (e) {
      LoggerService.error('ProfileRepo', 'Unexpected upload error', e);
      throw AppException.network('Failed to upload profile image: $e');
    }
  }

  /// Updates ONLY safe allowlisted fields on the authenticated user's own doc.
  /// Never allows role escalation or editing another user's profile.
  Future<UserModel> updateOwnProfile({
    required UserModel currentUser,
    required String name,
    required String phoneNumber,
    required String department,
    required String designation,
    String? photoUrl,
  }) async {
    final actUid = authenticatedUid?.trim() ?? '';
    if (actUid.isEmpty) {
      throw AppException.unauthenticated(
        'You must be signed in to update your profile.',
      );
    }
    if (currentUser.id.trim() != actUid) {
      throw AppException.permissionDenied(
        'You can only edit your own profile.',
      );
    }

    final validationError = validateProfileFields(
      name: name,
      phoneNumber: phoneNumber,
      department: department,
      designation: designation,
    );
    if (validationError != null) {
      throw AppException.validation(validationError);
    }

    final fs = _firestore;
    if (fs == null) {
      throw AppException.network(
        'Database unavailable. Profile was not updated.',
      );
    }

    final cleanName = name.trim();
    final cleanPhone = phoneNumber.trim();
    final cleanDept = department.trim();
    final cleanDesig = designation.trim();
    final initials = UserModel.generateInitials(cleanName);

    // Strict allowlist: NEVER includes role, permissions, email, employeeId, status, or uid.
    final payload = <String, dynamic>{
      'name': cleanName,
      'Username': cleanName,
      'phoneNumber': cleanPhone,
      'phone': cleanPhone,
      'department': cleanDept,
      'Department': cleanDept,
      'designation': cleanDesig,
      'initials': initials,
      if (photoUrl != null && photoUrl.trim().isNotEmpty) ...{
        'photoUrl': photoUrl.trim(),
        'avatarPath': photoUrl.trim(),
      },
      'updatedAt': FieldValue.serverTimestamp(),
    };

    try {
      await fs
          .collection(AppConstants.colUsers)
          .doc(actUid)
          .update(payload);

      LoggerService.info(
        'ProfileRepo',
        'Updated profile for ${LoggerService.redact(actUid)}.',
      );

      return currentUser.copyWith(
        name: cleanName,
        phoneNumber: cleanPhone,
        department: cleanDept,
        designation: cleanDesig,
        initials: initials,
        avatarPath: (photoUrl != null && photoUrl.trim().isNotEmpty)
            ? photoUrl.trim()
            : currentUser.avatarPath,
      );
    } catch (e) {
      LoggerService.error('ProfileRepo', 'Profile update failed', e);
      rethrow;
    }
  }
}
