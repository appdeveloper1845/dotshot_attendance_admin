import 'package:flutter/material.dart';
import '../core/constants/app_constants.dart';
import '../core/responsive/screen_type.dart';
import '../core/services/auth_service.dart';
import '../core/services/notification_service.dart';
import '../features/attendance/screens/attendance_screen.dart';
import '../features/auth/screens/auth_gate.dart';
import '../features/chat/screens/chat_screen.dart';
import '../features/dashboard/screens/dashboard_screen.dart';
import '../features/employees/screens/employees_screen.dart';
import '../features/employees/widgets/add_employee_dialog.dart';
import '../features/eod_reports/screens/eod_reports_screen.dart';
import '../features/leave_requests/screens/leave_requests_screen.dart';
import '../features/notifications/screens/notifications_screen.dart';
import '../features/profile/screens/profile_screen.dart';
import '../features/settings/screens/settings_screen.dart';
import '../features/tasks/screens/tasks_screen.dart';
import '../repositories/attendance_repository.dart';
import '../repositories/admin_leave_repository.dart';
import '../repositories/chat_repository.dart';
import '../repositories/employee_repository.dart';
import '../repositories/eod_repository.dart';
import '../repositories/leave_repository.dart';
import '../repositories/notification_repository.dart';
import '../repositories/task_repository.dart';
import '../widgets/navigation/app_header.dart';
import '../widgets/navigation/desktop_sidebar.dart';
import '../widgets/navigation/mobile_bottom_nav.dart';
import '../widgets/navigation/tablet_sidebar.dart';
import 'theme/app_colors.dart';
import 'theme/app_text_styles.dart';
import 'theme/app_theme.dart';
import 'theme/theme_provider.dart';

class DotShotAdminApp extends StatefulWidget {
  final AuthService? authService;

  const DotShotAdminApp({super.key, this.authService});

  @override
  State<DotShotAdminApp> createState() => _DotShotAdminAppState();
}

class _DotShotAdminAppState extends State<DotShotAdminApp> {
  late final ThemeProvider _themeProvider;
  late final AuthService _authService;
  late EmployeeRepository _employeeRepo;
  late AttendanceRepository _attendanceRepo;
  late LeaveRepository _leaveRepo;
  late AdminLeaveRepository _adminLeaveRepo;
  late TaskRepository _taskRepo;
  late EodRepository _eodRepo;
  late NotificationRepository _notificationRepo;
  late ChatRepository _chatRepo;
  bool _repositoriesInitialized = false;

  @override
  void initState() {
    super.initState();
    _themeProvider = ThemeProvider();
    _authService = widget.authService ?? AuthService();

    _authService.addListener(_handleAuthChanged);
    if (_authService.isAuthenticated) _initializeRepositories();
  }

  void _handleAuthChanged() {
    if (_authService.isAuthenticated) {
      if (!_repositoriesInitialized) _initializeRepositories();
    } else if (_repositoriesInitialized) {
      _disposeRepositories();
    }
  }

  void _initializeRepositories() {
    _employeeRepo = EmployeeRepository();
    _attendanceRepo = AttendanceRepository();
    _leaveRepo = LeaveRepository();
    _adminLeaveRepo = AdminLeaveRepository();
    _taskRepo = TaskRepository();
    _eodRepo = EodRepository();
    _notificationRepo = NotificationRepository();
    _chatRepo = ChatRepository();

    _repositoriesInitialized = true;
    _employeeRepo.addListener(_syncEmployeeNames);
    _leaveRepo.addListener(_syncLeavesToAttendance);
    _adminLeaveRepo.addListener(_syncAdminLeavesToAttendance);
    _syncEmployeeNames();
    _syncAdminLeavesToAttendance();

    // Initialize FCM push notification service & listeners
    AdminNotificationService().init();
  }

  void _syncAdminLeavesToAttendance() {
    if (!_repositoriesInitialized) return;
    _attendanceRepo.updateAdminLeaves(_adminLeaveRepo.allLeaves);
  }

  void _syncLeavesToAttendance() {
    if (!_repositoriesInitialized) return;
    _attendanceRepo.updateApprovedLeaves(_leaveRepo.allRequests);
  }

