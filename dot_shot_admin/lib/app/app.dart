import 'package:flutter/material.dart';
import 'package:get/get.dart' hide ScreenType;
import '../core/constants/app_constants.dart';
import '../core/responsive/screen_type.dart';
import '../core/services/auth_service.dart';
import '../features/attendance/controllers/attendance_controller.dart';
import '../features/attendance/screens/attendance_screen.dart';
import '../features/auth/screens/auth_gate.dart';
import '../features/chat/controllers/chat_controller.dart';
import '../features/chat/screens/chat_screen.dart';
import '../features/dashboard/controllers/dashboard_controller.dart';
import '../features/dashboard/screens/dashboard_screen.dart';
import '../features/employees/controllers/employee_controller.dart';
import '../features/employees/screens/employees_screen.dart';
import '../features/employees/widgets/add_employee_dialog.dart';
import '../features/eod_reports/controllers/eod_report_controller.dart';
import '../features/eod_reports/screens/eod_reports_screen.dart';
import '../features/late_arrivals/controllers/late_arrival_controller.dart';
import '../features/late_arrivals/screens/late_arrival_notices_screen.dart';
import '../features/leave_requests/controllers/leave_controller.dart';
import '../features/leave_requests/screens/leave_requests_screen.dart';
import '../features/notifications/controllers/notification_controller.dart';
import '../features/notifications/screens/notifications_screen.dart';
import '../features/profile/controllers/profile_controller.dart';
import '../features/profile/screens/profile_screen.dart';
import '../features/settings/controllers/settings_controller.dart';
import '../features/settings/screens/settings_screen.dart';
import '../features/shell/controllers/shell_controller.dart';
import '../features/tasks/controllers/task_controller.dart';
import '../features/tasks/screens/tasks_screen.dart';
import '../widgets/common/notification_toast_overlay.dart';
import '../widgets/navigation/app_header.dart';
import '../widgets/navigation/desktop_sidebar.dart';
import '../widgets/navigation/mobile_bottom_nav.dart';
import '../widgets/navigation/tablet_sidebar.dart';
import 'bindings/initial_binding.dart';
import 'bindings/shell_binding.dart';
import 'routes/app_pages.dart';
import 'routes/app_routes.dart';
import 'theme/app_colors.dart';
import 'theme/app_text_styles.dart';
import 'theme/app_theme.dart';
import 'theme/theme_controller.dart';

class DotShotAdminApp extends StatefulWidget {
  final AuthService? authService;
  final ThemeController? themeController;

  const DotShotAdminApp({
    super.key,
    this.authService,
    this.themeController,
  });

  @override
  State<DotShotAdminApp> createState() => _DotShotAdminAppState();
}

class _DotShotAdminAppState extends State<DotShotAdminApp> {
  late final InitialBinding _initialBinding;
  Worker? _authWorker;
  bool _shellInitialized = false;

  @override
  void initState() {
    super.initState();
    _initialBinding = InitialBinding(
      authServiceOverride: widget.authService,
      themeControllerOverride: widget.themeController,
    );
    _initialBinding.dependencies();

    final auth = AuthService.to;
    _syncShellLifecycle(auth.isAuthenticated);
    _authWorker = ever<bool>(auth.isAuthenticatedRx, _syncShellLifecycle);
  }

  void _syncShellLifecycle(bool authenticated) {
    if (authenticated && !_shellInitialized) {
      ShellBinding().dependencies();
      _shellInitialized = true;
    } else if (!authenticated && _shellInitialized) {
      ShellBinding.disposeSession();
      _shellInitialized = false;
    }
  }

  @override
  void dispose() {
    _authWorker?.dispose();
    if (_shellInitialized) {
      ShellBinding.disposeSession();
      _shellInitialized = false;
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final themeController = ThemeController.to;
    final authService = AuthService.to;

    return Obx(() {
      return GetMaterialApp(
        title: '${AppConstants.appName} ${AppConstants.appSubtitle}',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.lightTheme,
        darkTheme: AppTheme.darkTheme,
        themeMode: themeController.themeMode,
        getPages: AppPages.pages,
        builder: (context, child) {
          return MediaQuery(
            data: MediaQuery.of(context).copyWith(
              textScaler: MediaQuery.of(context)
                  .textScaler
                  .clamp(minScaleFactor: 0.85, maxScaleFactor: 1.2),
            ),
            child: child!,
          );
        },
        home: Obx(() {
          if (!authService.isInitializedRx.value) {
            return Scaffold(
              backgroundColor: themeController.isDark
                  ? AppColors.darkBackground
                  : AppColors.lightBackground,
              body: const Center(
                child: CircularProgressIndicator(color: AppColors.primary),
              ),
            );
          }

          if (!authService.isAuthenticated) {
            return AuthGate(
              authService: authService,
              themeProvider: themeController,
            );
          }

          if (!_shellInitialized) {
            ShellBinding().dependencies();
            _shellInitialized = true;
          }

          return const AdminPanelRouteHost();
        }),
      );
    });
  }
}

/// Resolves session-scoped GetX controllers and mounts [AdminPanelShell].
class AdminPanelRouteHost extends StatelessWidget {
  const AdminPanelRouteHost({super.key});

