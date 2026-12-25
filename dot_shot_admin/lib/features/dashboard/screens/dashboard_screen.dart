import 'package:flutter/material.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_dimensions.dart';
import '../../../app/theme/app_text_styles.dart';
import '../../../core/responsive/screen_type.dart';
import '../../../repositories/attendance_repository.dart';
import '../../../repositories/employee_repository.dart';
import '../../../repositories/eod_repository.dart';
import '../../../repositories/leave_repository.dart';
import '../../../repositories/notification_repository.dart';
import '../../../repositories/task_repository.dart';
import '../../../widgets/common/action_button.dart';
import '../../../widgets/common/shimmer_loading.dart';
import '../../../widgets/common/stat_card.dart';
import '../widgets/attendance_chart.dart';
import '../widgets/quick_action_card.dart';
import '../widgets/recent_activity_card.dart';
import '../widgets/team_attendance_table.dart';

class DashboardScreen extends StatelessWidget {
  final EmployeeRepository employeeRepo;
  final AttendanceRepository attendanceRepo;
  final TaskRepository taskRepo;
  final LeaveRepository? leaveRepo;
  final EodRepository? eodRepo;
  final NotificationRepository? notificationRepo;
  final VoidCallback? onAddEmployee;
  final VoidCallback? onViewTasks;
  final VoidCallback? onViewLeaves;
  final VoidCallback? onExport;
  final void Function(int sectionIndex)? onNavigateToSection;

