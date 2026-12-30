import 'package:flutter/material.dart';
import 'package:get/get.dart' hide ScreenType;
import 'package:intl/intl.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_dimensions.dart';
import '../../../app/theme/app_text_styles.dart';
import '../../../core/responsive/screen_type.dart';
import '../../../models/app_notification.dart';
import '../../../models/employee.dart';
import '../../../widgets/common/action_button.dart';
import '../../../widgets/common/employee_avatar.dart';
import '../../../widgets/common/empty_state.dart';
import '../../../widgets/common/shimmer_loading.dart';
import '../controllers/notification_controller.dart';
import '../widgets/send_notification_dialog.dart';

class NotificationsScreen extends StatefulWidget {
  final NotificationController? controller;
  final ValueChanged<int>? onNavigateToSection;

  const NotificationsScreen({
    super.key,
    this.controller,
    this.onNavigateToSection,
  });

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  final TextEditingController _searchController = TextEditingController();

  NotificationController get _ctrl =>
      widget.controller ?? NotificationController.to;

  @override
  void initState() {
    super.initState();
    _searchController.text = _ctrl.searchQuery.value;
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _showSnack(BuildContext context, ({bool ok, String message}) res) {
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger == null) return;
    messenger.showSnackBar(
      SnackBar(
        backgroundColor: res.ok ? AppColors.primary : AppColors.error,
        content: Text(
          res.message,
          style: AppTextStyles.body(color: Colors.white),
        ),
      ),
    );
  }

  Future<void> _openSendDialog(BuildContext context) async {
    final ctrl = _ctrl;
    final res = await showDialog<({bool ok, String message})>(
      context: context,
      builder: (_) => SendNotificationDialog(
        onSend: ({
          required String title,
          required String message,
          required String category,
        }) =>
            ctrl.sendNotification(
          title: title,
          message: message,
          category: category,
        ),
      ),
    );
    if (res != null && context.mounted) {
      _showSnack(context, res);
    }
  }

