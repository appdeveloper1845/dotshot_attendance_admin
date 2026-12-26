import 'dart:async';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:dot_shot_admin/app/theme/theme_controller.dart';
import 'package:dot_shot_admin/core/exceptions/app_exception.dart';
import 'package:dot_shot_admin/core/services/auth_service.dart';
import 'package:dot_shot_admin/data/repositories/profile_data_repository.dart';
import 'package:dot_shot_admin/data/repositories/settings_data_repository.dart';
import 'package:dot_shot_admin/features/profile/bindings/profile_binding.dart';
import 'package:dot_shot_admin/features/profile/controllers/profile_controller.dart';
import 'package:dot_shot_admin/features/profile/screens/edit_profile_screen.dart';
import 'package:dot_shot_admin/features/profile/screens/profile_screen.dart';
import 'package:dot_shot_admin/features/settings/bindings/settings_binding.dart';
import 'package:dot_shot_admin/features/settings/controllers/settings_controller.dart';
import 'package:dot_shot_admin/features/settings/screens/settings_screen.dart';
import 'package:dot_shot_admin/models/user_model.dart';

class _FakeSettingsRepository extends SettingsDataRepository {
  OrganizationSettings stored = const OrganizationSettings(
    companyName: 'DotShot HQ',
    adminAlertEmail: 'hq@dotshot.in',
  );
  bool shouldFailSave = false;
  Completer<void>? gate;
  int saveCalls = 0;

  @override
  bool get hasFirestore => false;

  @override
  Future<OrganizationSettings> fetchOrganizationSettings() async => stored;

  @override
  Future<OrganizationSettings> saveOrganizationSettings({
    required String companyName,
    required String adminAlertEmail,
    required String actorUid,
    required String actorRole,
  }) async {
    if (!SettingsDataRepository.canEditSettings(actorRole)) {
      throw AppException.permissionDenied('Admin only');
    }
    if (gate != null) await gate!.future;
    if (shouldFailSave) {
      throw AppException.network('Firestore write rejected');
    }
    saveCalls++;
    stored = OrganizationSettings(
      companyName: companyName.trim(),
      adminAlertEmail: adminAlertEmail.trim().toLowerCase(),
      updatedAt: DateTime(2026, 12, 26),
      updatedByUid: actorUid,
    );
    return stored;
  }
}

class _FakeProfileRepository extends ProfileDataRepository {
  String? mockAuthUid;
  bool denyUpload = false;
  bool shouldFailUpdate = false;
  Completer<void>? gate;
  int updateCalls = 0;

  _FakeProfileRepository({this.mockAuthUid});

  @override
  String? get authenticatedUid => mockAuthUid;

  @override
  Future<String> uploadProfileImage({
    required String targetUid,
    required Uint8List bytes,
    String contentType = 'image/jpeg',
  }) async {
    if (mockAuthUid == null || targetUid != mockAuthUid) {
      throw AppException.permissionDenied('Own account only');
    }
    final err = ProfileDataRepository.validateProfileImage(
      bytes: bytes,
      contentType: contentType,
    );
    if (err != null) throw AppException.validation(err);
    if (denyUpload) {
      throw AppException.permissionDenied(
        'Profile image upload was denied by Firebase Storage security rules.',
      );
    }
    return 'https://example.invalid/profile_images/$targetUid.jpg';
  }

  @override
  Future<UserModel> updateOwnProfile({
    required UserModel currentUser,
    required String name,
    required String phoneNumber,
    required String department,
    required String designation,
    String? photoUrl,
  }) async {
    if (mockAuthUid == null || currentUser.id != mockAuthUid) {
      throw AppException.permissionDenied(
        'You can only edit your own profile.',
      );
    }
    final err = ProfileDataRepository.validateProfileFields(
      name: name,
      phoneNumber: phoneNumber,
      department: department,
      designation: designation,
    );
    if (err != null) throw AppException.validation(err);
    if (gate != null) await gate!.future;
    if (shouldFailUpdate) throw AppException.network('Update failed');
    updateCalls++;
    return currentUser.copyWith(
      name: name.trim(),
      phoneNumber: phoneNumber.trim(),
      department: department.trim(),
      designation: designation.trim(),
      avatarPath: photoUrl ?? currentUser.avatarPath,
    );
  }
}

