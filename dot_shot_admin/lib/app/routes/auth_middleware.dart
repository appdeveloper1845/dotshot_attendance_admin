import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../core/services/auth_service.dart';
import 'app_routes.dart';

/// Guards administrative routes so only initialized, authenticated admin/manager
/// sessions can enter the admin shell.
class AuthMiddleware extends GetMiddleware {
  @override
  int? get priority => 1;

  @override
  RouteSettings? redirect(String? route) {
    if (!Get.isRegistered<AuthService>()) {
      return const RouteSettings(name: AppRoutes.login);
    }
    final auth = AuthService.to;
    if (!auth.isInitialized) {
      return const RouteSettings(name: AppRoutes.splash);
    }
    if (!auth.isAuthenticated || !(auth.currentUser?.hasAdminAccess ?? false)) {
      return const RouteSettings(name: AppRoutes.login);
    }
    return null;
  }
}