  void _syncEmployeeNames() {
    if (!_repositoriesInitialized) return;
    final map = _employeeRepo.employeeNameMap;
    final photos = _employeeRepo.employeePhotoMap;
    final excludedAdminIds = _employeeRepo.adminUids.union(_employeeRepo.adminEmpIds);
    final excludedAdminNames = _employeeRepo.adminNames;
    final activeEmployees = _employeeRepo.allEmployees;
    final leaveRequests = _leaveRepo.allRequests;

    _attendanceRepo.updateEmployeeNames(
      map,
      photos,
      excludedAdminIds,
      excludedAdminNames,
      activeEmployees,
      leaveRequests,
    );
    _leaveRepo.updateEmployeeNames(map, photos, excludedAdminIds, excludedAdminNames);
    _taskRepo.updateEmployeeNames(map, photos, excludedAdminIds, excludedAdminNames);
    _eodRepo.updateEmployeeNames(map, photos, excludedAdminIds, excludedAdminNames);
    _notificationRepo.updateEmployeeInfo(map, photos);
  }

  @override
  void dispose() {
    _authService.removeListener(_handleAuthChanged);
    _themeProvider.dispose();
    if (widget.authService == null) {
      _authService.dispose();
    }
    if (_repositoriesInitialized) _disposeRepositories();
    super.dispose();
  }

  void _disposeRepositories() {
    _repositoriesInitialized = false;
    _employeeRepo.removeListener(_syncEmployeeNames);
    _leaveRepo.removeListener(_syncLeavesToAttendance);
    _adminLeaveRepo.removeListener(_syncAdminLeavesToAttendance);
    _employeeRepo.dispose();
    _attendanceRepo.dispose();
    _leaveRepo.dispose();
    _adminLeaveRepo.dispose();
    _taskRepo.dispose();
    _eodRepo.dispose();
    _notificationRepo.dispose();
    _chatRepo.dispose();
  }

  Widget _buildRootScreen() {
    if (!_authService.isInitialized) {
      return Scaffold(
        backgroundColor: _themeProvider.isDark
            ? AppColors.darkBackground
            : AppColors.lightBackground,
        body: const Center(
          child: CircularProgressIndicator(color: AppColors.primary),
        ),
      );
    }

    if (!_authService.isAuthenticated) {
      return AuthGate(authService: _authService, themeProvider: _themeProvider);
    }

    return AdminPanelShell(
      themeProvider: _themeProvider,
      authService: _authService,
      employeeRepo: _employeeRepo,
      attendanceRepo: _attendanceRepo,
      leaveRepo: _leaveRepo,
      adminLeaveRepo: _adminLeaveRepo,
      taskRepo: _taskRepo,
      eodRepo: _eodRepo,
      notificationRepo: _notificationRepo,
      chatRepo: _chatRepo,
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([_themeProvider, _authService]),
      builder: (context, _) {
        return MaterialApp(
          title: '${AppConstants.appName} ${AppConstants.appSubtitle}',
          debugShowCheckedModeBanner: false,
          theme: AppTheme.lightTheme,
          darkTheme: AppTheme.darkTheme,
          themeMode: _themeProvider.themeMode,
          // Prevent excessive system font scaling from breaking layouts
          builder: (context, child) {
            return MediaQuery(
              data: MediaQuery.of(context).copyWith(
                textScaler: MediaQuery.of(
                  context,
                ).textScaler.clamp(minScaleFactor: 0.85, maxScaleFactor: 1.2),
              ),
              child: child!,
            );
          },
          home: _buildRootScreen(),
        );
      },
    );
  }
}

class AdminPanelShell extends StatefulWidget {
  final ThemeProvider themeProvider;
  final AuthService authService;
  final EmployeeRepository employeeRepo;
  final AttendanceRepository attendanceRepo;
  final LeaveRepository leaveRepo;
  final AdminLeaveRepository adminLeaveRepo;
  final TaskRepository taskRepo;
  final EodRepository eodRepo;
  final NotificationRepository notificationRepo;
  final ChatRepository chatRepo;

  const AdminPanelShell({
    super.key,
    required this.themeProvider,
    required this.authService,
    required this.employeeRepo,
    required this.attendanceRepo,
    required this.leaveRepo,
    required this.adminLeaveRepo,
    required this.taskRepo,
    required this.eodRepo,
    required this.notificationRepo,
    required this.chatRepo,
  });

  @override
  State<AdminPanelShell> createState() => _AdminPanelShellState();
}

class _AdminPanelShellState extends State<AdminPanelShell> {
  int _selectedIndex = 0;
  final List<int> _navigationHistory = [];