const _adminUser = UserModel(
  id: 'uid-admin-1',
  name: 'Virendra Sharma',
  email: 'admin@dotshot.in',
  phoneNumber: '+91 9876543210',
  employeeId: 'DS-ADM-01',
  department: 'Administration',
  designation: 'Super Admin',
  joiningDate: '2024-01-12',
  initials: 'VS',
  role: 'admin',
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    Get.reset();
    SharedPreferences.setMockInitialValues({});
  });
  tearDown(Get.reset);

  group('Settings Module (GetX)', () {
    test('SettingsBinding registers and disposes cleanly', () {
      final repo = _FakeSettingsRepository();
      final ctrl = SettingsController(repository: repo, autoLoad: false);
      SettingsBinding(repositoryOverride: repo, controllerOverride: ctrl)
          .dependencies();

      expect(Get.isRegistered<SettingsDataRepository>(), isTrue);
      expect(Get.isRegistered<SettingsController>(), isTrue);

      SettingsBinding.dispose();
      expect(Get.isRegistered<SettingsController>(), isFalse);
      expect(Get.isRegistered<SettingsDataRepository>(), isFalse);
    });

    test('loads persisted settings, validates input, and rolls back on failure',
        () async {
      final repo = _FakeSettingsRepository();
      final ctrl = SettingsController(
        repository: repo,
        autoLoad: false,
        currentUserUidProvider: () => 'adm-1',
        currentUserRoleProvider: () => 'admin',
      );
      ctrl.onInit();
      await ctrl.loadSettings();
      expect(ctrl.companyNameController.text, 'DotShot HQ');
      expect(ctrl.adminEmailController.text, 'hq@dotshot.in');

      // Invalid email rejected
      ctrl.adminEmailController.text = 'not-an-email';
      final invalidRes = await ctrl.saveSettings();
      expect(invalidRes.ok, isFalse);
      expect(repo.saveCalls, 0);

      // Failure rolls back optimistic value and text controllers
      repo.shouldFailSave = true;
      ctrl.companyNameController.text = 'Changed Org';
      ctrl.adminEmailController.text = 'new@dotshot.in';
      final failRes = await ctrl.saveSettings();
      expect(failRes.ok, isFalse);
      expect(ctrl.settings.value.companyName, 'DotShot HQ');
      expect(ctrl.companyNameController.text, 'DotShot HQ');

      // Success persists
      repo.shouldFailSave = false;
      ctrl.companyNameController.text = 'DotShot Digital';
      ctrl.adminEmailController.text = 'ops@dotshot.in';
      final okRes = await ctrl.saveSettings();
      expect(okRes.ok, isTrue);
      expect(repo.stored.companyName, 'DotShot Digital');
      expect(repo.stored.adminAlertEmail, 'ops@dotshot.in');
    });

    test('blocks manager/employee role and prevents duplicate concurrent saves',
        () async {
      final repo = _FakeSettingsRepository();
      final mgrCtrl = SettingsController(
        repository: repo,
        autoLoad: false,
        currentUserUidProvider: () => 'mgr-1',
        currentUserRoleProvider: () => 'manager',
      );
      mgrCtrl.onInit();
      expect(mgrCtrl.canEditSettings, isFalse);
      expect((await mgrCtrl.saveSettings()).ok, isFalse);

      repo.gate = Completer<void>();
      final adminCtrl = SettingsController(
        repository: repo,
        autoLoad: false,
        currentUserUidProvider: () => 'adm-1',
        currentUserRoleProvider: () => 'admin',
      );
      adminCtrl.onInit();
      adminCtrl.companyNameController.text = 'New Name';
      adminCtrl.adminEmailController.text = 'ok@dotshot.in';

      final first = adminCtrl.saveSettings();
      final dup = await adminCtrl.saveSettings();
      expect(dup.ok, isFalse);
      repo.gate!.complete();
      expect((await first).ok, isTrue);
      expect(repo.saveCalls, 1);
    });

    for (final width in [390.0, 800.0, 1920.0]) {
      testWidgets('SettingsScreen renders cleanly at ${width.toInt()}px',
          (tester) async {
        tester.view.physicalSize = Size(width, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final theme = ThemeController();
        final repo = _FakeSettingsRepository();
        final ctrl = SettingsController(
          repository: repo,
          themeControllerOverride: theme,
          autoLoad: false,
          currentUserUidProvider: () => 'adm-1',
          currentUserRoleProvider: () => 'admin',
        );
        ctrl.onInit();
        ctrl.seedForTesting(orgSettings: repo.stored);

        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeData.dark(),
            home: Scaffold(
              body: SettingsScreen(controller: ctrl, themeProvider: theme),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Attendance Shift Rules (Read-Only)'), findsOneWidget);
        expect(find.text('Organization Information'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }
  });

  group('Profile Module (GetX)', () {
    test('ProfileBinding registers and disposes cleanly', () {
      final repo = _FakeProfileRepository(mockAuthUid: 'uid-admin-1');
      final auth = AuthService.authenticated(user: _adminUser);
      final ctrl = ProfileController(
        repository: repo,
        authServiceOverride: auth,
      );
      ProfileBinding(repositoryOverride: repo, controllerOverride: ctrl)
          .dependencies();

      expect(Get.isRegistered<ProfileDataRepository>(), isTrue);
      expect(Get.isRegistered<ProfileController>(), isTrue);

      ProfileBinding.dispose();
      expect(Get.isRegistered<ProfileController>(), isFalse);
      expect(Get.isRegistered<ProfileDataRepository>(), isFalse);
    });

    test('blocks modifying another user profile and validates phone/image',
        () async {
      final repo = _FakeProfileRepository(mockAuthUid: 'different-uid');
      final auth = AuthService.authenticated(user: _adminUser);
      final ctrl = ProfileController(
        repository: repo,
        authServiceOverride: auth,
      );

      final crossUser = await ctrl.saveProfile(
        name: 'Hijack',
        phoneNumber: '+91 9876543210',
        department: 'Administration',
        designation: 'Super Admin',
      );
      expect(crossUser.ok, isFalse);
      expect(repo.updateCalls, 0);

      // Invalid phone
      repo.mockAuthUid = _adminUser.id;
      final badPhone = await ctrl.saveProfile(
        name: 'Virendra',
        phoneNumber: 'abc',
        department: 'Administration',
        designation: 'Super Admin',
      );
      expect(badPhone.ok, isFalse);

      // Image validation
      expect(
        ProfileDataRepository.validateProfileImage(
          bytes: Uint8List(ProfileDataRepository.maxProfileImageBytes + 1),
          contentType: 'image/jpeg',
        ),
        contains('5 MB'),
      );
      expect(
        ProfileDataRepository.validateProfileImage(
          bytes: Uint8List.fromList([1, 2, 3]),
          contentType: 'application/pdf',
        ),
        isNotNull,
      );
    });

    test('surfaces honest Storage error when upload is denied (no base64 fallback)',
        () async {
      final repo = _FakeProfileRepository(mockAuthUid: _adminUser.id)
        ..denyUpload = true;
      final auth = AuthService.authenticated(user: _adminUser);
      final ctrl = ProfileController(
        repository: repo,
        authServiceOverride: auth,
      );

      final res = await ctrl.saveProfile(
        name: 'Virendra Sharma',
        phoneNumber: '+91 9876543210',
        department: 'Administration',
        designation: 'Super Admin',
        newImageBytes: Uint8List.fromList([1, 2, 3]),
      );
      expect(res.ok, isFalse);
      expect(res.message, contains('Storage security rules'));
      expect(repo.updateCalls, 0);
    });

    test('updates own profile preserving role and guards duplicate saves',
        () async {
      final repo = _FakeProfileRepository(mockAuthUid: _adminUser.id)
        ..gate = Completer<void>();
      final auth = AuthService.authenticated(user: _adminUser);
      final ctrl = ProfileController(
        repository: repo,
        authServiceOverride: auth,
      );

      final first = ctrl.saveProfile(
        name: 'Virendra S.',
        phoneNumber: '+91 9000000001',
        department: 'Administration',
        designation: 'Operations Lead',
      );
      final dup = await ctrl.saveProfile(
        name: 'Duplicate',
        phoneNumber: '+91 9000000001',
        department: 'Administration',
        designation: 'Operations Lead',
      );
      expect(dup.ok, isFalse);

      repo.gate!.complete();
      final ok = await first;
      expect(ok.ok, isTrue);
      expect(auth.currentUser?.name, 'Virendra S.');
      expect(auth.currentUser?.role, 'admin');
      expect(repo.updateCalls, 1);
    });

    for (final width in [390.0, 800.0, 1920.0]) {
      testWidgets(
          'ProfileScreen & EditProfileScreen render cleanly at ${width.toInt()}px',
          (tester) async {
        tester.view.physicalSize = Size(width, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final repo = _FakeProfileRepository(mockAuthUid: _adminUser.id);
        final auth = AuthService.authenticated(user: _adminUser);
        final ctrl = ProfileController(
          repository: repo,
          authServiceOverride: auth,
        );

        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeData.dark(),
            home: Scaffold(body: ProfileScreen(controller: ctrl)),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Virendra Sharma'), findsOneWidget);
        expect(tester.takeException(), isNull);

        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeData.dark(),
            home: EditProfileScreen(controller: ctrl, currentUser: _adminUser),
          ),
        );
        await tester.pumpAndSettle();
        // Custom department 'Administration' MUST be preserved!
        expect(find.text('Administration'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }
  });
}
