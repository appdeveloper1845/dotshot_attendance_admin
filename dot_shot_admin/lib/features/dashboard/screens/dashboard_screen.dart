import 'package:flutter/material.dart';
import 'package:get/get.dart' hide ScreenType;
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_dimensions.dart';
import '../../../app/theme/app_text_styles.dart';
import '../../../core/responsive/screen_type.dart';
import '../../../widgets/common/action_button.dart';
import '../../../widgets/common/shimmer_loading.dart';
import '../../../widgets/common/stat_card.dart';
import '../controllers/dashboard_controller.dart';
import '../widgets/attendance_chart.dart';
import '../widgets/quick_action_card.dart';
import '../widgets/recent_activity_card.dart';
import '../widgets/team_attendance_table.dart';

/// Pure GetX Dashboard screen. Contains ZERO legacy ChangeNotifier dependencies.
class DashboardScreen extends StatelessWidget {
  final DashboardController? controller;
  final VoidCallback? onAddEmployee;
  final VoidCallback? onViewTasks;
  final VoidCallback? onViewLeaves;
  final VoidCallback? onExport;
  final void Function(int sectionIndex)? onNavigateToSection;

  const DashboardScreen({
    super.key,
    this.controller,
    this.onAddEmployee,
    this.onViewTasks,
    this.onViewLeaves,
    this.onExport,
    this.onNavigateToSection,
  });

