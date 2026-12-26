import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:dot_shot_admin/app/theme/theme_controller.dart';
import 'package:dot_shot_admin/core/exceptions/app_exception.dart';
import 'package:dot_shot_admin/core/services/auth_service.dart';
import 'package:dot_shot_admin/features/auth/screens/auth_gate.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    Get.reset();
    SharedPreferences.setMockInitialValues({});
  });

  tearDown(Get.reset);

  group('Invite-Only Security Policy (No Public Admin Self-Signup)', () {
    testWidgets('AuthGate & LoginScreen expose no public signup UI or link', (tester) async {
      tester.view.physicalSize = const Size(1280, 1024);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        MaterialApp(
          home: AuthGate(
            authService: AuthService.unauthenticated(),
            themeProvider: ThemeController(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Create Account'), findsNothing);
      expect(find.textContaining("Don't have an account"), findsNothing);
      expect(find.textContaining('invite-only'), findsOneWidget);
      expect(find.widgetWithText(ElevatedButton, 'Sign In'), findsOneWidget);
    });

    test('AuthService.signUp throws featureDisabled instead of creating admin', () async {
      final authService = AuthService.unauthenticated();

      expect(
        () => authService.signUp(
          name: 'Jane Smith',
          email: 'jane@example.com',
          password: 'SecurePassword123',
          phoneNumber: '+91 9123456780',
        ),
        throwsA(isA<AppException>().having((e) => e.code, 'code', 'feature-disabled')),
      );
      expect(authService.isAuthenticated, isFalse);
    });
  });
}
