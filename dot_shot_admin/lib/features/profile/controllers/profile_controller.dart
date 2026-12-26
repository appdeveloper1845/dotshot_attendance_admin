import 'dart:typed_data';
import 'package:get/get.dart';
import '../../../core/exceptions/app_exception.dart';
import '../../../core/services/auth_service.dart';
import '../../../data/repositories/profile_data_repository.dart';
import '../../../models/user_model.dart';

/// Pure GetX controller for the Profile & Edit Profile module.
///
/// Separate from [SettingsController]. Derives acting UID from Firebase Auth
/// (via [ProfileDataRepository.authenticatedUid]), enforces own-profile-only
/// mutations, prevents duplicate saves/logouts, and surfaces honest upload errors.
class ProfileController extends GetxController {
  final ProfileDataRepository repository;
  final AuthService? authServiceOverride;

  ProfileController({
    required this.repository,
    this.authServiceOverride,
  });

  static ProfileController get to => Get.find<ProfileController>();

  AuthService get authService => authServiceOverride ?? AuthService.to;

  final RxBool isSaving = false.obs;
  final RxBool isLoggingOut = false.obs;
  final RxnString errorMessage = RxnString();

  UserModel? get currentUser => authService.currentUserRx.value;

  Future<({bool ok, String message})> saveProfile({
    required String name,
    required String phoneNumber,
    required String department,
    required String designation,
    Uint8List? newImageBytes,
    String imageContentType = 'image/jpeg',
  }) async {
    if (isSaving.value) {
      return (ok: false, message: 'Profile update already in progress.');
    }
    errorMessage.value = null;

    final user = currentUser;
    if (user == null) {
      const msg = 'No authenticated profile is loaded.';
      errorMessage.value = msg;
      return (ok: false, message: msg);
    }

    final validationError = ProfileDataRepository.validateProfileFields(
      name: name,
      phoneNumber: phoneNumber,
      department: department,
      designation: designation,
    );
    if (validationError != null) {
      errorMessage.value = validationError;
      return (ok: false, message: validationError);
    }

    isSaving.value = true;
    try {
      String? photoUrl;
      if (newImageBytes != null) {
        photoUrl = await repository.uploadProfileImage(
          targetUid: user.id,
          bytes: newImageBytes,
          contentType: imageContentType,
        );
      }

      final updated = await repository.updateOwnProfile(
        currentUser: user,
        name: name,
        phoneNumber: phoneNumber,
        department: department,
        designation: designation,
        photoUrl: photoUrl,
      );

      // Update reactive session user without touching role/permissions.
      authService.currentUserRx.value = updated.copyWith(role: user.role);
      return (ok: true, message: 'Profile updated successfully.');
    } on AppException catch (e) {
      errorMessage.value = e.message;
      return (ok: false, message: e.message);
    } catch (e) {
      final msg = 'Failed to update profile: $e';
      errorMessage.value = msg;
      return (ok: false, message: msg);
    } finally {
      isSaving.value = false;
    }
  }

  Future<({bool ok, String message})> logout() async {
    if (isLoggingOut.value) {
      return (ok: false, message: 'Logout already in progress.');
    }
    isLoggingOut.value = true;
    errorMessage.value = null;
    try {
      await authService.logout();
      return (ok: true, message: 'Signed out successfully.');
    } catch (e) {
      final clean = e.toString().replaceFirst('Exception: ', '').trim();
      final msg = clean.isNotEmpty ? clean : 'Logout failed. Please try again.';
      errorMessage.value = msg;
      return (ok: false, message: msg);
    } finally {
      isLoggingOut.value = false;
    }
  }
}
