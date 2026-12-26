import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../../app/theme/theme_controller.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/exceptions/app_exception.dart';
import '../../../core/services/auth_service.dart';
import '../../../data/repositories/settings_data_repository.dart';

/// Pure GetX controller for the Settings module.
///
/// Manages persisted organization settings (`settings/organization`) and delegates
/// visual theme preferences to [ThemeController]. Does NOT invent fake saved
/// states or persist unapproved attendance shift-rule schemas.
class SettingsController extends GetxController {
  final SettingsDataRepository repository;
  final ThemeController? themeControllerOverride;
  final String Function()? currentUserUidProvider;
  final String Function()? currentUserRoleProvider;
  final bool autoLoad;

  SettingsController({
    required this.repository,
    this.themeControllerOverride,
    this.currentUserUidProvider,
    this.currentUserRoleProvider,
    this.autoLoad = true,
  });

  static SettingsController get to => Get.find<SettingsController>();

  final RxBool isLoading = false.obs;
  final RxBool isSaving = false.obs;
  final RxnString errorMessage = RxnString();
  final RxnString successMessage = RxnString();
  final Rx<OrganizationSettings> settings = const OrganizationSettings().obs;

  final TextEditingController companyNameController = TextEditingController();
  final TextEditingController adminEmailController = TextEditingController();

  ThemeController get themeController {
    if (themeControllerOverride != null) return themeControllerOverride!;
    return ThemeController.to;
  }

  String get _actorUid {
    if (currentUserUidProvider != null) return currentUserUidProvider!();
    if (Get.isRegistered<AuthService>()) {
      return AuthService.to.currentUser?.id ?? '';
    }
    return '';
  }

  String get _actorRole {
    if (currentUserRoleProvider != null) return currentUserRoleProvider!();
    if (Get.isRegistered<AuthService>()) {
      return AuthService.to.currentUser?.role ?? AppConstants.roleEmployee;
    }
    return AppConstants.roleEmployee;
  }

  bool get canEditSettings =>
      SettingsDataRepository.canEditSettings(_actorRole);

  @override
  void onInit() {
    super.onInit();
    _syncControllersFromSettings(settings.value);
    if (autoLoad) {
      loadSettings();
    }
  }

  void _syncControllersFromSettings(OrganizationSettings value) {
    companyNameController.text = value.companyName;
    adminEmailController.text = value.adminAlertEmail;
  }

  Future<void> loadSettings() async {
    isLoading.value = true;
    errorMessage.value = null;
    try {
      final loaded = await repository.fetchOrganizationSettings();
      settings.value = loaded;
      _syncControllersFromSettings(loaded);
    } on AppException catch (e) {
      errorMessage.value = e.message;
    } catch (e) {
      errorMessage.value = 'Failed to load settings: $e';
    } finally {
      isLoading.value = false;
    }
  }

  void setThemeMode(ThemeMode mode) {
    themeController.setThemeMode(mode);
  }

  void revertFormToPersisted() {
    _syncControllersFromSettings(settings.value);
    errorMessage.value = null;
    successMessage.value = null;
  }

  Future<({bool ok, String message})> saveSettings() async {
    if (isSaving.value) {
      return (ok: false, message: 'Settings save already in progress.');
    }
    errorMessage.value = null;
    successMessage.value = null;

    if (!canEditSettings) {
      const msg = 'Only administrators can modify organization settings.';
      errorMessage.value = msg;
      return (ok: false, message: msg);
    }

    final validationError =
        SettingsDataRepository.validateOrganizationSettings(
      companyName: companyNameController.text,
      adminAlertEmail: adminEmailController.text,
    );
    if (validationError != null) {
      errorMessage.value = validationError;
      return (ok: false, message: validationError);
    }

    final previous = settings.value;
    final proposed = previous.copyWith(
      companyName: companyNameController.text.trim(),
      adminAlertEmail: adminEmailController.text.trim().toLowerCase(),
    );

    isSaving.value = true;
    settings.value = proposed; // Optimistic update; rolled back on error

    try {
      final persisted = await repository.saveOrganizationSettings(
        companyName: proposed.companyName,
        adminAlertEmail: proposed.adminAlertEmail,
        actorUid: _actorUid,
        actorRole: _actorRole,
      );
      settings.value = persisted;
      _syncControllersFromSettings(persisted);
      const msg = 'Organization settings saved successfully.';
      successMessage.value = msg;
      return (ok: true, message: msg);
    } on AppException catch (e) {
      // Roll back optimistic state on backend failure
      settings.value = previous;
      _syncControllersFromSettings(previous);
      errorMessage.value = e.message;
      return (ok: false, message: e.message);
    } catch (e) {
      settings.value = previous;
      _syncControllersFromSettings(previous);
      final msg = 'Failed to save settings: $e';
      errorMessage.value = msg;
      return (ok: false, message: msg);
    } finally {
      isSaving.value = false;
    }
  }

  void seedForTesting({
    OrganizationSettings? orgSettings,
    bool loading = false,
    String? error,
  }) {
    if (orgSettings != null) {
      settings.value = orgSettings;
      _syncControllersFromSettings(orgSettings);
    }
    isLoading.value = loading;
    errorMessage.value = error;
  }

  @override
  void onClose() {
    companyNameController.dispose();
    adminEmailController.dispose();
    super.onClose();
  }
}
