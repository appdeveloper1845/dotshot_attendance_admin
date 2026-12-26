import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:dot_shot_admin/app/theme/theme_controller.dart';
import 'package:dot_shot_admin/core/services/auth_service.dart';
import 'package:dot_shot_admin/features/auth/bindings/auth_binding.dart';
import 'package:dot_shot_admin/features/auth/controllers/auth_controller.dart';
import 'package:dot_shot_admin/features/auth/screens/auth_gate.dart';

class _FakeAuthService extends AuthService {
  _FakeAuthService() : super() {
    isInitializedRx.value = true;
    isAuthenticatedRx.value = false;
  }

  int loginCalls = 0;
  int resetCalls = 0;
  String? lastResetEmail;
  bool loginResult = false;
  String? fakeError = 'Incorrect email or password. Please try again.';
  Completer<bool>? loginCompleter;
  Completer<bool>? resetCompleter;
  bool resetThrows = false;

  @override
  Future<bool> login({
    required String email,
    required String password,
    bool rememberMe = true,
  }) async {
    loginCalls++;
    errorMessageRx.value = null;
    if (loginCompleter != null) {
      final res = await loginCompleter!.future;
      if (!res) errorMessageRx.value = fakeError;
      return res;
    }
    if (!loginResult) {
      errorMessageRx.value = fakeError;
    }
    return loginResult;
  }

  @override
  Future<bool> resetPassword(String email) async {
    resetCalls++;
    lastResetEmail = email;
    if (resetCompleter != null) {
      return resetCompleter!.future;
    }
    if (resetThrows) {
      throw Exception('Network error. Please check your internet connection.');
    }
    return true;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    Get.reset();
    SharedPreferences.setMockInitialValues({});
  });

  tearDown(Get.reset);

  group('AuthController & AuthBinding', () {
    test('AuthBinding registers AuthController cleanly', () {
      final fake = _FakeAuthService();
      AuthBinding(authServiceOverride: fake).dependencies();
      expect(Get.isRegistered<AuthController>(), isTrue);
      expect(Get.find<AuthController>().currentView.value, AuthView.login);
    });

    test('prevents duplicate login submissions while request is in flight', () async {
      final fake = _FakeAuthService();
      final completer = Completer<bool>();
      fake.loginCompleter = completer;

      final ctrl = AuthController(authService: fake);
      final first = ctrl.submitLogin(email: 'admin@test.com', password: 'password123');
      final second = ctrl.submitLogin(email: 'admin@test.com', password: 'password123');

      expect(fake.loginCalls, 1);
      expect(ctrl.isSubmitting.value, isTrue);

      completer.complete(false);
      await Future.wait([first, second]);

      expect(ctrl.isSubmitting.value, isFalse);
      expect(ctrl.errorMessage.value, fake.fakeError);
    });
  });

  group('LoginScreen & ForgotPasswordScreen UI', () {
    testWidgets('LoginScreen displays error banner when AuthService.login returns false', (tester) async {
      tester.view.physicalSize = const Size(1280, 1024);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final fake = _FakeAuthService()..loginResult = false;
      final theme = ThemeController();

      await tester.pumpWidget(
        MaterialApp(
          home: AuthGate(authService: fake, themeProvider: theme),
        ),
      );
      await tester.pumpAndSettle();

      final fields = find.byType(TextFormField);
      await tester.enterText(fields.at(0), 'admin@company.com');
      await tester.enterText(fields.at(1), 'wrongpass');
      await tester.tap(find.widgetWithText(ElevatedButton, 'Sign In'));
      await tester.pumpAndSettle();

      expect(fake.loginCalls, 1);
      expect(find.text('Incorrect email or password. Please try again.'), findsOneWidget);
    });

    testWidgets('ForgotPasswordScreen removes fake password fields and shows accurate email-sent copy', (tester) async {
      tester.view.physicalSize = const Size(1280, 1024);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final fake = _FakeAuthService();
      final theme = ThemeController();

      await tester.pumpWidget(
        MaterialApp(
          home: AuthGate(authService: fake, themeProvider: theme),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Forgot Password?'));
      await tester.pumpAndSettle();

      // Only email input should exist (no misleading new-password fields)
      expect(find.byType(TextFormField), findsOneWidget);
      expect(find.text('New Password'), findsNothing);
      expect(find.text('Confirm New Password'), findsNothing);

      await tester.enterText(find.byType(TextFormField), 'admin@company.com');
      await tester.tap(find.widgetWithText(ElevatedButton, 'Send Reset Link'));
      await tester.pumpAndSettle();

      expect(fake.resetCalls, 1);
      expect(fake.lastResetEmail, 'admin@company.com');
      expect(find.text('Password Reset Link Sent'), findsOneWidget);
      expect(find.textContaining('admin@company.com'), findsOneWidget);
      expect(find.textContaining('updated securely'), findsNothing);

      // Navigate back cleanly
      await tester.tap(find.widgetWithText(ElevatedButton, 'Back to Sign In'));
      await tester.pumpAndSettle();
      expect(find.widgetWithText(ElevatedButton, 'Sign In'), findsOneWidget);
    });
  });
}
