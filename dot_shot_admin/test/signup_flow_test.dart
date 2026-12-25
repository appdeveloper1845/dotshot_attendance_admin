import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:dot_shot_admin/app/theme/theme_provider.dart';
import 'package:dot_shot_admin/core/services/auth_service.dart';
import 'package:dot_shot_admin/features/auth/screens/signup_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('Sign-Up Flow - Department Removed', () {
    testWidgets('UI does not contain Department field or dropdown', (tester) async {
      tester.view.physicalSize = const Size(1280, 1024);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final authService = AuthService.unauthenticated();
      final themeProvider = ThemeProvider();

      await tester.pumpWidget(
        MaterialApp(
          home: SignUpScreen(
            authService: authService,
            themeProvider: themeProvider,
            onNavigateToLogin: () {},
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Verify Department label and dropdown are NOT present
      expect(find.text('Department'), findsNothing);
      expect(find.byType(DropdownButtonFormField<String>), findsNothing);

      // Verify other required fields ARE present
      expect(find.text('Full Name'), findsOneWidget);
      expect(find.text('Work Email Address'), findsOneWidget);
      expect(find.text('Phone Number'), findsOneWidget);
      expect(find.text('Password'), findsOneWidget);
      expect(find.text('Confirm Password'), findsOneWidget);
      expect(find.widgetWithText(ElevatedButton, 'Create Account'), findsOneWidget);
    });

    testWidgets('Form validation enforces required fields without requiring Department', (tester) async {
      tester.view.physicalSize = const Size(1280, 1024);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final authService = AuthService.unauthenticated();
      final themeProvider = ThemeProvider();

      await tester.pumpWidget(
        MaterialApp(
          home: SignUpScreen(
            authService: authService,
            themeProvider: themeProvider,
            onNavigateToLogin: () {},
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Submit empty form
      final createAccountBtn = find.widgetWithText(ElevatedButton, 'Create Account');
      await tester.tap(createAccountBtn);
      await tester.pumpAndSettle();

      // Verify validation error messages for standard fields, none for department
      expect(find.text('Full name is required'), findsOneWidget);
      expect(find.text('Email is required'), findsOneWidget);
      expect(find.text('Phone required'), findsOneWidget);
      expect(find.text('Password is required'), findsOneWidget);
      expect(find.text('Please confirm your password'), findsOneWidget);
      expect(find.textContaining(RegExp('department', caseSensitive: false)), findsNothing);
      expect(authService.isAuthenticated, isFalse);
    });

    testWidgets('Full sign-up flow succeeds without Department selection', (tester) async {
      tester.view.physicalSize = const Size(1280, 1024);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final authService = AuthService.unauthenticated();
      final themeProvider = ThemeProvider();

      await tester.pumpWidget(
        MaterialApp(
          home: SignUpScreen(
            authService: authService,
            themeProvider: themeProvider,
            onNavigateToLogin: () {},
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Enter user details
      final textFields = find.byType(TextFormField);
      expect(textFields, findsNWidgets(5));

      // 1. Full Name
      await tester.enterText(textFields.at(0), 'John Doe');
      // 2. Email
      await tester.enterText(textFields.at(1), 'john.doe@example.com');
      // 3. Phone
      await tester.enterText(textFields.at(2), '+91 9876543210');
      // 4. Password
      await tester.enterText(textFields.at(3), 'Password123');
      // 5. Confirm Password
      await tester.enterText(textFields.at(4), 'Password123');
      await tester.pumpAndSettle();

      // Tap Create Account
      final createAccountBtn = find.widgetWithText(ElevatedButton, 'Create Account');
      expect(createAccountBtn, findsOneWidget);
      await tester.tap(createAccountBtn);
      await tester.pumpAndSettle();

      // Verification: Auth service successfully authenticated the user
      expect(authService.isAuthenticated, isTrue);
      expect(authService.currentUser, isNotNull);
      expect(authService.currentUser!.name, 'John Doe');
      expect(authService.currentUser!.email, 'john.doe@example.com');
      // Department safely defaulted to Administration
      expect(authService.currentUser!.department, 'Administration');
    });

    test('AuthService.signUp registers successfully when department is omitted', () async {
      final authService = AuthService.unauthenticated();

      final result = await authService.signUp(
        name: 'Jane Smith',
        email: 'jane@example.com',
        password: 'SecurePassword123',
        phoneNumber: '+91 9123456780',
      );

      expect(result, isTrue);
      expect(authService.isAuthenticated, isTrue);
      expect(authService.currentUser?.name, 'Jane Smith');
      expect(authService.currentUser?.department, 'Administration');
    });
  });
}
