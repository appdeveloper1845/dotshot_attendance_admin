import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../core/services/auth_service.dart';
import '../../features/auth/bindings/auth_binding.dart';
import '../../features/auth/controllers/auth_controller.dart';
import '../../features/auth/screens/auth_gate.dart';
import '../../features/chat/controllers/chat_controller.dart';
import '../../features/chat/screens/chat_screen.dart';
import '../../features/eod_reports/controllers/eod_report_controller.dart';
import '../../features/eod_reports/screens/eod_reports_screen.dart';
import '../../features/late_arrivals/controllers/late_arrival_controller.dart';
import '../../features/late_arrivals/screens/late_arrival_notices_screen.dart';
import '../../features/leave_requests/controllers/leave_controller.dart';
import '../../features/leave_requests/screens/leave_requests_screen.dart';
import '../../features/notifications/controllers/notification_controller.dart';
import '../../features/notifications/screens/notifications_screen.dart';
import '../../features/profile/controllers/profile_controller.dart';
import '../../features/profile/screens/edit_profile_screen.dart';
import '../../features/settings/controllers/settings_controller.dart';
import '../../features/settings/screens/settings_screen.dart';
import '../../features/shell/controllers/shell_controller.dart';
import '../../widgets/navigation/app_header.dart';
import '../app.dart';
import '../theme/app_colors.dart';
import '../theme/theme_controller.dart';
import 'app_routes.dart';
import 'auth_middleware.dart';

/// Centralized GetX route table for DotShot Admin.
class AppPages {
  AppPages._();

  static final List<GetPage<dynamic>> pages = [
    GetPage(
      name: AppRoutes.splash,
      page: () => const _SplashGateView(),
      transition: Transition.fadeIn,
    ),
    GetPage(
      name: AppRoutes.login,
      binding: AuthBinding(),
      page: () => AuthGate(
        authService: AuthService.to,
        themeProvider: ThemeController.to,
      ),
      transition: Transition.fadeIn,
    ),
    GetPage(
      name: AppRoutes.forgotPassword,
      binding: AuthBinding(),
      page: () => AuthGate(
        authService: AuthService.to,
        themeProvider: ThemeController.to,
        initialView: AuthView.forgotPassword,
      ),
      transition: Transition.fadeIn,
    ),
    GetPage(
      name: AppRoutes.shell,
      page: () => const AdminPanelRouteHost(),
      middlewares: [AuthMiddleware()],
      transition: Transition.fadeIn,
    ),
    GetPage(
      name: AppRoutes.chat,
      middlewares: [AuthMiddleware()],
      page: () => Obx(() {
        final isDark = ThemeController.to.isDark;
        return Scaffold(
          backgroundColor:
              isDark ? AppColors.darkBackground : AppColors.lightBackground,
          body: SafeArea(
            child: ChatScreen(
              controller: Get.isRegistered<ChatController>()
                  ? ChatController.to
                  : null,
              onBack: Get.back,
            ),
          ),
        );
      }),
      transition: Transition.rightToLeftWithFade,
    ),
    GetPage(
      name: AppRoutes.leaves,
      middlewares: [AuthMiddleware()],
      page: () => _SectionModalRouteScaffold(
        title: 'Leave Requests',
        subtitle: 'Review, approve and manage team leave applications',
        child: LeaveRequestsScreen(
          controller: Get.isRegistered<LeaveController>()
              ? LeaveController.to
              : null,
        ),
      ),
      transition: Transition.rightToLeftWithFade,
    ),
    GetPage(
      name: AppRoutes.lateArrivals,
      middlewares: [AuthMiddleware()],
      page: () => _SectionModalRouteScaffold(
        title: 'Late Arrivals',
        subtitle: 'Review, approve and respond to employee late-arrival messages',
        child: LateArrivalNoticesScreen(
          controller: Get.isRegistered<LateArrivalController>()
              ? LateArrivalController.to
              : null,
        ),
      ),
      transition: Transition.rightToLeftWithFade,
    ),
    GetPage(
      name: AppRoutes.eodReports,
      middlewares: [AuthMiddleware()],
      page: () => _SectionModalRouteScaffold(
        title: 'EOD Reports',
        subtitle: 'Daily end-of-day submissions and developer progress logs',
        child: EodReportsScreen(
          controller: Get.isRegistered<EodReportController>()
              ? EodReportController.to
              : null,
        ),
      ),
      transition: Transition.rightToLeftWithFade,
    ),
    GetPage(
      name: AppRoutes.notifications,
      middlewares: [AuthMiddleware()],
      page: () => _SectionModalRouteScaffold(
        title: 'Notifications',
        subtitle: 'Attendance, leave, task and system alerts',
        child: NotificationsScreen(
          controller: Get.isRegistered<NotificationController>()
              ? NotificationController.to
              : null,
          onNavigateToSection: (idx) {
            Get.back();
            if (Get.isRegistered<ShellController>()) {
              ShellController.to.selectIndex(idx);
            }
          },
        ),
      ),
      transition: Transition.rightToLeftWithFade,
    ),
    GetPage(
      name: AppRoutes.settings,
      middlewares: [AuthMiddleware()],
      page: () => _SectionModalRouteScaffold(
        title: 'Settings',
        subtitle: 'General system configuration, appearance and rules',
        child: SettingsScreen(
          controller: Get.isRegistered<SettingsController>()
              ? SettingsController.to
              : null,
          themeProvider: ThemeController.to,
        ),
      ),
      transition: Transition.rightToLeftWithFade,
    ),
    GetPage(
      name: AppRoutes.editProfile,
      middlewares: [AuthMiddleware()],
      page: () => EditProfileScreen(
        controller: Get.isRegistered<ProfileController>()
            ? ProfileController.to
            : null,
      ),
      transition: Transition.rightToLeftWithFade,
    ),
  ];
}

