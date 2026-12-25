import 'package:flutter/material.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_dimensions.dart';
import '../../../app/theme/app_text_styles.dart';
import '../../../core/responsive/screen_type.dart';
import '../../../models/app_notification.dart';
import '../../../models/employee.dart';
import '../../../repositories/notification_repository.dart';
import '../../../widgets/common/action_button.dart';
import '../../../widgets/common/employee_avatar.dart';
import '../../../widgets/common/empty_state.dart';
import '../../../widgets/common/shimmer_loading.dart';
import '../widgets/send_notification_dialog.dart';

class NotificationsScreen extends StatefulWidget {
  final NotificationRepository notificationRepo;
  final ValueChanged<int>? onNavigateToSection;

  const NotificationsScreen({
    super.key,
    required this.notificationRepo,
    this.onNavigateToSection,
  });

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  final TextEditingController _searchController = TextEditingController();
  
  @override
  void initState() {
    super.initState();
    _searchController.text = widget.notificationRepo.searchQuery;
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _openSendDialog() {
    final messenger = ScaffoldMessenger.of(context);
    showDialog(
      context: context,
      builder: (context) => SendNotificationDialog(
        onSend: ({
          required String title,
          required String message,
          required String category,
        }) async {
          try {
            await widget.notificationRepo.sendNotification(
              title: title,
              message: message,
              type: category,
            );
            messenger.showSnackBar(
              SnackBar(
                backgroundColor: AppColors.primary,
                content: Text(
                  'Notification "$title" broadcasted successfully to all devices!',
                  style: AppTextStyles.body(color: Colors.white),
                ),
              ),
            );
          } catch (e) {
            messenger.showSnackBar(
              SnackBar(
                backgroundColor: AppColors.error,
                content: Text(
                  'Failed to send notification: $e',
                  style: AppTextStyles.body(color: Colors.white),
                ),
              ),
            );
          }
        },
      ),
    );
  }

  void _handleNotificationTap(AppNotification notif) {
    if (!notif.isRead) {
      widget.notificationRepo.markAsRead(notif.id);
    }
    if (widget.onNavigateToSection != null) {
      widget.onNavigateToSection!(notif.targetNavIndex);
    }
  }


  void _showDeleteSingleConfirmation(BuildContext context, AppNotification notif) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: isDark ? AppColors.darkCard : AppColors.lightCard,
        shape: RoundedRectangleBorder(
          borderRadius: AppDimensions.roundedLarge,
          side: BorderSide(
            color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
          ),
        ),
        title: Row(
          children: [
            const Icon(Icons.delete_outline_rounded, color: AppColors.error, size: 22),
            const SizedBox(width: 8),
            Text(
              'Delete Notification',
              style: AppTextStyles.h2(
                color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
              ),
            ),
          ],
        ),
        content: Text(
          'Are you sure you want to permanently delete this notification "${notif.title}" for ${notif.cleanEmployeeName}? This action cannot be undone.',
          style: AppTextStyles.body(
            color: isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text(
              'Cancel',
              style: AppTextStyles.body(
                color: isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary,
              ),
            ),
          ),
          ActionButton(
            text: 'Delete',
            icon: Icons.delete_rounded,
            variant: ButtonVariant.danger,
            onPressed: () {
              Navigator.of(ctx).pop();
              widget.notificationRepo.deleteNotification(notif.id);
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  backgroundColor: AppColors.primary,
                  content: Text(
                    'Notification deleted.',
                    style: AppTextStyles.body(color: Colors.white),
                  ),
                  duration:  Duration(seconds: 2),
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  void _showClearAllConfirmation(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Theme.of(context).brightness == Brightness.dark
            ? AppColors.darkCard
            : AppColors.lightCard,
        shape: RoundedRectangleBorder(
          borderRadius: AppDimensions.roundedLarge,
          side: BorderSide(
            color: Theme.of(context).brightness == Brightness.dark
                ? AppColors.darkBorder
                : AppColors.lightBorder,
          ),
        ),
        title: Text(
          'Clear All Notifications',
          style: AppTextStyles.h2(
            color: Theme.of(context).brightness == Brightness.dark
                ? AppColors.darkTextPrimary
                : AppColors.lightTextPrimary,
          ),
        ),
        content: Text(
          'Are you sure you want to permanently delete all notifications from Firestore history? This action cannot be undone.',
          style: AppTextStyles.body(
            color: Theme.of(context).brightness == Brightness.dark
                ? AppColors.darkTextSecondary
                : AppColors.lightTextSecondary,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text(
              'Cancel',
              style: AppTextStyles.body(
                color: Theme.of(context).brightness == Brightness.dark
                    ? AppColors.darkTextSecondary
                    : AppColors.lightTextSecondary,
              ),
            ),
          ),
          ActionButton(
            text: 'Clear All',
            icon: Icons.delete_forever_rounded,
            variant: ButtonVariant.danger,
            onPressed: () {
              Navigator.of(ctx).pop();
              widget.notificationRepo.clearAllNotifications();
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  backgroundColor: AppColors.primary,
                  content: Text(
                    'All notifications cleared.',
                    style: AppTextStyles.body(color: Colors.white),
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isMobile = ResponsiveBreakpoints.isMobile(context);
    final repo = widget.notificationRepo;
    return ListenableBuilder(
      listenable: repo,
      builder: (context, _) {
        if (repo.isLoading && repo.allNotifications.isEmpty) {
          return const NotificationsSkeleton();
        }

        if (repo.errorMessage != null && repo.allNotifications.isEmpty) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.error_outline_rounded, color: AppColors.error, size: 48),
                  const SizedBox(height: 16),
                  Text(
                    'Error Loading Notifications',
                    style: AppTextStyles.h2(
                      color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    repo.errorMessage!,
                    textAlign: TextAlign.center,
                    style: AppTextStyles.body(
                      color: isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary,
                    ),
                  ),
                  const SizedBox(height: 16),
                  ActionButton(
                    text: 'Retry',
                    icon: Icons.refresh_rounded,
                    variant: ButtonVariant.primary,
                    onPressed: () => repo.refresh(),
                  ),
                ],
              ),
            ),
          );
        }

        final groupedNotifications = repo.groupedByDate;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [                                                                             
            Padding(
              padding: EdgeInsets.only(
                left: isMobile ? 16 : 28,
                right: isMobile ? 16 : 28,
                top: 14,
                bottom: 12,
              ),
              child: _buildControls(context, isDark, isMobile),                                                    
            ),
            Expanded(
              child: groupedNotifications.isEmpty
                  ? Center(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
                        child: EmptyState(
                          icon: Icons.notifications_none_outlined,
                          title: repo.allNotifications.isEmpty
                              ? 'No Notifications Yet'
                              : 'No Matching Notifications',
                          description: repo.allNotifications.isEmpty
                              ? 'Real-time employee activity alerts will appear here permanently as team members log in, check in, apply for leaves, and submit daily EOD reports.'
                              : 'There are no activities matching your active date ("${repo.dateFilter}") or category ("${repo.filterType}") filter.',
                          actionText: repo.allNotifications.isEmpty ? null : 'Reset All Filters',
                          onAction: repo.allNotifications.isEmpty
                              ? null
                              : () {
                                  repo.setDateFilter('All');
                                  repo.setFilterType('All');
                                  repo.setOnlyUnread(false);
                                  repo.setSearchQuery('');
                                  _searchController.clear();
                                },
                        ),
                      ),
                    )
                  : ListView.builder(
                      padding: EdgeInsets.only(
                        left: isMobile ? 16 : 28,
                        right: isMobile ? 16 : 28,
                        bottom: isMobile ? 16 : 28,
                      ),
                      itemCount: groupedNotifications.keys.length + (repo.canLoadMore ? 1 : 0),
                      itemBuilder: (context, groupIndex) {
                        if (groupIndex == groupedNotifications.keys.length) {
                          return Center(
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 16),
                              child: TextButton.icon(
                                onPressed: repo.loadMore,
                                icon: const Icon(Icons.expand_more_rounded, size: 20),
                                label: const Text('Load More Notifications'),
                              ),
                            ),
                          );
                        }
                        final dateLabel = groupedNotifications.keys.elementAt(groupIndex);
                        final itemsInGroup = groupedNotifications[dateLabel]!;
                        return _buildDateGroupSection(
                          context: context,
                          dateLabel: dateLabel,
                          items: itemsInGroup,
                          isDark: isDark,
                        );
                      },
                    ),
            ),
          ],
        );
      },
    );
  }

  /// Builds Date Header and its Notification Cards
  Widget _buildDateGroupSection({
    required BuildContext context,
    required String dateLabel,
    required List<AppNotification> items,
    required bool isDark,
  }) {
    final unreadInGroup = items.where((n) => !n.isRead).length;

    Color dateAccentColor;
    IconData dateIcon;
    if (dateLabel == 'Today') {
      dateAccentColor = AppColors.primary;
      dateIcon = Icons.today_rounded;
    } else if (dateLabel == 'Yesterday') {
      dateAccentColor = const Color(0xFF0EA5E9); // Ocean Blue
      dateIcon = Icons.history_rounded;
    } else {
      dateAccentColor = isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);
      dateIcon = Icons.calendar_month_rounded;
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Date Group Header
        Container(
          margin: const EdgeInsets.only(top: 14, bottom: 8),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF141E33) : const Color(0xFFF1F5F9),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: isDark ? const Color(0xFF1E2D4A) : const Color(0xFFE2E8F0),
            ),
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(5),
                decoration: BoxDecoration(
                  color: dateAccentColor.withValues(alpha: 0.15),
                  shape: BoxShape.circle,
                ),
                child: Icon(dateIcon, color: dateAccentColor, size: 16),
              ),
              const SizedBox(width: 10),
              Text(
                dateLabel,
                style: AppTextStyles.body(
                  color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
                  weight: FontWeight.w800,
                ).copyWith(fontSize: 14),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: dateAccentColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  '${items.length} ${items.length == 1 ? "activity" : "activities"}',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: dateAccentColor,
                  ),
                ),
              ),
              if (unreadInGroup > 0) ...[
                const SizedBox(width: 6),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                  decoration: BoxDecoration(
                    color: AppColors.primary.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.primary.withValues(alpha: 0.3)),
                  ),
                  child: Text(
                    '$unreadInGroup unread',
                    style: const TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w800,
                      color: AppColors.primary,
                    ),
                  ),
                ),
              ],
              const Spacer(),
              if (items.isNotEmpty && items.first.createdAt != null)
                Text(
                  items.first.formattedDate,
                  style: AppTextStyles.caption(
                    color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
                  ),
                ),
            ],
          ),
        ),

        // List of Notification Cards for this Date
        ...items.map((item) {
          return Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: _NotificationCard(
              key: ValueKey(item.id),
              notification: item,
              onTap: () => _handleNotificationTap(item),
              onToggleRead: () => widget.notificationRepo.toggleRead(item.id),
              onDelete: () => _showDeleteSingleConfirmation(context, item),
            ),
          );
        }),
      ],
    );
  }

  /// Builds Filter Bars, Date Selector, Search & Action Buttons
  Widget _buildControls(BuildContext context, bool isDark, bool isMobile) {
    final repo = widget.notificationRepo;

    // 1. Date Filter Row (Today / Yesterday / Previous / Pick Date)
    final dateChips = SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Column(
        children: [
          // Row(
          //   children: [
          //     _buildFilterChip(
          //       label: 'All Dates',
          //       count: repo.allNotifications.length,
          //       isSelected: repo.dateFilter == 'All',
          //       isDark: isDark,
          //       onTap: () => repo.setDateFilter('All'),
          //     ),
          //     const SizedBox(width: 8),
          //     _buildFilterChip(
          //       label: 'Today',
          //       count: repo.todayCount,
          //       isSelected: repo.dateFilter == 'Today',
          //       isDark: isDark,
          //       highlightCount: repo.unreadTodayCount > 0,
          //       onTap: () => repo.setDateFilter('Today'),
          //     ),
          //     const SizedBox(width: 8),
          //     _buildFilterChip(
          //       label: 'Yesterday',
          //       count: repo.yesterdayCount,
          //       isSelected: repo.dateFilter == 'Yesterday',
          //       isDark: isDark,
          //       onTap: () => repo.setDateFilter('Yesterday'),
          //     ),
          //     const SizedBox(width: 8),
          //     _buildFilterChip(
          //       label: 'Previous Dates',
          //       count: repo.previousDatesCount,
          //       isSelected: repo.dateFilter == 'Previous Dates',
          //       isDark: isDark,
          //       onTap: () => repo.setDateFilter('Previous Dates'),
          //     ),
          //     const SizedBox(width: 8),
          //
          //     // Custom Date Picker button
          //     MouseRegion(
          //       cursor: SystemMouseCursors.click,
          //       child: GestureDetector(
          //         onTap: () => _pickCustomDate(context),
          //         child: AnimatedContainer(
          //           duration: const Duration(milliseconds: 150),
          //           padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          //           decoration: BoxDecoration(
          //             color: repo.dateFilter == 'Custom'
          //                 ? AppColors.primary.withValues(alpha: 0.15)
          //                 : (isDark ? AppColors.darkCard : AppColors.lightCard),
          //             borderRadius: AppDimensions.roundedFull,
          //             border: Border.all(
          //               color: repo.dateFilter == 'Custom'
          //                   ? AppColors.primary
          //                   : (isDark ? AppColors.darkBorder : AppColors.lightBorder),
          //               width: repo.dateFilter == 'Custom' ? 1.4 : 1,
          //             ),
          //           ),
          //           child: Row(
          //             mainAxisSize: MainAxisSize.min,
          //             children: [
          //               Icon(
          //                 Icons.calendar_today_rounded,
          //                 size: 14,
          //                 color: repo.dateFilter == 'Custom'
          //                     ? AppColors.primary
          //                     : (isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary),
          //               ),
          //               const SizedBox(width: 6),
          //               Text(
          //                 repo.selectedCustomDate != null
          //                     ? DateFormat('dd MMM yyyy').format(repo.selectedCustomDate!)
          //                     : 'Select Date',
          //                 style: AppTextStyles.caption(
          //                   color: repo.dateFilter == 'Custom'
          //                       ? (isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary)
          //                       : (isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary),
          //                   weight: repo.dateFilter == 'Custom' ? FontWeight.w700 : FontWeight.w500,
          //                 ),
          //               ),
          //               if (repo.selectedCustomDate != null) ...[
          //                 const SizedBox(width: 4),
          //                 GestureDetector(
          //                   onTap: () {
          //                     repo.setSelectedCustomDate(null);
          //                     repo.setDateFilter('All');
          //                   },
          //                   child: const Icon(Icons.close_rounded, size: 14, color: AppColors.error),
          //                 ),
          //               ],
          //             ],
          //           ),
          //         ),
          //       ),
          //     ),
          //   ],
          // ),
        ],
      ),
    );

    // 2. Activity Category Filter Row
    final categoryChips = SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          _buildFilterChip(
            label: 'All Activities',
            count: repo.notifications.length,
            isSelected: repo.filterType == 'All',
            isDark: isDark,
            onTap: () => repo.setFilterType('All'),
          ),
          const SizedBox(width: 8),
          _buildFilterChip(
            label: 'Unread',
            count: repo.unreadCount,
            isSelected: repo.filterType == 'Unread',
            isDark: isDark,
            highlightCount: true,
            onTap: () => repo.setFilterType('Unread'),
          ),
          const SizedBox(width: 8),
          _buildFilterChip(
            label: 'Attendance',
            count: repo.attendanceCount,
            isSelected: repo.filterType == 'attendance',
            isDark: isDark,
            onTap: () => repo.setFilterType('attendance'),
          ),
          const SizedBox(width: 8),
          _buildFilterChip(
            label: 'Login / Logout',
            count: repo.loginLogoutCount,
            isSelected: repo.filterType == 'login',
            isDark: isDark,
            onTap: () => repo.setFilterType('login'),
          ),
          const SizedBox(width: 8),
          _buildFilterChip(
            label: 'Leaves',
            count: repo.leaveCount,
            isSelected: repo.filterType == 'leave',
            isDark: isDark,
            onTap: () => repo.setFilterType('leave'),
          ),
          const SizedBox(width: 8),
          _buildFilterChip(
            label: 'EOD Reports',
            count: repo.eodCount,
            isSelected: repo.filterType == 'eod',
            isDark: isDark,
            onTap: () => repo.setFilterType('eod'),
          ),
          const SizedBox(width: 8),
          _buildFilterChip(
            label: 'Tasks',
            count: repo.taskCount,
            isSelected: repo.filterType == 'task',
            isDark: isDark,
            onTap: () => repo.setFilterType('task'),
          ),
          const SizedBox(width: 8),
          _buildFilterChip(
            label: 'Profile & Users',
            count: repo.profileCount,
            isSelected: repo.filterType == 'profile',
            isDark: isDark,
            onTap: () => repo.setFilterType('profile'),
          ),
          const SizedBox(width: 8),
          _buildFilterChip(
            label: 'System Alerts',
            count: repo.systemCount,
            isSelected: repo.filterType == 'system',
            isDark: isDark,
            onTap: () => repo.setFilterType('system'),
          ),
        ],
      ),
    );

    // 3. Search and Actions
    final searchAndActionRow = Row(
      children: [
        // Search Box
        Expanded(
          child: Container(
            height: 38,
            decoration: BoxDecoration(
              color: isDark ? AppColors.darkCard : AppColors.lightCard,
              borderRadius: AppDimensions.roundedMedium,
              border: Border.all(
                color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
              ),
            ),
            child: TextField(
              controller: _searchController,
              onChanged: (val) => repo.setSearchQuery(val),
              style: AppTextStyles.body(
                color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
              ).copyWith(fontSize: 13),
              decoration: InputDecoration(
                hintText: 'Search by employee name, ID, title, or message...',
                hintStyle: AppTextStyles.caption(
                  color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
                ),
                prefixIcon: Icon(
                  Icons.search_rounded,
                  size: 18,
                  color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
                ),
                suffixIcon: _searchController.text.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear_rounded, size: 16),
                        onPressed: () {
                          _searchController.clear();
                          repo.setSearchQuery('');
                        },
                      )
                    : null,
                border: InputBorder.none,
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(vertical: 9, horizontal: 8),
              ),
            ),
          ),
        ),

        const SizedBox(width: 10),

        // Unread Only toggle
        MouseRegion(
          cursor: SystemMouseCursors.click,
          child: GestureDetector(
            onTap: () => repo.setOnlyUnread(!repo.onlyUnread),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 150),
              height: 38,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                color: repo.onlyUnread
                    ? AppColors.primary.withValues(alpha: 0.15)
                    : (isDark ? AppColors.darkCard : AppColors.lightCard),
                borderRadius: AppDimensions.roundedMedium,
                border: Border.all(
                  color: repo.onlyUnread
                      ? AppColors.primary
                      : (isDark ? AppColors.darkBorder : AppColors.lightBorder),
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    repo.onlyUnread
                        ? Icons.check_circle_rounded
                        : Icons.radio_button_unchecked_rounded,
                    size: 15,
                    color: repo.onlyUnread
                        ? AppColors.primary
                        : (isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    'Unread',
                    style: AppTextStyles.caption(
                      color: repo.onlyUnread
                          ? (isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary)
                          : (isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary),
                      weight: repo.onlyUnread ? FontWeight.w700 : FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),

        const SizedBox(width: 10),

        // Mark All Read Button
        if (repo.unreadCount > 0) ...[
          ActionButton(
            icon: Icons.done_all_rounded,
            text: isMobile ? null : 'Mark all read',
            variant: ButtonVariant.secondary,
            onPressed: repo.markAllAsRead,
          ),
          const SizedBox(width: 10),
        ],

        // Clear All (Admin permanent delete)
        if (repo.allNotifications.isNotEmpty) ...[
          IconButton(
            tooltip: 'Clear all notifications',
            icon: const Icon(Icons.delete_sweep_outlined, size: 20),
            color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
            onPressed: () => _showClearAllConfirmation(context),
          ),
          const SizedBox(width: 6),
        ],

        // Broadcast New Alert
        ActionButton(
          icon: Icons.send_outlined,
          text: isMobile ? null : 'Send Alert',
          variant: ButtonVariant.primary,
          onPressed: _openSendDialog,
        ),
      ],
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        searchAndActionRow,
        const SizedBox(height: 10),
        dateChips,
        const SizedBox(height: 8),
        categoryChips,
      ],
    );
  }

  Widget _buildFilterChip({
    required String label,
    required int count,
    required bool isSelected,
    required bool isDark,
    required VoidCallback onTap,
    bool highlightCount = false,
  }) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
          decoration: BoxDecoration(
            color: isSelected
                ? AppColors.primary
                : (isDark ? AppColors.darkCard : AppColors.lightCard),
            borderRadius: AppDimensions.roundedFull,
            border: Border.all(
              color: isSelected
                  ? AppColors.primary
                  : (isDark ? AppColors.darkBorder : AppColors.lightBorder),
              width: 1,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                label,
                style: AppTextStyles.caption(
                  color: isSelected
                      ? Colors.white
                      : (isDark
                            ? AppColors.darkTextSecondary
                            : AppColors.lightTextSecondary),
                  weight: isSelected ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
              if (count > 0) ...[
                const SizedBox(width: 6),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                  decoration: BoxDecoration(
                    color: isSelected
                        ? Colors.white.withValues(alpha: 0.25)
                        : (highlightCount
                            ? AppColors.primary.withValues(alpha: 0.15)
                            : (isDark ? const Color(0xFF26334D) :  Color(0xFFE2E8F0))),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    '$count',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: isSelected
                          ? Colors.white
                          : (highlightCount
                              ? AppColors.primary
                              : (isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary)),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _NotificationCard extends StatelessWidget {
  final AppNotification notification;
  final VoidCallback onTap;
  final VoidCallback onToggleRead;
  final VoidCallback onDelete;

  const _NotificationCard({
    super.key,
    required this.notification,
    required this.onTap,
    required this.onToggleRead,
    required this.onDelete,
  });

  static IconData _getIcon(String type, String eventType, String title) {
    final t = type.toLowerCase();
    final et = eventType.toLowerCase();
    final tl = title.toLowerCase();

    if (et.contains('check_in') || tl.contains('checked in') || tl.contains('check-in')) {
      return Icons.login_rounded;
    } else if (et.contains('check_out') || tl.contains('checked out') || tl.contains('check-out')) {
      return Icons.logout_rounded;
    } else if (et.contains('break_start') || tl.contains('on break') || (t.contains('break') && tl.contains('start'))) {
      return Icons.coffee_rounded;
    } else if (et.contains('break_end') || tl.contains('resumed work') || (t.contains('break') && tl.contains('resume'))) {
      return Icons.play_arrow_rounded;
    } else if (et.contains('login') || tl.contains('logged in') || tl.contains('sign in')) {
      return Icons.vpn_key_rounded;
    } else if (et.contains('logout') || tl.contains('logged out') || tl.contains('sign out')) {
      return Icons.exit_to_app_rounded;
    } else if (t.contains('leave') || et.contains('leave')) {
      if (et.contains('approved') || tl.contains('approved')) return Icons.check_circle_rounded;
      if (et.contains('rejected') || tl.contains('rejected')) return Icons.cancel_rounded;
      return Icons.event_note_rounded;
    } else if (t.contains('eod') || et.contains('eod')) {
      return Icons.assignment_turned_in_rounded;
    } else if (t.contains('task') || et.contains('task')) {
      if (tl.contains('completed')) return Icons.task_alt_rounded;
      if (tl.contains('in progress')) return Icons.pending_actions_rounded;
      return Icons.assignment_outlined;
    } else if (et.contains('profile') || t.contains('profile')) {
      return Icons.badge_outlined;
    } else if (t.contains('user')) {
      return Icons.person_add_alt_1_rounded;
    } else if (t.contains('chat') || t.contains('message')) {
      return Icons.chat_bubble_rounded;
    } else if (t.contains('attend')) {
      return Icons.access_time_filled_rounded;
    }
    return Icons.notifications_rounded;
  }

  static Color _getCategoryColor(String type, String eventType, String title) {
    final t = type.toLowerCase();
    final et = eventType.toLowerCase();
    final tl = title.toLowerCase();

    if (et.contains('check_in') || tl.contains('checked in') || tl.contains('check-in')) {
      return const Color(0xFF10B981); // Emerald
    } else if (et.contains('check_out') || tl.contains('checked out') || tl.contains('check-out')) {
      return const Color(0xFF3B82F6); // Blue
    } else if (et.contains('break_start') || tl.contains('on break')) {
      return AppColors.warning;
    } else if (et.contains('break_end') || tl.contains('resumed work')) {
      return const Color(0xFF06B6D4); // Cyan
    } else if (et.contains('login') || tl.contains('logged in')) {
      return const Color(0xFF10B981); // Emerald
    } else if (et.contains('logout') || tl.contains('logged out')) {
      return const Color(0xFFF97316); // Orange
    } else if (t.contains('leave') || et.contains('leave')) {
      if (et.contains('approved') || tl.contains('approved')) return const Color(0xFF10B981);
      if (et.contains('rejected') || tl.contains('rejected')) return AppColors.error;
      return AppColors.leave;
    } else if (t.contains('eod') || et.contains('eod')) {
      return const Color(0xFF8B5CF6); // Violet
    } else if (t.contains('task') || et.contains('task')) {
      if (tl.contains('completed')) return const Color(0xFF10B981);
      if (tl.contains('in progress')) return const Color(0xFFF59E0B);
      return const Color(0xFF3B82F6);
    } else if (t.contains('profile') || et.contains('profile')) {
      return const Color(0xFF6366F1); // Indigo
    } else if (t.contains('user')) {
      return const Color(0xFFF59E0B); // Amber
    } else if (t.contains('chat') || t.contains('message')) {
      return const Color(0xFF06B6D4);
    }
    return AppColors.primary;
  }

  static String _getCategoryLabel(String type, String eventType, String title) {
    final t = type.toLowerCase();
    final et = eventType.toLowerCase();
    final tl = title.toLowerCase();

    if (et.contains('check_in') || tl.contains('checked in')) return 'Check-In';
    if (et.contains('check_out') || tl.contains('checked out')) return 'Check-Out';
    if (et.contains('break_start') || tl.contains('on break')) return 'Break Start';
    if (et.contains('break_end') || tl.contains('resumed work')) return 'Break End';
    if (et.contains('login') || tl.contains('logged in')) return 'Login';
    if (et.contains('logout') || tl.contains('logged out')) return 'Logout';
    if (t.contains('leave') || et.contains('leave')) {
      if (et.contains('approved') || tl.contains('approved')) return 'Leave Approved';
      if (et.contains('rejected') || tl.contains('rejected')) return 'Leave Rejected';
      return 'Leave Request';
    }
    if (t.contains('eod') || et.contains('eod')) {
      if (et.contains('update') || tl.contains('updated')) return 'EOD Update';
      return 'EOD Report';
    }
    if (t.contains('task') || et.contains('task')) {
      if (tl.contains('completed')) return 'Task Done';
      if (tl.contains('in progress')) return 'Task In Progress';
      return 'Task';
    }
    if (et.contains('profile_create') || tl.contains('enrolled')) return 'New Profile';
    if (t.contains('profile') || et.contains('profile')) return 'Profile Update';
    if (t.contains('user')) return 'New User';
    if (t.contains('chat') || t.contains('message')) return 'Message';
    if (t.contains('attendance')) return 'Attendance';
    return 'Notification';
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final notif = notification;
    final iconColor = _getCategoryColor(notif.type, notif.eventType, notif.title);
    final icon = _getIcon(notif.type, notif.eventType, notif.title);
    final categoryLabel = _getCategoryLabel(notif.type, notif.eventType, notif.title);

    final cardBg = notif.isRead
        ? (isDark ? AppColors.darkCard : AppColors.lightCard)
        : (isDark ? const Color(0xFF142036) : const Color(0xFFFFF9F3));

    final borderColor = notif.isRead
        ? (isDark ? AppColors.darkBorder : AppColors.lightBorder)
        : AppColors.primary.withValues(alpha: 0.55);

    return Material(
      color: cardBg,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: AppDimensions.roundedLarge,
        side: BorderSide(
          color: borderColor,
          width: notif.isRead ? 1.0 : 1.4,
        ),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: AppDimensions.roundedLarge,
        hoverColor: iconColor.withValues(alpha: 0.05),
        splashColor: iconColor.withValues(alpha: 0.08),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Employee Avatar + Category Icon badge
              Stack(
                clipBehavior: Clip.none,
                children: [
                  EmployeeAvatar(
                    initials: Employee.generateInitials(notif.cleanEmployeeName),
                    photoUrl: notif.profileImageUrl,
                    size: 44,
                    isCircle: true,
                  ),
                  Positioned(
                    bottom: -3,
                    right: -3,
                    child: Container(
                      width: 20,
                      height: 20,
                      decoration: BoxDecoration(
                        color: iconColor,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: isDark ? const Color(0xFF1E293B) : Colors.white,
                          width: 1.5,
                        ),
                      ),
                      child: Center(
                        child: Icon(icon, color: Colors.white, size: 11),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(width: 14),

              // Main Content
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Responsive Top row: Employee Name + ID + Category Badge + Time
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final isCompact = constraints.maxWidth < 450;

                        final metaChips = Wrap(
                          crossAxisAlignment: WrapCrossAlignment.center,
                          spacing: 6,
                          runSpacing: 4,
                          children: [
                            // Employee Name
                            Text(
                              notif.cleanEmployeeName,
                              style: AppTextStyles.body(
                                color: isDark
                                    ? AppColors.darkTextPrimary
                                    : AppColors.lightTextPrimary,
                                weight: FontWeight.w700,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            if (notif.employeeId != null && notif.employeeId!.isNotEmpty)
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                                decoration: BoxDecoration(
                                  color: isDark ? const Color(0xFF1F2B42) : const Color(0xFFF1F5F9),
                                  borderRadius: BorderRadius.circular(4),
                                  border: Border.all(
                                    color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                                  ),
                                ),
                                child: Text(
                                  notif.employeeId!,
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w600,
                                    color: isDark
                                        ? AppColors.darkTextSecondary
                                        : AppColors.lightTextSecondary,
                                  ),
                                ),
                              ),
                            // Event Category Badge
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                              decoration: BoxDecoration(
                                color: iconColor.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: iconColor.withValues(alpha: 0.28),
                                  width: 0.8,
                                ),
                              ),
                              child: Text(
                                categoryLabel,
                                style: TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w700,
                                  color: iconColor,
                                ),
                              ),
                            ),
                          ],
                        );

                        final timeWidget = Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              notif.formattedTime,
                              style: AppTextStyles.caption(
                                color: isDark
                                    ? AppColors.darkTextPrimary
                                    : AppColors.lightTextPrimary,
                                weight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(width: 4),
                            Text(
                              '(${notif.time})',
                              style: AppTextStyles.caption(
                                color: isDark
                                    ? AppColors.darkTextMuted
                                    : AppColors.lightTextMuted,
                              ).copyWith(fontSize: 10.5),
                            ),
                          ],
                        );

                        if (isCompact) {
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              metaChips,
                              const SizedBox(height: 3),
                              timeWidget,
                            ],
                          );
                        }

                        return Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(child: metaChips),
                            const SizedBox(width: 8),
                            timeWidget,
                          ],
                        );
                      },
                    ),

                    const SizedBox(height: 6),

                    // Event Title
                    Text(
                      notif.title,
                      style: AppTextStyles.bodyMedium(
                        color: isDark
                            ? AppColors.darkTextPrimary
                            : AppColors.lightTextPrimary,
                        weight: notif.isRead ? FontWeight.w600 : FontWeight.w700,
                      ),
                    ),            

                    const SizedBox(height: 4),

                    // Message Description
                    Text(
                      notif.description,
                      style: AppTextStyles.body(
                        color: isDark
                            ? AppColors.darkTextSecondary
                            : AppColors.lightTextSecondary,
                      ).copyWith(fontSize: 12.5),
                    ),
                    const SizedBox(height: 8),
                    // Bottom metadata tags & navigation hint
                    Wrap(
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 8,
                      runSpacing: 4,
                      children: [
                        if (!notif.isRead) ...[
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: AppColors.primary.withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(4),
                              border: Border.all(
                                color: AppColors.primary.withValues(alpha: 0.4),
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  width: 5,
                                  height: 5,
                                  decoration: const BoxDecoration(
                                    color: AppColors.primary,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                const SizedBox(width: 4),
                                const Text(
                                  'UNREAD',
                                  style: TextStyle(
                                    fontSize: 9.5,
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.primary,
                                    letterSpacing: 0.5,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.open_in_new_rounded,
                              size: 13,
                              color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              'Tap to view in Admin Panel',
                              style: AppTextStyles.caption(
                                color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              const SizedBox(width: 12),

              // Right Action Buttons (Toggle Read + Dismiss)
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    icon: Icon(
                      notif.isRead
                          ? Icons.mark_email_unread_outlined
                          : Icons.mark_email_read_outlined,
                      size: 18,
                    ),
                    tooltip: notif.isRead ? 'Mark as unread' : 'Mark as read',
                    color: notif.isRead
                        ? (isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted)
                        : AppColors.primary,
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                    onPressed: onToggleRead,
                  ),
                  const SizedBox(height: 6),
                  IconButton(
                    icon: const Icon(Icons.close_rounded, size: 18),
                    tooltip: 'Dismiss alert',
                    color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                    onPressed: onDelete,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