  @override
  Widget build(BuildContext context) {
    if (!Get.isRegistered<ShellController>()) {
      Get.put<ShellController>(ShellController(), permanent: false);
    }

    return AdminPanelShell(
      shellController: ShellController.to,
      themeProvider: ThemeController.to,
      authService: AuthService.to,
    );
  }
}

class AdminPanelShell extends StatefulWidget {
  final ShellController shellController;
  final ThemeController themeProvider;
  final AuthService authService;

  const AdminPanelShell({
    super.key,
    required this.shellController,
    required this.themeProvider,
    required this.authService,
  });

  @override
  State<AdminPanelShell> createState() => _AdminPanelShellState();
}

class _AdminPanelShellState extends State<AdminPanelShell> {
  @override
  void initState() {
    super.initState();
    final targetPage = Uri.base.queryParameters['targetPage'];
    if (targetPage != null && targetPage.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          widget.shellController
              .routeNotification(targetPage, {'targetPage': targetPage});
        }
      });
    }
  }

  void _openAddEmployeeDialog() {
    final messenger = ScaffoldMessenger.maybeOf(context);
    showDialog<void>(
      context: context,
      builder: (_) => AddEmployeeDialog(
        onEmployeeAdded: (newEmp) async {
          if (Get.isRegistered<EmployeeController>()) {
            final res = await EmployeeController.to.addEmployee(newEmp);
            messenger?.showSnackBar(
              SnackBar(
                backgroundColor: res.ok ? AppColors.primary : AppColors.error,
                content: Text(
                  res.message,
                  style: AppTextStyles.body(color: Colors.white),
                ),
              ),
            );
          }
        },
      ),
    );
  }

  void _exportCurrentView() {
    final title = widget.shellController.pageTitle;
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(
      SnackBar(
        backgroundColor: AppColors.darkCard,
        content: Text(
          'Use Attendance > Export for live CSV/PDF downloads ($title view).',
          style: AppTextStyles.body(color: Colors.white),
        ),
      ),
    );
  }

  Widget _buildPage(int selectedIndex) {
    final shell = widget.shellController;
    switch (selectedIndex) {
      case 0:
        return DashboardScreen(
          controller: Get.isRegistered<DashboardController>()
              ? DashboardController.to
              : null,
          onAddEmployee: _openAddEmployeeDialog,
          onViewTasks: () => shell.selectIndex(4),
          onViewLeaves: () => shell.selectIndex(3),
          onExport: _exportCurrentView,
          onNavigateToSection: shell.selectIndex,
        );
      case 1:
        return EmployeesScreen(
          controller: Get.isRegistered<EmployeeController>()
              ? EmployeeController.to
              : null,
        );
      case 2:
        return AttendanceScreen(
          controller: Get.isRegistered<AttendanceController>()
              ? AttendanceController.to
              : null,
          currentUser: widget.authService.currentUser,
        );
      case 3:
        return LeaveRequestsScreen(
          controller: Get.isRegistered<LeaveController>()
              ? LeaveController.to
              : null,
        );
      case 4:
        return TasksScreen(
          controller: Get.isRegistered<TaskController>()
              ? TaskController.to
              : null,
        );
      case 5:
        return EodReportsScreen(
          controller: Get.isRegistered<EodReportController>()
              ? EodReportController.to
              : null,
        );
      case 6:
        return ChatScreen(
          controller: Get.isRegistered<ChatController>()
              ? ChatController.to
              : null,
        );
      case 7:
        return NotificationsScreen(
          controller: Get.isRegistered<NotificationController>()
              ? NotificationController.to
              : null,
          onNavigateToSection: shell.selectIndex,
        );
      case 8:
        return SettingsScreen(
          controller: Get.isRegistered<SettingsController>()
              ? SettingsController.to
              : null,
          themeProvider: widget.themeProvider,
        );
      case 9:
        return ProfileScreen(
          controller: Get.isRegistered<ProfileController>()
              ? ProfileController.to
              : null,
          authService: widget.authService,
          onNavigateToSection: shell.openSectionFromProfile,
        );
      case 10:
        return LateArrivalNoticesScreen(
          controller: Get.isRegistered<LateArrivalController>()
              ? LateArrivalController.to
              : null,
        );
      default:
        return DashboardScreen(
          controller: Get.isRegistered<DashboardController>()
              ? DashboardController.to
              : null,
          onAddEmployee: _openAddEmployeeDialog,
          onViewTasks: () => shell.selectIndex(4),
          onViewLeaves: () => shell.selectIndex(3),
          onExport: _exportCurrentView,
          onNavigateToSection: shell.selectIndex,
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final screenType = ResponsiveBreakpoints.getScreenType(context);
    final isMobile = screenType == ScreenType.mobile;
    final isTablet = screenType == ScreenType.tablet;
    final shell = widget.shellController;

    return Obx(() {
      final notifCount = Get.isRegistered<NotificationController>()
          ? NotificationController.to.unreadCount
          : 0;
      final leaveCount = Get.isRegistered<LeaveController>()
          ? LeaveController.to.pendingCount
          : 0;
      final lateArrivalCount = Get.isRegistered<LateArrivalController>()
          ? LateArrivalController.to.pendingCount
          : 0;
      final chatCount = Get.isRegistered<ChatController>()
          ? ChatController.to.totalUnreadCount
          : 0;
      final selectedIndex = shell.selectedIndex.value;
      final currentUser = widget.authService.currentUserRx.value;
      final toast = shell.activeToast.value;
      final showBack = shell.shouldShowBackButton;

      return PopScope(
        canPop: !shell.canPopToPrevious,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) {
            shell.handleBack();
          }
        },
        child: Scaffold(
          body: Stack(
            children: [
              Row(
                children: [
                  if (!isMobile && !isTablet)
                    DesktopSidebar(
                      selectedIndex: selectedIndex,
                      onItemSelected: shell.selectIndex,
                      leaveBadgeCount: leaveCount,
                      lateArrivalBadgeCount: lateArrivalCount,
                      notificationBadgeCount: notifCount,
                      chatBadgeCount: chatCount,
                      currentUser: currentUser,
                    ),
                  if (isTablet)
                    TabletSidebar(
                      selectedIndex: selectedIndex,
                      onItemSelected: shell.selectIndex,
                      leaveBadgeCount: leaveCount,
                      lateArrivalBadgeCount: lateArrivalCount,
                      notificationBadgeCount: notifCount,
                      chatBadgeCount: chatCount,
                      currentUser: currentUser,
                    ),
                  Expanded(
                    child: Column(
                      children: [
                        AppHeader(
                          title: shell.pageTitle,
                          subtitle: shell.pageSubtitle,
                          mobileSubtitle: shell.mobileSubtitle,
                          themeProvider: widget.themeProvider,
                          unreadNotificationsCount: notifCount,
                          unreadMessagesCount: chatCount,
                          currentUser: currentUser,
                          onNotificationsTap: () => shell.selectIndex(7),
                          onMessagesTap: () => shell.openRoute(AppRoutes.chat),
                          onProfileTap: () => shell.selectIndex(9),
                          onExportTap: _exportCurrentView,
                          onAddEmployeeTap: _openAddEmployeeDialog,
                          automaticallyImplyLeading: showBack,
                          onBackTap: showBack ? shell.handleBack : null,
                        ),
                        Expanded(
                          child: AnimatedSwitcher(
                            duration: const Duration(milliseconds: 250),
                            transitionBuilder: (child, animation) =>
                                FadeTransition(
                              opacity: animation,
                              child: child,
                            ),
                            child: KeyedSubtree(
                              key: ValueKey<int>(selectedIndex),
                              child: _buildPage(selectedIndex),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              if (toast != null)
                Positioned(
                  top: isMobile ? 8 : 16,
                  right: isMobile ? 0 : 16,
                  left: isMobile ? 0 : null,
                  child: SafeArea(
                    child: Align(
                      alignment: isMobile
                          ? Alignment.topCenter
                          : Alignment.topRight,
                      child: NotificationToastOverlay(
                        key: ValueKey<String>(toast.id),
                        notification: toast,
                        onTap: shell.handleToastTap,
                        onDismiss: shell.dismissToast,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          bottomNavigationBar: (isMobile && selectedIndex != 7)
              ? MobileBottomNav(
                  selectedIndex: selectedIndex,
                  onItemSelected: shell.selectIndex,
                )
              : null,
        ),
      );
    });
  }
}
