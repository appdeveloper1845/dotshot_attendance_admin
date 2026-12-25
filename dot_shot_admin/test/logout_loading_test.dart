import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:dot_shot_admin/core/services/auth_service.dart';
import 'package:dot_shot_admin/features/profile/screens/profile_screen.dart';

class MockSlowAuthService extends AuthService {
  MockSlowAuthService() : super(initialAuthenticated: true);

  Completer<void>? logoutCompleter;
  bool shouldThrowOnLogout = false;
  int logoutCallCount = 0;

  @override
  bool get isAuthenticated => _mockAuth;
  bool _mockAuth = true;

  @override
  Future<void> logout() async {
    logoutCallCount++;
    if (logoutCompleter != null) {
      await logoutCompleter!.future;
    }
    if (shouldThrowOnLogout) {
      throw Exception('Network error during sign out');
    }
    _mockAuth = false;
    notifyListeners();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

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

      // Find Logout button on ProfileScreen and tap it
      final profileLogoutBtn = find.widgetWithText(OutlinedButton, 'Logout');
      expect(profileLogoutBtn, findsOneWidget);
      await tester.tap(profileLogoutBtn);
      await tester.pumpAndSettle();

      // Verify confirmation popup is shown with title and content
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

      // Tap Logout on Profile page
      await tester.tap(find.widgetWithText(OutlinedButton, 'Logout'));
      await tester.pumpAndSettle();

      // Tap Logout in confirmation dialog
      await tester.tap(find.widgetWithText(ElevatedButton, 'Logout'));
      await tester.pump(); // Start transition to loading dialog

      // Verify loading indicator is displayed with circular spinner and 'Logging out...'
      expect(find.text('Logging out...'), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);

      // Verify multiple logout requests are prevented
      expect(authService.logoutCallCount, 1);

      // Complete logout
      completer.complete();
      await tester.pumpAndSettle();

      // Verify loader is dismissed and user is logged out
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

      // Tap Logout on Profile page
      await tester.tap(find.widgetWithText(OutlinedButton, 'Logout'));
      await tester.pumpAndSettle();

      // Tap Logout in confirmation dialog
      await tester.tap(find.widgetWithText(ElevatedButton, 'Logout'));
      await tester.pump(); // Start logout & dialog
      await tester.pump(const Duration(milliseconds: 500)); // Complete dialog exit
      await tester.pump(const Duration(milliseconds: 500)); // Let SnackBar animate in

      // Verify loader is hidden
      expect(find.text('Logging out...'), findsNothing);

      // Verify error snackbar is displayed
      expect(find.text('Network error during sign out'), findsOneWidget);
      expect(find.byType(SnackBar), findsOneWidget);

      // User remains authenticated
      expect(authService.isAuthenticated, isTrue);
    });
  });
}