  const DashboardScreen({
    super.key,
    required this.employeeRepo,
    required this.attendanceRepo,
    required this.taskRepo,
    this.leaveRepo,
    this.eodRepo,
    this.notificationRepo,
    this.onAddEmployee,
    this.onViewTasks,
    this.onViewLeaves,
    this.onExport,
    this.onNavigateToSection,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final screenType = ResponsiveBreakpoints.getScreenType(context);
    final isMobile = screenType == ScreenType.mobile;
    final isTablet = screenType == ScreenType.tablet;

    final listenables = <Listenable>[employeeRepo, attendanceRepo, taskRepo];
    if (leaveRepo != null) listenables.add(leaveRepo!);
    if (eodRepo != null) listenables.add(eodRepo!);
    if (notificationRepo != null) listenables.add(notificationRepo!);

    return ListenableBuilder(
      listenable: Listenable.merge(listenables),
      builder: (context, _) {
        final isAnyLoading = employeeRepo.isLoading || attendanceRepo.isLoading;
        final hasAnyData = employeeRepo.allEmployees.isNotEmpty || attendanceRepo.allRecords.isNotEmpty;

        if (isAnyLoading && !hasAnyData) {
          return const DashboardSkeleton();
        }

        return SingleChildScrollView(
          padding: EdgeInsets.symmetric(
            horizontal: isMobile ? 16 : 28,
            vertical: isMobile ? 16 : 20,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Quick Actions Bar (Single Trigger Button on Mobile, Direct Cards on Tablet/Desktop)
              _buildQuickActionsSection(context, isDark, screenType),

              SizedBox(height: isMobile ? 16 : 18),

              // Comprehensive Stat Cards Grid (8 Cards in 4-column Grid on Desktop)
              _buildStatCards(context, isMobile, isTablet),

              SizedBox(height: isMobile ? 16 : 18),

              // Attendance Overview (60%) & Recent Activity (40%) Side-by-Side on Desktop
              if (screenType == ScreenType.desktop)
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      flex: 6,
                      child: AttendanceChart(
                        height: 462,
                        attendanceRepo: attendanceRepo,
                        employeeRepo: employeeRepo,
                        leaveRepo: leaveRepo,
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      flex: 4,
                      child: RecentActivityCard(
                        height: 462,
                        attendanceRecords: attendanceRepo.allActivityRecords,
                        leaveRequests: leaveRepo?.requests,
                        tasks: taskRepo.tasks,
                        eodReports: eodRepo?.reports,
                        employees: employeeRepo.allEmployees,
                        notifications: notificationRepo?.validNotifications,
                        notificationRepo: notificationRepo,
                        employeePhotoMap: employeeRepo.employeePhotoMap,
                        employeeNameMap: employeeRepo.employeeNameMap,
                        onNavigateToSection: onNavigateToSection,
                      ),
                    ),
                  ],
                )
              else ...[
                AttendanceChart(
                  attendanceRepo: attendanceRepo,
                  employeeRepo: employeeRepo,
                  leaveRepo: leaveRepo,
                ),
                SizedBox(height: isMobile ? 14 : 16),
                RecentActivityCard(
                  attendanceRecords: attendanceRepo.allActivityRecords,
                  leaveRequests: leaveRepo?.requests,
                  tasks: taskRepo.tasks,
                  eodReports: eodRepo?.reports,
                  employees: employeeRepo.allEmployees,
                  notifications: notificationRepo?.validNotifications,
                  notificationRepo: notificationRepo,
                  employeePhotoMap: employeeRepo.employeePhotoMap,
                  employeeNameMap: employeeRepo.employeeNameMap,
                  onNavigateToSection: onNavigateToSection,
                ),
              ],

              SizedBox(height: isMobile ? 16 : 18),

              // Team Attendance — Today Table Directly Below Overview
              TeamAttendanceTable(records: attendanceRepo.todayRecords),
            ],
          ),
        );
      },
    );
  }

  /// Quick Actions Section (Responsive: Mobile shows compact bar with modal, Tablet/Desktop shows direct action cards)
  Widget _buildQuickActionsSection(
    BuildContext context,
    bool isDark,
    ScreenType screenType,
  ) {
    if (screenType == ScreenType.mobile) {
      return _buildQuickActionsBar(context, isDark, true);
    }

    final isTablet = screenType == ScreenType.tablet;
    final actions = <_QuickActionData>[
      if (onAddEmployee != null)
        _QuickActionData(
          icon: Icons.person_add_alt_1_outlined,
          title: 'Add Employee',
          subtitle: 'Register a new team member',
          onTap: onAddEmployee!,
        ),
      if (onViewTasks != null)
        _QuickActionData(
          icon: Icons.add_task_outlined,
          title: 'Manage Tasks',
          subtitle: 'Assign and track daily tasks',
          onTap: onViewTasks!,
        ),
      if (onViewLeaves != null)
        _QuickActionData(
          icon: Icons.approval_outlined,
          title: 'Review Leaves',
          subtitle: 'Approve or reject leave requests',
          onTap: onViewLeaves!,
        ),
    ];

    if (actions.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Section Header
        Row(
          children: [
            const Icon(Icons.bolt, size: 20, color: AppColors.primary),
            const SizedBox(width: 8),
            Text(
              'Quick Actions',
              style: AppTextStyles.h3(
                color: isDark
                    ? AppColors.darkTextPrimary
                    : AppColors.lightTextPrimary,
                weight: FontWeight.w700,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        // Cards Layout: Evenly spaced across Desktop and Tablet
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (int i = 0; i < actions.length; i++) ...[
                Expanded(
                  child: QuickActionCard(
                    icon: actions[i].icon,
                    title: actions[i].title,
                    subtitle: actions[i].subtitle,
                    onTap: actions[i].onTap,
                  ),
                ),
                if (i < actions.length - 1)
                  SizedBox(width: isTablet ? 12 : 14),
              ],
            ],
          ),
        ),
      ],
    );
  }

  /// Quick Actions Header with single button triggering a Bottom Sheet
  Widget _buildQuickActionsBar(
      BuildContext context,
      bool isDark,
      bool isMobile,
      ) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 16, vertical: isMobile ? 10 : 12),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkCard : AppColors.lightCard,
        borderRadius: AppDimensions.roundedMedium,
        border: Border.all(
          color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
          width: 1,
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Row(
              children: [
                const Icon(Icons.bolt, size: 20, color: AppColors.primary),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    'Quick Actions',
                    style: AppTextStyles.bodySmall(
                      color: isDark
                          ? AppColors.darkTextPrimary
                          : AppColors.lightTextPrimary,
                      weight: FontWeight.w700,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          ActionButton(
            icon: Icons.grid_view_rounded,
            text: 'Actions',
            variant: ButtonVariant.primary,
            height: 36,
            onPressed: () => _showQuickActionsBottomSheet(context, isDark),
          ),
        ],
      ),
    );
  }

  /// Bottom Sheet containing all quick actions
  void _showQuickActionsBottomSheet(BuildContext context, bool isDark) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: isDark ? AppColors.darkCard : AppColors.lightCard,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
              // Drag handle bar
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 16),
                  decoration: BoxDecoration(
                    color: isDark
                        ? AppColors.darkBorder
                        : AppColors.lightBorder,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              
              const SizedBox(height: 16),

              if (onAddEmployee != null)
                _buildActionTile(
                  context: ctx,
                  isDark: isDark,
                  icon: Icons.person_add_alt_1_outlined,
                  title: 'Add Employee',
                  subtitle: 'Register a new team member',
                  onTap: ()  {
                    Navigator.pop(ctx);
                    onAddEmployee?.call();
                  },
                ),

              if (onViewTasks != null)
                _buildActionTile(
                  context: ctx,
                  isDark: isDark,
                  icon: Icons.add_task_outlined,
                  title: 'Manage Tasks',
                  subtitle: 'Assign and track daily tasks',
                  onTap: () {
                    Navigator.pop(ctx);
                    onViewTasks?.call();
                  },
                ),

              if (onViewLeaves != null)
                _buildActionTile(
                  context: ctx,
                  isDark: isDark,
                  icon: Icons.approval_outlined,
                  title: 'Review Leaves',
                  subtitle: 'Approve or reject leave requests',
                  onTap: () {
                    Navigator.pop(ctx);
                    onViewLeaves?.call();
                  },
                ),
            ],
          ),
        ),
      );
    },
  );
}

  /// Individual action item tile inside bottom sheet
  Widget _buildActionTile({
    required BuildContext context,
    required bool isDark,
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8.0),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        shape: RoundedRectangleBorder(
          borderRadius: AppDimensions.roundedMedium,
          side: BorderSide(
            color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
            width: 1,
          ),
        ),
        leading: Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: AppColors.primary.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(icon, color: AppColors.primary, size: 22),
        ),
        title: Text(
          title,
          style: AppTextStyles.bodyMedium(
            color: isDark
                ? AppColors.darkTextPrimary
                : AppColors.lightTextPrimary,
            weight: FontWeight.w600,
          ),
        ),
        subtitle: Text(
          subtitle,
          style: AppTextStyles.bodySmall(
            color: isDark
                ? AppColors.darkTextMuted
                : AppColors.lightTextMuted,
          ),
        ),
        trailing: Icon(
          Icons.chevron_right_rounded,
          color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
        ),
        onTap: onTap,
      ),
    );
  }

  Widget _buildStatCards(BuildContext context, bool isMobile, bool isTablet) {
    final summary = attendanceRepo.daySummary;
    final totalEmp = employeeRepo.totalEmployeesCount;
    final presentCount = summary['Present'] ?? 0;
    final workingCount = summary['Working'] ?? 0;
    final onBreakCount = summary['On Break'] ?? 0;
    final halfDayCount = summary['Half Day'] ?? 0;
    final leaveCount = summary['Leave'] ?? 0;
    final absentCount =
        summary['Absent'] ??
            (totalEmp > presentCount + leaveCount
                ? totalEmp - presentCount - leaveCount
                : 0);
    final pendingLeaves = leaveRepo?.pendingCount ?? 0;
    final pendingTasks = taskRepo.totalPendingTasks;

    final rate = totalEmp > 0
        ? ((presentCount / totalEmp) * 100).toStringAsFixed(1)
        : '0';

    final cards = [
      StatCard(
        title: 'Total Employees',
        value: '$totalEmp',
        subtext: '${employeeRepo.activeEmployeesCount} active on roster',
        subtextColor: AppColors.success,
        icon: Icons.people_outline,
      ),
      StatCard(
        title: 'Present Today',
        value: '$presentCount',
        subtext: '$rate% attendance rate',
        subtextColor: AppColors.success,
        icon: Icons.check_circle_outline,
      ),
      StatCard(
        title: 'Working',
        value: '$workingCount',
        subtext: 'Currently on shift',
        subtextColor: AppColors.info,
        icon: Icons.laptop_chromebook,
      ),
      StatCard(
        title: 'On Break',
        value: '$onBreakCount',
        subtext: 'Max allowed 45m',
        subtextColor: AppColors.warning,
        icon: Icons.coffee_outlined,
      ),
      StatCard(
        title: 'Half Day',
        value: '$halfDayCount',
        subtext: 'Punch after 10:45 AM',
        subtextColor: AppColors.halfDay,
        icon: Icons.timelapse_outlined,
      ),
      StatCard(
        title: 'Leave',
        value: '$leaveCount',
        subtext: '$pendingLeaves pending review',
        subtextColor: pendingLeaves > 0
            ? AppColors.warning
            : AppColors.darkTextMuted,
        icon: Icons.calendar_today_outlined,
      ),
      StatCard(
        title: 'Absent',
        value: '$absentCount',
        subtext: 'Unlogged staff',
        subtextColor: absentCount > 0 ? AppColors.error : AppColors.success,
        icon: Icons.person_off_outlined,
      ),
      StatCard(
        title: 'Pending Tasks',
        value: '$pendingTasks',
        subtext: '${taskRepo.dueTodayCount} due today',
        subtextColor: AppColors.warning,
        icon: Icons.assignment_outlined,
      ),
    ];

    if (isMobile) {
      return Column(
        children: [
          for (int i = 0; i < cards.length; i += 2) ...[
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(child: cards[i]),
                  const SizedBox(width: 10),
                  if (i + 1 < cards.length)
                    Expanded(child: cards[i + 1])
                  else
                    const Spacer(),
                ],
              ),
            ),
            if (i + 2 < cards.length) const SizedBox(height: 12),
          ],
        ],
      );
    } else if (isTablet) {
      return Column(
        children: [
          Row(
            children: cards
                .take(4)
                .map(
                  (card) => Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: card,
                ),
              ),
            )
                .toList(),
          ),
          const SizedBox(height: 10),
          Row(
            children: cards
                .skip(4)
                .take(4)
                .map(
                  (card) => Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: card,
                ),
              ),
            )
                .toList(),
          ),
        ],
      );
    } else {
      // Desktop: 4-Column Grid with equal heights, widths, and aligned 14px spacing
      return Column(
        children: [
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (int i = 0; i < 4; i++) ...[
                  Expanded(child: cards[i]),
                  if (i < 3) const SizedBox(width: 14),
                ],
              ],
            ),
          ),
          const SizedBox(height: 14),
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (int i = 4; i < 8; i++) ...[
                  Expanded(child: cards[i]),
                  if (i < 7) const SizedBox(width: 14),
                ],
              ],
            ),
          ),
        ],
      );
    }
  }
}

class _QuickActionData {
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _QuickActionData({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });
}