class _SectionModalRouteScaffold extends StatelessWidget {
  final String title;
  final String subtitle;
  final Widget child;

  const _SectionModalRouteScaffold({
    required this.title,
    required this.subtitle,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final isDark = ThemeController.to.isDark;
      final currentUser = AuthService.to.currentUserRx.value;
      final chatUnread = Get.isRegistered<ChatController>()
          ? ChatController.to.totalUnreadCount
          : 0;
      final notifUnread = Get.isRegistered<NotificationController>()
          ? NotificationController.to.unreadCount
          : 0;

      return Scaffold(
        backgroundColor:
            isDark ? AppColors.darkBackground : AppColors.lightBackground,
        body: SafeArea(
          child: Column(
            children: [
              AppHeader(
                title: title,
                subtitle: subtitle,
                themeProvider: ThemeController.to,
                unreadNotificationsCount: notifUnread,
                unreadMessagesCount: chatUnread,
                currentUser: currentUser,
                onNotificationsTap: () => Get.offNamed(AppRoutes.notifications),
                onMessagesTap: () => Get.toNamed(AppRoutes.chat),
                onProfileTap: Get.back,
                onExportTap: () {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      backgroundColor: AppColors.darkCard,
                      content: Text(
                        'Use Attendance > Export for live CSV/PDF downloads.',
                        style: TextStyle(color: Colors.white),
                      ),
                    ),
                  );
                },
                onAddEmployeeTap: Get.back,
                automaticallyImplyLeading: true,
                onBackTap: Get.back,
              ),
              Expanded(child: child),
            ],
          ),
        ),
      );
    });
  }
}

class _SplashGateView extends StatelessWidget {
  const _SplashGateView();

  @override
  Widget build(BuildContext context) {
    final isDark = ThemeController.to.isDark;
    return Scaffold(
      backgroundColor:
          isDark ? AppColors.darkBackground : AppColors.lightBackground,
      body: const Center(
        child: CircularProgressIndicator(color: AppColors.primary),
      ),
    );
  }
}