  Future<void> _pickCustomDate(BuildContext context) async {
    final ctrl = _ctrl;
    final picked = await showDatePicker(
      context: context,
      initialDate: ctrl.selectedCustomDate.value ?? DateTime.now(),
      firstDate: DateTime(2023, 1, 1),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (picked != null) {
      ctrl.setSelectedCustomDate(picked);
    }
  }

  Future<void> _handleNotificationTap(
    BuildContext context,
    AppNotification notif,
  ) async {
    if (!notif.isRead) {
      final res = await _ctrl.markAsRead(notif.id);
      if (!res.ok && context.mounted) {
        _showSnack(context, res);
      }
    }
    widget.onNavigateToSection?.call(notif.targetNavIndex);
  }

  Future<void> _handleToggleRead(
    BuildContext context,
    AppNotification notif,
  ) async {
    final res = await _ctrl.toggleRead(notif.id);
    if (!res.ok && context.mounted) {
      _showSnack(context, res);
    }
  }

  Future<void> _handleMarkAllRead(BuildContext context) async {
    final res = await _ctrl.markAllAsRead();
    if (context.mounted) {
      _showSnack(context, res);
    }
  }

  void _showDeleteSingleConfirmation(
    BuildContext context,
    AppNotification notif,
  ) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    showDialog<void>(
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
            const Icon(
              Icons.delete_outline_rounded,
              color: AppColors.error,
              size: 22,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'Delete Notification',
                style: AppTextStyles.h2(
                  color: isDark
                      ? AppColors.darkTextPrimary
                      : AppColors.lightTextPrimary,
                ),
              ),
            ),
          ],
        ),
        content: Text(
          'Permanently delete "${notif.title}" for ${notif.cleanEmployeeName}? This cannot be undone.',
          style: AppTextStyles.body(
            color: isDark
                ? AppColors.darkTextSecondary
                : AppColors.lightTextSecondary,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          ActionButton(
            text: 'Delete',
            icon: Icons.delete_rounded,
            variant: ButtonVariant.danger,
            onPressed: () async {
              Navigator.of(ctx).pop();
              final res = await _ctrl.deleteNotification(notif.id);
              if (context.mounted) {
                _showSnack(context, res);
              }
            },
          ),
        ],
      ),
    );
  }

  void _showClearAllConfirmation(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: isDark ? AppColors.darkCard : AppColors.lightCard,
        shape: RoundedRectangleBorder(
          borderRadius: AppDimensions.roundedLarge,
          side: BorderSide(
            color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
          ),
        ),
        title: Text(
          'Clear All Notifications',
          style: AppTextStyles.h2(
            color: isDark
                ? AppColors.darkTextPrimary
                : AppColors.lightTextPrimary,
          ),
        ),
        content: Text(
          'Permanently delete all notifications from Firestore history? This cannot be undone.',
          style: AppTextStyles.body(
            color: isDark
                ? AppColors.darkTextSecondary
                : AppColors.lightTextSecondary,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          ActionButton(
            text: 'Clear All',
            icon: Icons.delete_forever_rounded,
            variant: ButtonVariant.danger,
            onPressed: () async {
              Navigator.of(ctx).pop();
              final res = await _ctrl.clearAllNotifications();
              if (context.mounted) {
                _showSnack(context, res);
              }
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
    final ctrl = _ctrl;

    return Obx(() {
      if (ctrl.isLoading.value && ctrl.allNotifications.isEmpty) {
        return const NotificationsSkeleton();
      }

      final error = ctrl.errorMessage.value;
      if (error != null && ctrl.allNotifications.isEmpty) {
        return Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.error_outline_rounded,
                  color: AppColors.error,
                  size: 48,
                ),
                const SizedBox(height: 14),
                Text(
                  'Error Loading Notifications',
                  style: AppTextStyles.h2(
                    color: isDark
                        ? AppColors.darkTextPrimary
                        : AppColors.lightTextPrimary,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  error,
                  textAlign: TextAlign.center,
                  style: AppTextStyles.body(
                    color: isDark
                        ? AppColors.darkTextSecondary
                        : AppColors.lightTextSecondary,
                  ),
                ),
                const SizedBox(height: 16),
                ActionButton(
                  text: 'Retry',
                  icon: Icons.refresh_rounded,
                  variant: ButtonVariant.primary,
                  onPressed: ctrl.refreshNotifications,
                ),
              ],
            ),
          ),
        );
      }

      final grouped = ctrl.groupedByDate;
      final groupKeys = grouped.keys.toList();
      final canLoadMore = ctrl.canLoadMore;

      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(
              isMobile ? 12 : 24,
              14,
              isMobile ? 12 : 24,
              10,
            ),
            child: _buildControls(context, isDark, isMobile),
          ),
          Expanded(
            child: RefreshIndicator(
              color: AppColors.primary,
              onRefresh: ctrl.refreshNotifications,
              child: grouped.isEmpty
                  ? ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.all(24),
                      children: [
                        EmptyState(
                          icon: Icons.notifications_none_outlined,
                          title: ctrl.allNotifications.isEmpty
                              ? 'No Notifications Yet'
                              : 'No Matching Notifications',
                          description: ctrl.allNotifications.isEmpty
                              ? 'Real-time employee activity alerts will appear here as team members check in, apply for leaves, and submit EOD reports.'
                              : 'No activities match your active date ("${ctrl.dateFilter.value}") or category ("${ctrl.filterType.value}") filter.',
                          actionText: ctrl.allNotifications.isEmpty
                              ? null
                              : 'Reset All Filters',
                          onAction: ctrl.allNotifications.isEmpty
                              ? null
                              : () {
                                  ctrl.resetFilters();
                                  _searchController.clear();
                                },
                        ),
                      ],
                    )
                  : ListView.builder(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: EdgeInsets.fromLTRB(
                        isMobile ? 12 : 24,
                        0,
                        isMobile ? 12 : 24,
                        24,
                      ),
                      itemCount: groupKeys.length + (canLoadMore ? 1 : 0),
                      itemBuilder: (context, idx) {
                        if (idx == groupKeys.length) {
                          return Center(
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              child: TextButton.icon(
                                onPressed: ctrl.loadMore,
                                icon: const Icon(
                                  Icons.expand_more_rounded,
                                  size: 20,
                                ),
                                label: const Text('Load More Notifications'),
                              ),
                            ),
                          );
                        }
                        final dateLabel = groupKeys[idx];
                        return _buildDateGroupSection(
                          context: context,
                          dateLabel: dateLabel,
                          items: grouped[dateLabel]!,
                          isDark: isDark,
                        );
                      },
                    ),
            ),
          ),
        ],
      );
    });
  }

  Widget _buildDateGroupSection({
    required BuildContext context,
    required String dateLabel,
    required List<AppNotification> items,
    required bool isDark,
  }) {
    final unreadInGroup = items.where((n) => !n.isRead).length;
    final canDelete = _ctrl.canDelete;

    Color accent;
    IconData icon;
    if (dateLabel == 'Today') {
      accent = AppColors.primary;
      icon = Icons.today_rounded;
    } else if (dateLabel == 'Yesterday') {
      accent = const Color(0xFF0EA5E9);
      icon = Icons.history_rounded;
    } else {
      accent = isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted;
      icon = Icons.calendar_month_rounded;
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          margin: const EdgeInsets.only(top: 12, bottom: 8),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: isDark ? AppColors.darkCard : const Color(0xFFF1F5F9),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
            ),
          ),
          child: Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 4,
            children: [
              Container(
                padding: const EdgeInsets.all(5),
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.15),
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, color: accent, size: 15),
              ),
              Text(
                dateLabel,
                style: AppTextStyles.body(
                  color: isDark
                      ? AppColors.darkTextPrimary
                      : AppColors.lightTextPrimary,
                  weight: FontWeight.w800,
                ).copyWith(fontSize: 13.5),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  '${items.length} ${items.length == 1 ? "activity" : "activities"}',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: accent,
                  ),
                ),
              ),
              if (unreadInGroup > 0)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                  decoration: BoxDecoration(
                    color: AppColors.primary.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: AppColors.primary.withValues(alpha: 0.3),
                    ),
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
          ),
        ),
        ...items.map(
          (item) => Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: _NotificationCard(
              key: ValueKey(item.id),
              notification: item,
              canDelete: canDelete,
              onTap: () => _handleNotificationTap(context, item),
              onToggleRead: () => _handleToggleRead(context, item),
              onDelete: () => _showDeleteSingleConfirmation(context, item),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildControls(BuildContext context, bool isDark, bool isMobile) {
    final ctrl = _ctrl;
    final customDate = ctrl.selectedCustomDate.value;

    final searchField = Container(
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
        onChanged: ctrl.setSearchQuery,
        style: AppTextStyles.body(
          color: isDark
              ? AppColors.darkTextPrimary
              : AppColors.lightTextPrimary,
        ).copyWith(fontSize: 13),
        decoration: InputDecoration(
          hintText: 'Search name, ID, title, or message...',
          hintStyle: AppTextStyles.caption(
            color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
          ),
          prefixIcon: Icon(
            Icons.search_rounded,
            size: 18,
            color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
          ),
          suffixIcon: ctrl.searchQuery.value.isNotEmpty
              ? IconButton(
                  icon: const Icon(Icons.clear_rounded, size: 16),
                  onPressed: () {
                    _searchController.clear();
                    ctrl.setSearchQuery('');
                  },
                )
              : null,
          border: InputBorder.none,
          isDense: true,
          contentPadding:
              const EdgeInsets.symmetric(vertical: 9, horizontal: 8),
        ),
      ),
    );

    final actionButtons = Wrap(
      spacing: 8,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        GestureDetector(
          onTap: () => ctrl.setOnlyUnread(!ctrl.onlyUnread.value),
          child: Container(
            height: 36,
            padding: const EdgeInsets.symmetric(horizontal: 10),
            decoration: BoxDecoration(
              color: ctrl.onlyUnread.value
                  ? AppColors.primary.withValues(alpha: 0.15)
                  : (isDark ? AppColors.darkCard : AppColors.lightCard),
              borderRadius: AppDimensions.roundedMedium,
              border: Border.all(
                color: ctrl.onlyUnread.value
                    ? AppColors.primary
                    : (isDark ? AppColors.darkBorder : AppColors.lightBorder),
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  ctrl.onlyUnread.value
                      ? Icons.check_circle_rounded
                      : Icons.radio_button_unchecked_rounded,
                  size: 15,
                  color: ctrl.onlyUnread.value
                      ? AppColors.primary
                      : (isDark
                          ? AppColors.darkTextMuted
                          : AppColors.lightTextMuted),
                ),
                const SizedBox(width: 5),
                Text(
                  'Unread',
                  style: AppTextStyles.caption(
                    color: isDark
                        ? AppColors.darkTextPrimary
                        : AppColors.lightTextPrimary,
                    weight: ctrl.onlyUnread.value
                        ? FontWeight.w700
                        : FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ),
        if (ctrl.unreadCount > 0)
          ActionButton(
            icon: Icons.done_all_rounded,
            text: isMobile ? 'Read all' : 'Mark all read',
            variant: ButtonVariant.secondary,
            onPressed:
                ctrl.isBulkBusy.value ? null : () => _handleMarkAllRead(context),
          ),
        if (ctrl.canDelete && ctrl.allNotifications.isNotEmpty)
          IconButton(
            tooltip: 'Clear all notifications',
            icon: const Icon(Icons.delete_sweep_outlined, size: 20),
            color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
            onPressed: ctrl.isBulkBusy.value
                ? null
                : () => _showClearAllConfirmation(context),
          ),
        ActionButton(
          icon: Icons.send_outlined,
          text: isMobile ? 'Alert' : 'Send Alert',
          variant: ButtonVariant.primary,
          onPressed: ctrl.canAccess ? () => _openSendDialog(context) : null,
        ),
      ],
    );

    final dateChips = SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          _buildFilterChip(
            label: 'All Dates',
            count: ctrl.validNotifications.length,
            isSelected: ctrl.dateFilter.value == 'All',
            isDark: isDark,
            onTap: () => ctrl.setDateFilter('All'),
          ),
          const SizedBox(width: 8),
          _buildFilterChip(
            label: 'Today',
            count: ctrl.todayCount,
            isSelected: ctrl.dateFilter.value == 'Today',
            isDark: isDark,
            highlightCount: ctrl.unreadTodayCount > 0,
            onTap: () => ctrl.setDateFilter('Today'),
          ),
          const SizedBox(width: 8),
          _buildFilterChip(
            label: 'Yesterday',
            count: ctrl.yesterdayCount,
            isSelected: ctrl.dateFilter.value == 'Yesterday',
            isDark: isDark,
            onTap: () => ctrl.setDateFilter('Yesterday'),
          ),
          const SizedBox(width: 8),
          _buildFilterChip(
            label: 'Previous',
            count: ctrl.previousDatesCount,
            isSelected: ctrl.dateFilter.value == 'Previous Dates',
            isDark: isDark,
            onTap: () => ctrl.setDateFilter('Previous Dates'),
          ),
          const SizedBox(width: 8),
          GestureDetector(
            onTap: () => _pickCustomDate(context),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
              decoration: BoxDecoration(
                color: ctrl.dateFilter.value == 'Custom'
                    ? AppColors.primary.withValues(alpha: 0.15)
                    : (isDark ? AppColors.darkCard : AppColors.lightCard),
                borderRadius: AppDimensions.roundedFull,
                border: Border.all(
                  color: ctrl.dateFilter.value == 'Custom'
                      ? AppColors.primary
                      : (isDark ? AppColors.darkBorder : AppColors.lightBorder),
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.calendar_today_rounded,
                    size: 13,
                    color: ctrl.dateFilter.value == 'Custom'
                        ? AppColors.primary
                        : (isDark
                            ? AppColors.darkTextSecondary
                            : AppColors.lightTextSecondary),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    customDate != null
                        ? DateFormat('dd MMM yyyy').format(customDate)
                        : 'Pick Date',
                    style: AppTextStyles.caption(
                      color: isDark
                          ? AppColors.darkTextPrimary
                          : AppColors.lightTextPrimary,
                      weight: ctrl.dateFilter.value == 'Custom'
                          ? FontWeight.w700
                          : FontWeight.w500,
                    ),
                  ),
                  if (customDate != null) ...[
                    const SizedBox(width: 4),
                    GestureDetector(
                      onTap: () {
                        ctrl.setSelectedCustomDate(null);
                        ctrl.setDateFilter('All');
                      },
                      child: const Icon(
                        Icons.close_rounded,
                        size: 14,
                        color: AppColors.error,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );

    final categoryChips = SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          _buildFilterChip(
            label: 'All',
            count: ctrl.filteredNotifications.length,
            isSelected: ctrl.filterType.value == 'All',
            isDark: isDark,
            onTap: () => ctrl.setFilterType('All'),
          ),
          const SizedBox(width: 8),
          _buildFilterChip(
            label: 'Unread',
            count: ctrl.unreadCount,
            isSelected: ctrl.filterType.value == 'Unread',
            isDark: isDark,
            highlightCount: true,
            onTap: () => ctrl.setFilterType('Unread'),
          ),
          const SizedBox(width: 8),
          _buildFilterChip(
            label: 'Attendance',
            count: ctrl.attendanceCount,
            isSelected: ctrl.filterType.value == 'attendance',
            isDark: isDark,
            onTap: () => ctrl.setFilterType('attendance'),
          ),
          const SizedBox(width: 8),
          _buildFilterChip(
            label: 'Login / Logout',
            count: ctrl.loginLogoutCount,
            isSelected: ctrl.filterType.value == 'login',
            isDark: isDark,
            onTap: () => ctrl.setFilterType('login'),
          ),
          const SizedBox(width: 8),
          _buildFilterChip(
            label: 'Leaves',
            count: ctrl.leaveCount,
            isSelected: ctrl.filterType.value == 'leave',
            isDark: isDark,
            onTap: () => ctrl.setFilterType('leave'),
          ),
          const SizedBox(width: 8),
          _buildFilterChip(
            label: 'EOD',
            count: ctrl.eodCount,
            isSelected: ctrl.filterType.value == 'eod',
            isDark: isDark,
            onTap: () => ctrl.setFilterType('eod'),
          ),
          const SizedBox(width: 8),
          _buildFilterChip(
            label: 'Tasks',
            count: ctrl.taskCount,
            isSelected: ctrl.filterType.value == 'task',
            isDark: isDark,
            onTap: () => ctrl.setFilterType('task'),
          ),
          const SizedBox(width: 8),
          _buildFilterChip(
            label: 'Profiles',
            count: ctrl.profileCount,
            isSelected: ctrl.filterType.value == 'profile',
            isDark: isDark,
            onTap: () => ctrl.setFilterType('profile'),
          ),
          const SizedBox(width: 8),
          _buildFilterChip(
            label: 'System',
            count: ctrl.systemCount,
            isSelected: ctrl.filterType.value == 'system',
            isDark: isDark,
            onTap: () => ctrl.setFilterType('system'),
          ),
        ],
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (isMobile) ...[
          searchField,
          const SizedBox(height: 8),
          actionButtons,
        ] else
          Row(
            children: [
              Expanded(child: searchField),
              const SizedBox(width: 10),
              actionButtons,
            ],
          ),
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
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: isSelected
              ? AppColors.primary
              : (isDark ? AppColors.darkCard : AppColors.lightCard),
          borderRadius: AppDimensions.roundedFull,
          border: Border.all(
            color: isSelected
                ? AppColors.primary
                : (isDark ? AppColors.darkBorder : AppColors.lightBorder),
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
                padding:
                    const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                decoration: BoxDecoration(
                  color: isSelected
                      ? Colors.white.withValues(alpha: 0.25)
                      : (highlightCount
                          ? AppColors.primary.withValues(alpha: 0.15)
                          : (isDark
                              ? AppColors.darkBackground
                              : const Color(0xFFE2E8F0))),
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
                            : (isDark
                                ? AppColors.darkTextSecondary
                                : AppColors.lightTextSecondary)),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _NotificationCard extends StatelessWidget {
  final AppNotification notification;
  final bool canDelete;
  final VoidCallback onTap;
  final VoidCallback onToggleRead;
  final VoidCallback onDelete;

  const _NotificationCard({
    super.key,
    required this.notification,
    required this.canDelete,
    required this.onTap,
    required this.onToggleRead,
    required this.onDelete,
  });

  static IconData _getIcon(String type, String eventType, String title) {
    final t = type.toLowerCase();
    final et = eventType.toLowerCase();
    final tl = title.toLowerCase();
    if (et.contains('check_in') || tl.contains('checked in')) {
      return Icons.login_rounded;
    } else if (et.contains('check_out') || tl.contains('checked out')) {
      return Icons.logout_rounded;
    } else if (et.contains('break_start') || tl.contains('on break')) {
      return Icons.coffee_rounded;
    } else if (et.contains('break_end') || tl.contains('resumed work')) {
      return Icons.play_arrow_rounded;
    } else if (et.contains('login') || tl.contains('logged in')) {
      return Icons.vpn_key_rounded;
    } else if (et.contains('logout') || tl.contains('logged out')) {
      return Icons.exit_to_app_rounded;
    } else if (t.contains('late_arrival') ||
        et.contains('late_arrival') ||
        tl.contains('late arrival')) {
      if (et.contains('approved') || tl.contains('approved')) {
        return Icons.check_circle_rounded;
      }
      if (et.contains('rejected') || tl.contains('rejected')) {
        return Icons.cancel_rounded;
      }
      return Icons.schedule_rounded;
    } else if (t.contains('leave') || et.contains('leave')) {
      if (et.contains('approved') || tl.contains('approved')) {
        return Icons.check_circle_rounded;
      }
      if (et.contains('rejected') || tl.contains('rejected')) {
        return Icons.cancel_rounded;
      }
      return Icons.event_note_rounded;
    } else if (t.contains('eod') || et.contains('eod')) {
      return Icons.assignment_turned_in_rounded;
    } else if (t.contains('task') || et.contains('task')) {
      return Icons.assignment_outlined;
    } else if (t.contains('chat') || t.contains('message')) {
      return Icons.chat_bubble_rounded;
    }
    return Icons.notifications_rounded;
  }

  static Color _getColor(String type, String eventType, String title) {
    final t = type.toLowerCase();
    final et = eventType.toLowerCase();
    final tl = title.toLowerCase();
    if (et.contains('check_in') ||
        tl.contains('checked in') ||
        et.contains('login')) {
      return AppColors.success;
    } else if (et.contains('check_out') || tl.contains('checked out')) {
      return AppColors.info;
    } else if (et.contains('break_start') || tl.contains('on break')) {
      return AppColors.warning;
    } else if (t.contains('late_arrival') ||
        et.contains('late_arrival') ||
        tl.contains('late arrival')) {
      if (et.contains('approved') || tl.contains('approved')) {
        return AppColors.success;
      }
      if (et.contains('rejected') || tl.contains('rejected')) {
        return AppColors.error;
      }
      return AppColors.warning;
    } else if (t.contains('leave') || et.contains('leave')) {
      if (et.contains('rejected') || tl.contains('rejected')) {
        return AppColors.error;
      }
      return AppColors.leave;
    }
    return AppColors.primary;
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final notif = notification;
    final accent = _getColor(notif.type, notif.eventType, notif.title);
    final icon = _getIcon(notif.type, notif.eventType, notif.title);

    final cardBg = notif.isRead
        ? (isDark ? AppColors.darkCard : AppColors.lightCard)
        : (isDark
            ? AppColors.primary.withValues(alpha: 0.08)
            : const Color(0xFFFFF9F3));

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
          width: notif.isRead ? 1.0 : 1.3,
        ),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: AppDimensions.roundedLarge,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Stack(
                clipBehavior: Clip.none,
                children: [
                  EmployeeAvatar(
                    initials: Employee.generateInitials(notif.cleanEmployeeName),
                    photoUrl: notif.profileImageUrl,
                    size: 42,
                    isCircle: true,
                  ),
                  Positioned(
                    bottom: -3,
                    right: -3,
                    child: Container(
                      width: 19,
                      height: 19,
                      decoration: BoxDecoration(
                        color: accent,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: isDark ? AppColors.darkCard : Colors.white,
                          width: 1.5,
                        ),
                      ),
                      child: Icon(icon, color: Colors.white, size: 10.5),
                    ),
                  ),
                ],
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 6,
                      runSpacing: 4,
                      children: [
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
                        if (notif.employeeId != null &&
                            notif.employeeId!.isNotEmpty)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 1.5,
                            ),
                            decoration: BoxDecoration(
                              color: isDark
                                  ? AppColors.darkBackground
                                  : const Color(0xFFF1F5F9),
                              borderRadius: BorderRadius.circular(4),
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
                        Text(
                          '${notif.formattedTime} (${notif.time})',
                          style: AppTextStyles.caption(
                            color: isDark
                                ? AppColors.darkTextMuted
                                : AppColors.lightTextMuted,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 5),
                    Text(
                      notif.title,
                      style: AppTextStyles.bodyMedium(
                        color: isDark
                            ? AppColors.darkTextPrimary
                            : AppColors.lightTextPrimary,
                        weight:
                            notif.isRead ? FontWeight.w600 : FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      notif.description,
                      style: AppTextStyles.bodySmall(
                        color: isDark
                            ? AppColors.darkTextSecondary
                            : AppColors.lightTextSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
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
                        ? (isDark
                            ? AppColors.darkTextMuted
                            : AppColors.lightTextMuted)
                        : AppColors.primary,
                    padding: EdgeInsets.zero,
                    constraints:
                        const BoxConstraints(minWidth: 28, minHeight: 28),
                    onPressed: onToggleRead,
                  ),
                  if (canDelete) ...[
                    const SizedBox(height: 4),
                    IconButton(
                      icon: const Icon(Icons.close_rounded, size: 18),
                      tooltip: 'Delete notification',
                      color: isDark
                          ? AppColors.darkTextMuted
                          : AppColors.lightTextMuted,
                      padding: EdgeInsets.zero,
                      constraints:
                          const BoxConstraints(minWidth: 28, minHeight: 28),
                      onPressed: onDelete,
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