  @override
  void initState() {
    super.initState();
    AdminNotificationService().onNotificationTapped = (targetPage, data) {
      _handleNotificationRouting(targetPage, data);
    };

    final targetPage = Uri.base.queryParameters['targetPage'];
    if (targetPage != null && targetPage.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _handleNotificationRouting(targetPage, {'targetPage': targetPage});
        }
      });
    }
  }

  void _handleNotificationRouting(String targetPage, Map<String, dynamic> data) {
    final page = targetPage.toLowerCase();
    int targetIndex = 7;
    if (page.contains('attend') || page.contains('check') || page.contains('break')) {
      targetIndex = 2;
    } else if (page.contains('leave')) {
      targetIndex = 3;
    } else if (page.contains('task')) {
      targetIndex = 4;
    } else if (page.contains('eod')) {
      targetIndex = 5;
    } else if (page.contains('chat') || page.contains('message')) {
      targetIndex = 6;
    } else if (page.contains('employ') || page.contains('user') || page.contains('profile')) {
      targetIndex = 1;
    } else if (page.contains('setting')) {
      targetIndex = 8;
    } else if (page.contains('dashboard')) {
      targetIndex = 0;
    }
    _onNavigationItemSelected(targetIndex);
  }

  void _openMessagesScreen() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (ctx) => Scaffold(
          backgroundColor: widget.themeProvider.isDark
              ? AppColors.darkBackground
              : AppColors.lightBackground,
          body: SafeArea(
            child: ChatScreen(
              chatRepo: widget.chatRepo,
              employeeRepo: widget.employeeRepo,
              onBack: () => Navigator.of(ctx).pop(),
            ),
          ),
        ),
      ),
    );
  }

  void _openSectionFromProfile(int index) {
    if (index == 6) {
      _openMessagesScreen();
      return;
    }

    String title;
    String subtitle;
    Widget screen;

    switch (index) {
      case 3:
        title = 'Leave Requests';
        subtitle = 'Review, approve and manage team leave applications';
        screen = LeaveRequestsScreen(
          leaveRepo: widget.leaveRepo,
          authService: widget.authService,
        );
        break;
      case 5:
        title = 'EOD Reports';
        subtitle = 'Daily end-of-day submissions and developer progress logs';
        screen = EodReportsScreen(eodRepo: widget.eodRepo);
        break;
      case 7:
        title = 'Notifications';
        subtitle = 'Attendance, leave, task and system alerts';
        screen = NotificationsScreen(
          notificationRepo: widget.notificationRepo,
          onNavigateToSection: (idx) {
            _onNavigationItemSelected(idx);
          },
        );
        break;
      case 8:
        title = 'Settings';
        subtitle = 'General system configuration, appearance and rules';
        screen = SettingsScreen(themeProvider: widget.themeProvider);
        break;
      default:
        _onNavigationItemSelected(index);
        return;
    }

    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (ctx) => PopScope(
          canPop: true,
          child: Scaffold(
            backgroundColor: widget.themeProvider.isDark
                ? AppColors.darkBackground
                : AppColors.lightBackground,
            body: SafeArea(
              child: Column(
                children: [
                  AppHeader(
                    title: title,
                    subtitle: subtitle,
                    themeProvider: widget.themeProvider,
                    unreadNotificationsCount: widget.notificationRepo.unreadCount,
                    unreadMessagesCount: widget.chatRepo.totalUnreadCount,
                    currentUser: widget.authService.currentUser,
                    onNotificationsTap: () => _openSectionFromProfile(7),
                    onMessagesTap: _openMessagesScreen,
                    onProfileTap: () => Navigator.of(ctx).pop(),
                    onExportTap: _exportCurrentView,
                    onAddEmployeeTap: _openAddEmployeeDialog,
                    automaticallyImplyLeading: true,
                    onBackTap: () => Navigator.of(ctx).pop(),
                  ),
                  Expanded(child: screen),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _onNavigationItemSelected(int index) {
    if (index == 6) {
      _openMessagesScreen();
      return;
    }
    if (_selectedIndex != index) {
      setState(() {
        _navigationHistory.add(_selectedIndex);
        _selectedIndex = index;
      });
    }
  }

  void _handleBackNavigation() {
    if (_navigationHistory.isNotEmpty) {
      final prev = _navigationHistory.removeLast();
      setState(() {
        _selectedIndex = prev;
      });
    } else if (_selectedIndex != 0) {
      setState(() {
        _selectedIndex = 0;
      });
    }
  }

  void _openAddEmployeeDialog() {
    showDialog(
      context: context,
      builder: (context) => AddEmployeeDialog(
        onEmployeeAdded: (newEmp) {
          widget.employeeRepo.addEmployee(newEmp);
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              backgroundColor: AppColors.primary,
              content: Text(
                'Employee ${newEmp.name} (${newEmp.id}) added successfully!',
                style: AppTextStyles.body(color: Colors.white),
              ),
            ),
          );
        },
      ),
    );
  }

  void _exportCurrentView() {
    final pageNames = [
      'Dashboard Overview',
      'Employees Directory',
      'Attendance Records',
      'Leave Requests',
      'Tasks List',
      'EOD Reports',
      'Messages History',
      'Notifications Log',
      'System Settings',
      'Administrator Profile',
    ];
    final title = pageNames[_selectedIndex.clamp(0, pageNames.length - 1)];
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: AppColors.primary,
        content: Text(
          '$title exported successfully to CSV!',
          style: AppTextStyles.body(color: Colors.white),
        ),
      ),
    );
  }

  String _getPageTitle() {
    switch (_selectedIndex) {
      case 0:
        return 'Dashboard';
      case 1:
        return 'Employees';
      case 2:
        return 'Attendance';
      case 3:
        return 'Leave Requests';
      case 4:
        return 'Tasks';
      case 5:
        return 'EOD Reports';
      case 6:
        return 'Messages';
      case 7:
        return 'Notifications';
      case 8:
        return 'Settings';
      case 9:
        return 'Profile';
      default:
        return 'Dashboard';
    }
  }

  String _getPageSubtitle() {
    switch (_selectedIndex) {
      case 0:
        return 'Attendance overview and team activity for today';
      case 1:
        return 'Manage employee profiles, face registration and status';
      case 2:
        return 'Team monthly attendance records and calendar summary';
      case 3:
        return 'Review, approve and manage team leave applications';
      case 4:
        return 'Track deliverables and employee project assignments';
      case 5:
        return 'Daily end-of-day submissions and developer progress logs';
      case 6:
        return 'Direct employee messaging, attendance support and instant updates';
      case 7:
        return 'Attendance, leave, task and system alerts';
      case 8:
        return 'General system configuration, appearance and rules';
      case 9:
        return 'Administrator credentials, employment details and profile management';
      default:
        return '';
    }
  }

  Widget _getCurrentPage() {
    switch (_selectedIndex) {
      case 0:
        return DashboardScreen(
          employeeRepo: widget.employeeRepo,
          attendanceRepo: widget.attendanceRepo,
          taskRepo: widget.taskRepo,
          leaveRepo: widget.leaveRepo,
          eodRepo: widget.eodRepo,
          notificationRepo: widget.notificationRepo,
          onAddEmployee: _openAddEmployeeDialog,
          onViewTasks: () => _onNavigationItemSelected(4),
          onViewLeaves: () => _onNavigationItemSelected(3),
          onExport: _exportCurrentView,
          onNavigateToSection: _onNavigationItemSelected,
        );
      case 1:
        return EmployeesScreen(employeeRepo: widget.employeeRepo);
      case 2:
        return AttendanceScreen(
          attendanceRepo: widget.attendanceRepo,
          employeeRepo: widget.employeeRepo,
          adminLeaveRepo: widget.adminLeaveRepo,
          currentUser: widget.authService.currentUser,
        );
      case 3:
        return LeaveRequestsScreen(
          leaveRepo: widget.leaveRepo,
          authService: widget.authService,
        );
      case 4:
        return TasksScreen(
          taskRepo: widget.taskRepo,
          employeeRepo: widget.employeeRepo,
        );
      case 5:
        return EodReportsScreen(eodRepo: widget.eodRepo);
      case 6:
        return ChatScreen(
          chatRepo: widget.chatRepo,
          employeeRepo: widget.employeeRepo,
        );
      case 7:
        return NotificationsScreen(
          notificationRepo: widget.notificationRepo,
          onNavigateToSection: _onNavigationItemSelected,
        );
      case 8:
        return SettingsScreen(themeProvider: widget.themeProvider);
      case 9:
        return ProfileScreen(
          authService: widget.authService,
          onNavigateToSection: _openSectionFromProfile,
        );
      default:
        return DashboardScreen(
          employeeRepo: widget.employeeRepo,
          attendanceRepo: widget.attendanceRepo,
          taskRepo: widget.taskRepo,
          leaveRepo: widget.leaveRepo,
          eodRepo: widget.eodRepo,
          notificationRepo: widget.notificationRepo,
          onAddEmployee: _openAddEmployeeDialog,
          onViewTasks: () => _onNavigationItemSelected(4),
          onViewLeaves: () => _onNavigationItemSelected(3),
          onExport: _exportCurrentView,
          onNavigateToSection: _onNavigationItemSelected,
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final screenType = ResponsiveBreakpoints.getScreenType(context);
    final isMobile = screenType == ScreenType.mobile;
    final isTablet = screenType == ScreenType.tablet;

    return ListenableBuilder(
      listenable: Listenable.merge([
        widget.leaveRepo,
        widget.notificationRepo,
        widget.chatRepo,
        widget.authService,
      ]),
      builder: (context, _) {
        final leaveCount = widget.leaveRepo.pendingCount;
        final notifCount = widget.notificationRepo.unreadCount;
        final chatCount = widget.chatRepo.totalUnreadCount;
        final currentUser = widget.authService.currentUser;

        return PopScope(
          canPop: _selectedIndex == 0 && _navigationHistory.isEmpty,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop) {
              _handleBackNavigation();
            }
          },
          child: Scaffold(
            body: Stack(
              children: [
                Row(
                  children: [
                    // Desktop Sidebar
                    if (!isMobile && !isTablet)
                      DesktopSidebar(
                        selectedIndex: _selectedIndex,
                        onItemSelected: _onNavigationItemSelected,
                        leaveBadgeCount: leaveCount,
                        notificationBadgeCount: notifCount,
                        chatBadgeCount: chatCount,
                        currentUser: currentUser,
                      ),

                    // Tablet Compact Sidebar
                    if (isTablet)
                      TabletSidebar(
                        selectedIndex: _selectedIndex,
                        onItemSelected: _onNavigationItemSelected,
                        leaveBadgeCount: leaveCount,
                        notificationBadgeCount: notifCount,
                        chatBadgeCount: chatCount,
                        currentUser: currentUser,
                      ),

                    // Main Content Area
                    Expanded(
                      child: Column(
                        children: [
                          // Header
                          AppHeader(
                            title: _getPageTitle(),
                            subtitle: _getPageSubtitle(),
                            themeProvider: widget.themeProvider,
                            unreadNotificationsCount: notifCount,
                            unreadMessagesCount: chatCount,
                            currentUser: currentUser,
                            onNotificationsTap: () => _onNavigationItemSelected(7),
                            onMessagesTap: _openMessagesScreen,
                            onProfileTap: () => _onNavigationItemSelected(9),
                            onExportTap: _exportCurrentView,
                            onAddEmployeeTap: _openAddEmployeeDialog,
                            automaticallyImplyLeading: (_selectedIndex == 7 ||
                                (_navigationHistory.isNotEmpty &&
                                    !(_selectedIndex == 0 ||
                                        _selectedIndex == 1 ||
                                        _selectedIndex == 2 ||
                                        _selectedIndex == 4 ||
                                        _selectedIndex == 9))),
                            onBackTap: (_selectedIndex == 7 ||
                                    (_navigationHistory.isNotEmpty &&
                                        !(_selectedIndex == 0 ||
                                            _selectedIndex == 1 ||
                                            _selectedIndex == 2 ||
                                            _selectedIndex == 4 ||
                                            _selectedIndex == 9)))
                                ? _handleBackNavigation
                                : null,
                          ),

                          // Active Page with animated transition
                          Expanded(
                            child: AnimatedSwitcher(
                              duration: const Duration(milliseconds: 250),
                              transitionBuilder: (child, animation) {
                                return FadeTransition(
                                  opacity: animation,
                                  child: child,
                                );
                              },
                              child: KeyedSubtree(
                                key: ValueKey<int>(_selectedIndex),
                                child: _getCurrentPage(),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),

            // Mobile Bottom Navigation Bar: hidden completely on Notifications page (_selectedIndex == 7)
            bottomNavigationBar: (isMobile && _selectedIndex != 7)
                ? MobileBottomNav(
                    selectedIndex: _selectedIndex,
                    onItemSelected: _onNavigationItemSelected,
                  )
                : null,
          ),
        );
      },
    );
  }
}