  @override
  Widget build(BuildContext context) {
    final ctrl = controller ?? DashboardController.to;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final screenType = ResponsiveBreakpoints.getScreenType(context);
    final isMobile = screenType == ScreenType.mobile;
    final isTablet = screenType == ScreenType.tablet;

    return Obx(() {
      if (ctrl.isLoading.value && !ctrl.hasAnyData) {
        return const DashboardSkeleton();
      }

      final errorMsg = ctrl.errorMessage.value;

      return RefreshIndicator(
        color: AppColors.primary,
        backgroundColor: isDark ? AppColors.darkCard : AppColors.lightCard,
        onRefresh: ctrl.refreshDashboard,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: EdgeInsets.symmetric(
            horizontal: isMobile ? 16 : 28,
            vertical: isMobile ? 16 : 20,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (errorMsg != null) ...[
                _buildErrorBanner(ctrl, errorMsg, isDark),
                const SizedBox(height: 12),
              ],

              _buildQuickActionsSection(context, isDark, screenType),

              SizedBox(height: isMobile ? 16 : 18),

              _buildStatCards(ctrl, isMobile, isTablet),

              SizedBox(height: isMobile ? 16 : 18),

              if (screenType == ScreenType.desktop)
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      flex: 6,
                      child: AttendanceChart(
                        height: 462,
                        data: ctrl.weekOverviewData.toList(),
                        summary: Map<String, int>.from(ctrl.daySummary),
                        totalEmployeesCount: ctrl.totalEmployeesCount.value,
                        selectedMonth: ctrl.selectedMonth.value,
                        onPreviousMonth: ctrl.previousMonth,
                        onNextMonth: ctrl.nextMonth,
                        isLoading: ctrl.isChartLoading.value,
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      flex: 4,
                      child: RecentActivityCard(
                        height: 462,
                        attendanceRecords: ctrl.todayRecords.toList(),
                        leaveRequests: ctrl.leaveRequests.toList(),
                        tasks: ctrl.tasks.toList(),
                        eodReports: ctrl.eodReports.toList(),
                        employees: ctrl.employees.toList(),
                        notifications: ctrl.validNotifications,
                        onMarkNotificationRead: ctrl.markNotificationRead,
                        employeePhotoMap:
                            Map<String, String>.from(ctrl.employeePhotoMap),
                        employeeNameMap:
                            Map<String, String>.from(ctrl.employeeNameMap),
                        onNavigateToSection: onNavigateToSection,
                      ),
                    ),
                  ],
                )
              else ...[
                AttendanceChart(
                  data: ctrl.weekOverviewData.toList(),
                  summary: Map<String, int>.from(ctrl.daySummary),
                  totalEmployeesCount: ctrl.totalEmployeesCount.value,
                  selectedMonth: ctrl.selectedMonth.value,
                  onPreviousMonth: ctrl.previousMonth,
                  onNextMonth: ctrl.nextMonth,
                  isLoading: ctrl.isChartLoading.value,
                ),
                SizedBox(height: isMobile ? 14 : 16),
                RecentActivityCard(
                  attendanceRecords: ctrl.todayRecords.toList(),
                  leaveRequests: ctrl.leaveRequests.toList(),
                  tasks: ctrl.tasks.toList(),
                  eodReports: ctrl.eodReports.toList(),
                  employees: ctrl.employees.toList(),
                  notifications: ctrl.validNotifications,
                  onMarkNotificationRead: ctrl.markNotificationRead,
                  employeePhotoMap:
                      Map<String, String>.from(ctrl.employeePhotoMap),
                  employeeNameMap:
                      Map<String, String>.from(ctrl.employeeNameMap),
                  onNavigateToSection: onNavigateToSection,
                ),
              ],

              SizedBox(height: isMobile ? 16 : 18),

              TeamAttendanceTable(records: ctrl.todayRecords.toList()),
            ],
          ),
        ),
      );
    });
  }

  Widget _buildErrorBanner(
    DashboardController ctrl,
    String errorMsg,
    bool isDark,
  ) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.errorTint,
        borderRadius: AppDimensions.roundedMedium,
        border: Border.all(color: AppColors.error.withValues(alpha: 0.4)),
      ),
      child: Row(
        children: [
          const Icon(Icons.wifi_off_rounded, size: 18, color: AppColors.error),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              errorMsg,
              style: AppTextStyles.bodySmall(
                color: isDark
                    ? AppColors.darkTextPrimary
                    : AppColors.lightTextPrimary,
              ),
            ),
          ),
          TextButton(
            onPressed: ctrl.refreshDashboard,
            child: Text(
              'Retry',
              style: AppTextStyles.caption(
                color: AppColors.primary,
                weight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildQuickActionsSection(
    BuildContext context,
    bool isDark,
    ScreenType screenType,
  ) {
    if (screenType == ScreenType.mobile) {
      return _buildQuickActionsBar(context, isDark);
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
                if (i < actions.length - 1) SizedBox(width: isTablet ? 12 : 14),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildQuickActionsBar(BuildContext context, bool isDark) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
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
                    isDark: isDark,
                    icon: Icons.person_add_alt_1_outlined,
                    title: 'Add Employee',
                    subtitle: 'Register a new team member',
                    onTap: () {
                      Navigator.pop(ctx);
                      onAddEmployee?.call();
                    },
                  ),
                if (onViewTasks != null)
                  _buildActionTile(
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

  Widget _buildActionTile({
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

  Widget _buildStatCards(
    DashboardController ctrl,
    bool isMobile,
    bool isTablet,
  ) {
    final summary = ctrl.daySummary;
    final totalEmp = ctrl.totalEmployeesCount.value;
    final presentCount = summary['Present'] ?? 0;
    final workingCount = summary['Working'] ?? 0;
    final onBreakCount = summary['On Break'] ?? 0;
    final halfDayCount = summary['Half Day'] ?? 0;
    final leaveCount = summary['Leave'] ?? 0;
    final companyLeaveCount = summary['CompanyLeave'] ?? 0;
    final absentCount = summary['Absent'] ??
        (totalEmp > presentCount + leaveCount
            ? totalEmp - presentCount - leaveCount
            : 0);
    final pendingLeaves = ctrl.pendingLeavesCount.value;
    final pendingTasks = ctrl.pendingTasksCount.value;
    final rate = totalEmp > 0
        ? ((presentCount / totalEmp) * 100).toStringAsFixed(1)
        : '0';

    final leaveSubtext = companyLeaveCount > 0
        ? '$pendingLeaves pending • $companyLeaveCount holiday'
        : '$pendingLeaves pending review';

    final cards = [
      StatCard(
        title: 'Total Employees',
        value: '$totalEmp',
        subtext: '${ctrl.activeEmployeesCount.value} active on roster',
        subtextColor: AppColors.success,
        icon: Icons.people_outline,
        onTap: () => onNavigateToSection?.call(1),
      ),
      StatCard(
        title: 'Present Today',
        value: '$presentCount',
        subtext: '$rate% attendance rate',
        subtextColor: AppColors.success,
        icon: Icons.check_circle_outline,
        onTap: () => onNavigateToSection?.call(2),
      ),
      StatCard(
        title: 'Working',
        value: '$workingCount',
        subtext: 'Currently on shift',
        subtextColor: AppColors.info,
        icon: Icons.laptop_chromebook,
        onTap: () => onNavigateToSection?.call(2),
      ),
      StatCard(
        title: 'On Break',
        value: '$onBreakCount',
        subtext: 'Max allowed 45m',
        subtextColor: AppColors.warning,
        icon: Icons.coffee_outlined,
        onTap: () => onNavigateToSection?.call(2),
      ),
      StatCard(
        title: 'Half Day',
        value: '$halfDayCount',
        subtext: 'Punch after 10:45 AM',
        subtextColor: AppColors.halfDay,
        icon: Icons.timelapse_outlined,
        onTap: () => onNavigateToSection?.call(2),
      ),
      StatCard(
        title: 'Leave',
        value: '$leaveCount',
        subtext: leaveSubtext,
        subtextColor: pendingLeaves > 0
            ? AppColors.warning
            : AppColors.darkTextMuted,
        icon: Icons.calendar_today_outlined,
        onTap: () => onNavigateToSection?.call(3),
      ),
      StatCard(
        title: 'Absent',
        value: '$absentCount',
        subtext: 'Unlogged staff',
        subtextColor: absentCount > 0 ? AppColors.error : AppColors.success,
        icon: Icons.person_off_outlined,
        onTap: () => onNavigateToSection?.call(2),
      ),
      StatCard(
        title: 'Pending Tasks',
        value: '$pendingTasks',
        subtext: '${ctrl.dueTodayTasksCount.value} due today',
        subtextColor: AppColors.warning,
        icon: Icons.assignment_outlined,
        onTap: () => onNavigateToSection?.call(4),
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
