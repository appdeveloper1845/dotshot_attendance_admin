import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../../app/theme/theme_controller.dart';
import '../../../core/services/auth_service.dart';
import '../controllers/auth_controller.dart';
import 'forgot_password_screen.dart';
import 'login_screen.dart';

/// Invite-only Authentication gate switching reactively between Sign In
/// and Forgot Password via [AuthController].
class AuthGate extends StatelessWidget {
  final AuthService authService;
  final ThemeController themeProvider;
  final AuthController? controllerOverride;
  final AuthView initialView;

  const AuthGate({
    super.key,
    required this.authService,
    required this.themeProvider,
    this.controllerOverride,
    this.initialView = AuthView.login,
  });

  AuthController _resolveController() {
    if (controllerOverride != null) {
      if (!Get.isRegistered<AuthController>()) {
        Get.put<AuthController>(controllerOverride!);
      }
      return controllerOverride!;
    }
    if (Get.isRegistered<AuthController>()) {
      return Get.find<AuthController>();
    }
    final ctrl = Get.put<AuthController>(
      AuthController(authService: authService),
    );
    if (initialView != AuthView.login) {
      ctrl.currentView.value = initialView;
    }
    return ctrl;
  }

  @override
  Widget build(BuildContext context) {
    final controller = _resolveController();

    return Obx(() {
      final Widget activeScreen =
          controller.currentView.value == AuthView.forgotPassword
              ? ForgotPasswordScreen(
                  key: const ValueKey('ForgotPasswordScreen'),
                  controller: controller,
                  themeProvider: themeProvider,
                )
              : LoginScreen(
                  key: const ValueKey('LoginScreen'),
                  controller: controller,
                  themeProvider: themeProvider,
                );

      return AnimatedSwitcher(
        duration: const Duration(milliseconds: 280),
        transitionBuilder: (child, animation) =>
            FadeTransition(opacity: animation, child: child),
        child: activeScreen,
      );
    });
  }
}
