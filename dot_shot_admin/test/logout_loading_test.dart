import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:dot_shot_admin/core/services/auth_service.dart';
import 'package:dot_shot_admin/features/profile/screens/profile_screen.dart';
import 'package:dot_shot_admin/models/user_model.dart';

const _testAdmin = UserModel(
  id: 'test-admin-uid',
  name: 'Test Admin',
  email: 'admin@test.local',
  phoneNumber: '+91 98765 43210',
  employeeId: 'DS-ADM-01',
  department: 'Administration',
  designation: 'Super Admin',
  joiningDate: '12/01/2024',
  initials: 'TA',
  role: 'admin',
);

class MockSlowAuthService extends AuthService {
  MockSlowAuthService() : super() {
    isInitializedRx.value = true;
    isAuthenticatedRx.value = true;
    currentUserRx.value = _testAdmin;
  }

  Completer<void>? logoutCompleter;
  bool shouldThrowOnLogout = false;
  int logoutCallCount = 0;

  @override
  Future<void> logout() async {
    logoutCallCount++;
    if (logoutCompleter != null) {
      await logoutCompleter!.future;
    }
    if (shouldThrowOnLogout) {
      throw Exception('Network error during sign out');
    }
    isAuthenticatedRx.value = false;
    currentUserRx.value = null;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    Get.reset();
    SharedPreferences.setMockInitialValues({});
  });

  tearDown(Get.reset);

  group('Profile Logout Loading Indicator Tests', () {
    testWidgets('Clicking Logout opens unchanged confirmation dialog', (tester) async {
      tester.view.physicalSize = const Size(1280, 1024);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final authService = MockSlowAuthService();

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ProfileScreen(
              authService: authService,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final profileLogoutBtn = find.widgetWithText(OutlinedButton, 'Logout');
      expect(profileLogoutBtn, findsOneWidget);
      await tester.tap(profileLogoutBtn);
      await tester.pumpAndSettle();

      expect(find.text('Confirm Logout'), findsOneWidget);
      expect(
        find.text(
          'Are you sure you want to end your current session? You will need to sign in again to access the admin panel.',
        ),
        findsOneWidget,
      );
      expect(find.widgetWithText(TextButton, 'Cancel'), findsOneWidget);
      expect(find.widgetWithText(ElevatedButton, 'Logout'), findsOneWidget);
    });

    testWidgets('Confirming Logout shows loading indicator with "Logging out..." and prevents duplicate clicks', (tester) async {
      tester.view.physicalSize = const Size(1280, 1024);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final authService = MockSlowAuthService();
      final completer = Completer<void>();
      authService.logoutCompleter = completer;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ProfileScreen(
              authService: authService,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.widgetWithText(OutlinedButton, 'Logout'));
      await tester.pumpAndSettle();

      await tester.tap(find.widgetWithText(ElevatedButton, 'Logout'));
      await tester.pump();

      expect(find.text('Logging out...'), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(authService.logoutCallCount, 1);

      completer.complete();
      await tester.pumpAndSettle();

      expect(find.text('Logging out...'), findsNothing);
      expect(authService.isAuthenticated, isFalse);
    });

    testWidgets('Error during logout dismisses loader and displays SnackBar error message', (tester) async {
      tester.view.physicalSize = const Size(1280, 1024);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final authService = MockSlowAuthService();
      authService.shouldThrowOnLogout = true;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ProfileScreen(
              authService: authService,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.widgetWithText(OutlinedButton, 'Logout'));
      await tester.pumpAndSettle();

      await tester.tap(find.widgetWithText(ElevatedButton, 'Logout'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pump(const Duration(milliseconds: 500));

      expect(find.text('Logging out...'), findsNothing);
      expect(find.text('Network error during sign out'), findsOneWidget);
      expect(find.byType(SnackBar), findsOneWidget);
      expect(authService.isAuthenticated, isTrue);
    });
  });
}
