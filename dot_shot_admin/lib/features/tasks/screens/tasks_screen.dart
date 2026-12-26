import 'package:flutter/material.dart';
import 'package:get/get.dart' hide ScreenType;
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_dimensions.dart';
import '../../../app/theme/app_text_styles.dart';
import '../../../core/responsive/screen_type.dart';
import '../../../models/task_item.dart';
import '../../../widgets/common/action_button.dart';
import '../../../widgets/common/employee_avatar.dart';
import '../../../widgets/common/empty_state.dart';
import '../../../widgets/common/search_input.dart';
import '../../../widgets/common/shimmer_loading.dart';
import '../../../widgets/common/status_badge.dart';
import '../controllers/task_controller.dart';
import '../widgets/add_task_dialog.dart';

class TasksScreen extends StatelessWidget {
  final TaskController? controller;

  const TasksScreen({
    super.key,
    this.controller,
  });

  TaskController get _ctrl => controller ?? TaskController.to;

  void _showSnackBar(
    BuildContext context, {
    required String message,
    required bool isError,
  }) {
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger == null) return;
    messenger.showSnackBar(
      SnackBar(
        backgroundColor: isError ? AppColors.error : AppColors.primary,
        content: Text(
          message,
          style: AppTextStyles.body(color: Colors.white),
        ),
      ),
    );
  }

  Future<void> _openAddTaskDialog(BuildContext context) async {
    final ctrl = _ctrl;
    final result = await showDialog<({bool ok, String message})>(
      context: context,
      builder: (_) => AddTaskDialog(
        employees: ctrl.employees.toList(),
        onTaskSaved: ctrl.addTask,
      ),
    );
    if (result != null && context.mounted) {
      _showSnackBar(context, message: result.message, isError: !result.ok);
    }
  }

  Future<void> _openEditTaskDialog(BuildContext context, TaskItem task) async {
    final ctrl = _ctrl;
    final result = await showDialog<({bool ok, String message})>(
      context: context,
      builder: (_) => AddTaskDialog(
        taskToEdit: task,
        employees: ctrl.employees.toList(),
        onTaskSaved: ctrl.updateTask,
      ),
    );
    if (result != null && context.mounted) {
      _showSnackBar(context, message: result.message, isError: !result.ok);
    }
  }

  Future<void> _handleToggle(BuildContext context, TaskItem task) async {
    final res = await _ctrl.toggleTaskCompletion(task);
    if (context.mounted) {
      _showSnackBar(context, message: res.message, isError: !res.ok);
    }
  }

  Future<void> _handleStatusChange(
    BuildContext context,
    TaskItem task,
    String newStatus,
  ) async {
    final res = await _ctrl.updateTaskStatus(task, newStatus);
    if (context.mounted) {
      _showSnackBar(context, message: res.message, isError: !res.ok);
    }
  }

  void _confirmDeleteTask(BuildContext context, TaskItem task) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    showDialog<void>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        backgroundColor: isDark ? AppColors.darkCard : AppColors.lightCard,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: AppColors.error.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Icon(
                Icons.delete_outline_rounded,
                color: AppColors.error,
                size: 20,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                'Delete Task',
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
          'Are you sure you want to permanently delete "${task.title}"? This cannot be undone.',
          style: AppTextStyles.body(
            color: isDark
                ? AppColors.darkTextSecondary
                : AppColors.lightTextSecondary,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogCtx),
            child: Text(
              'Cancel',
              style: AppTextStyles.body(color: AppColors.darkTextMuted),
            ),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.error,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            onPressed: () async {
              Navigator.pop(dialogCtx);
              final res = await _ctrl.deleteTask(task);
              if (context.mounted) {
                _showSnackBar(
                  context,
                  message: res.message,
                  isError: !res.ok,
                );
              }
            },
            child: const Text(
              'Delete',
              style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }

  void _showTaskDetails(BuildContext context, TaskItem task) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final screenWidth = MediaQuery.sizeOf(context).width;
    final canManage = _ctrl.canManageTasks;

    showDialog<void>(
      context: context,
      builder: (dialogCtx) => Dialog(
        backgroundColor: isDark ? AppColors.darkCard : AppColors.lightCard,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        insetPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 20),
        child: Container(
          width: (screenWidth - 28).clamp(0.0, 480.0),
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(dialogCtx).height * 0.85,
          ),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Text(
                        task.title,
                        style: AppTextStyles.h2(
                          color: isDark
                              ? AppColors.darkTextPrimary
                              : AppColors.lightTextPrimary,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    IconButton(
                      icon: const Icon(Icons.close),
                      splashRadius: 20,
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(
                        minWidth: 30,
                        minHeight: 30,
                      ),
                      onPressed: () => Navigator.pop(dialogCtx),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    StatusBadge.fromStatus(task.status),
                    if (task.isOverdue)
                      const StatusBadge(
                        label: 'Overdue',
                        color: AppColors.error,
                        style: BadgeStyle.pill,
                      ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.primary.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        'Priority: ${task.priority}',
                        style: AppTextStyles.caption(
                          color: AppColors.primary,
                          weight: FontWeight.w600,
                        ),
                      ),
                    ),
                    if (task.project.isNotEmpty)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: (isDark ? Colors.white : Colors.black)
                              .withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          task.project,
                          style: AppTextStyles.caption(
                            color: isDark
                                ? AppColors.darkTextSecondary
                                : AppColors.lightTextSecondary,
                            weight: FontWeight.w600,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 14),
                if (task.description.isNotEmpty) ...[
                  Text(
                    'Description / Action Items:',
                    style: AppTextStyles.caption(
                      color: isDark
                          ? AppColors.darkTextMuted
                          : AppColors.lightTextMuted,
                      weight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    task.description,
                    style: AppTextStyles.body(
                      color: isDark
                          ? AppColors.darkTextPrimary
                          : AppColors.lightTextPrimary,
                    ),
                  ),
                  const SizedBox(height: 14),
                ],
                Text(
                  'Assigned Member:',
                  style: AppTextStyles.caption(
                    color: isDark
                        ? AppColors.darkTextMuted
                        : AppColors.lightTextMuted,
                    weight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    EmployeeAvatar(
                      initials: task.initials,
                      photoUrl: task.photoUrl,
                      size: 26,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        task.assignedEmployeeName,
                        style: AppTextStyles.body(
                          color: isDark
                              ? AppColors.darkTextPrimary
                              : AppColors.lightTextPrimary,
                          weight: FontWeight.w600,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Icon(
                      Icons.schedule_rounded,
                      size: 14,
                      color: task.isOverdue
                          ? AppColors.error
                          : (isDark
                              ? AppColors.darkTextMuted
                              : AppColors.lightTextMuted),
                    ),
                    const SizedBox(width: 5),
                    Expanded(
                      child: Text(
                        'Due Date: ${task.dueDate}',
                        style: AppTextStyles.caption(
                          color: task.isOverdue
                              ? AppColors.error
                              : (isDark
                                  ? AppColors.darkTextSecondary
                                  : AppColors.lightTextSecondary),
                          weight:
                              task.isOverdue ? FontWeight.w600 : FontWeight.w500,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                Wrap(
                  alignment: WrapAlignment.end,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    if (canManage) ...[
                      TextButton.icon(
                        onPressed: () {
                          Navigator.pop(dialogCtx);
                          _confirmDeleteTask(context, task);
                        },
                        icon: const Icon(Icons.delete_outline_rounded, size: 16),
                        style: TextButton.styleFrom(
                          foregroundColor: AppColors.error,
                        ),
                        label: const Text('Delete'),
                      ),
                      OutlinedButton.icon(
                        onPressed: () {
                          Navigator.pop(dialogCtx);
                          _openEditTaskDialog(context, task);
                        },
                        icon: const Icon(Icons.edit_outlined, size: 16),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppColors.primary,
                          side: const BorderSide(color: AppColors.primary),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                        label: const Text('Edit Task'),
                      ),
                    ],
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      onPressed: () => Navigator.pop(dialogCtx),
                      child: const Text(
                        'Close',
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final screenType = ResponsiveBreakpoints.getScreenType(context);
    final isMobile = screenType == ScreenType.mobile;
    final isDesktop = screenType == ScreenType.desktop;
    final ctrl = _ctrl;

    return Obx(() {
      if (ctrl.isLoading.value && ctrl.allTasks.isEmpty) {
        return const TasksSkeleton();
      }

      final tasks = ctrl.filteredTasks;
      final error = ctrl.errorMessage.value;
      final canManage = ctrl.canManageTasks;
      final busySnapshot = ctrl.busyIds.toSet();

      return RefreshIndicator(
        color: AppColors.primary,
        onRefresh: ctrl.refreshTasks,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: EdgeInsets.symmetric(
            horizontal: isMobile ? 12 : 24,
            vertical: isMobile ? 12 : 16,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (error != null) ...[
                _ErrorBanner(
                  message: error,
                  onRetry: ctrl.refreshTasks,
                ),
                const SizedBox(height: 12),
              ],
              _buildFilterBar(context, isDark, isMobile, canManage),
              SizedBox(height: isMobile ? 12 : 16),
              if (tasks.isEmpty)
                EmptyState(
                  icon: Icons.check_circle_outline,
                  title: 'No Tasks Found',
                  description:
                      'No tasks match your current search and filter settings.',
                  actionText: 'Clear Filters',
                  onAction: ctrl.resetFilters,
                )
              else if (isDesktop)
                Column(
                  children: [
                    for (int i = 0; i < tasks.length; i += 2) ...[
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: _TaskCard(
                              task: tasks[i],
                              canManage: canManage,
                              isBusy: busySnapshot.contains(tasks[i].id),
                              onToggle: () => _handleToggle(context, tasks[i]),
                              onStatusChange: (status) =>
                                  _handleStatusChange(context, tasks[i], status),
                              onDelete: () =>
                                  _confirmDeleteTask(context, tasks[i]),
                              onEdit: () =>
                                  _openEditTaskDialog(context, tasks[i]),
                              onTap: () => _showTaskDetails(context, tasks[i]),
                            ),
                          ),
                          const SizedBox(width: 12),
                          if (i + 1 < tasks.length)
                            Expanded(
                              child: _TaskCard(
                                task: tasks[i + 1],
                                canManage: canManage,
                                isBusy: busySnapshot.contains(tasks[i + 1].id),
                                onToggle: () =>
                                    _handleToggle(context, tasks[i + 1]),
                                onStatusChange: (status) => _handleStatusChange(
                                  context,
                                  tasks[i + 1],
                                  status,
                                ),
                                onDelete: () =>
                                    _confirmDeleteTask(context, tasks[i + 1]),
                                onEdit: () =>
                                    _openEditTaskDialog(context, tasks[i + 1]),
                                onTap: () =>
                                    _showTaskDetails(context, tasks[i + 1]),
                              ),
                            )
                          else
                            const Spacer(),
                        ],
                      ),
                      if (i + 2 < tasks.length) const SizedBox(height: 12),
                    ],
                  ],
                )
              else
                ListView.separated(
                  shrinkWrap: true,
                  padding: EdgeInsets.zero,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: tasks.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 12),
                  itemBuilder: (context, index) {
                    final t = tasks[index];
                    return _TaskCard(
                      task: t,
                      canManage: canManage,
                      isBusy: busySnapshot.contains(t.id),
                      onToggle: () => _handleToggle(context, t),
                      onStatusChange: (status) =>
                          _handleStatusChange(context, t, status),
                      onDelete: () => _confirmDeleteTask(context, t),
                      onEdit: () => _openEditTaskDialog(context, t),
                      onTap: () => _showTaskDetails(context, t),
                    );
                  },
                ),
              const SizedBox(height: 24),
            ],
          ),
        ),
      );
    });
  }

  Widget _buildFilterBar(
    BuildContext context,
    bool isDark,
    bool isMobile,
    bool canManage,
  ) {
    final ctrl = _ctrl;

    final searchField = SearchInput(
      hintText: 'Search tasks or assigned member...',
      initialValue: ctrl.searchQuery.value,
      onChanged: ctrl.setSearchQuery,
    );

    Widget buildDropdown({
      required String value,
      required List<DropdownMenuItem<String>> items,
      required ValueChanged<String> onChanged,
      double? width,
    }) {
      return SizedBox(
        width: width,
        height: 40,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(
            color: isDark ? AppColors.darkCard : AppColors.lightCard,
            borderRadius: AppDimensions.roundedMedium,
            border: Border.all(
              color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
              width: 1,
            ),
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              value: value,
              isExpanded: true,
              icon: Icon(
                Icons.keyboard_arrow_down,
                size: 18,
                color: isDark
                    ? AppColors.darkTextSecondary
                    : AppColors.lightTextSecondary,
              ),
              dropdownColor: isDark ? AppColors.darkCard : AppColors.lightCard,
              style: AppTextStyles.bodySmall(
                color: isDark
                    ? AppColors.darkTextPrimary
                    : AppColors.lightTextPrimary,
              ),
              items: items,
              onChanged: (val) {
                if (val != null) onChanged(val);
              },
            ),
          ),
        ),
      );
    }

    final statusDropdown = buildDropdown(
      value: ctrl.statusFilter.value,
      width: isMobile ? null : 140,
      items: const [
        DropdownMenuItem(value: 'All', child: Text('All Statuses')),
        DropdownMenuItem(value: 'Pending', child: Text('Pending')),
        DropdownMenuItem(value: 'In Progress', child: Text('In Progress')),
        DropdownMenuItem(value: 'Completed', child: Text('Completed')),
      ],
      onChanged: ctrl.setStatusFilter,
    );

    final priorityDropdown = buildDropdown(
      value: ctrl.priorityFilter.value,
      width: isMobile ? null : 130,
      items: const [
        DropdownMenuItem(value: 'All', child: Text('All Priorities')),
        DropdownMenuItem(value: 'Urgent', child: Text('Urgent')),
        DropdownMenuItem(value: 'High', child: Text('High')),
        DropdownMenuItem(value: 'Medium', child: Text('Medium')),
        DropdownMenuItem(value: 'Low', child: Text('Low')),
      ],
      onChanged: ctrl.setPriorityFilter,
    );

    final sortDropdown = buildDropdown(
      value: ctrl.sortBy.value,
      width: isMobile ? null : 120,
      items: const [
        DropdownMenuItem(value: 'Newest', child: Text('Newest')),
        DropdownMenuItem(value: 'Priority', child: Text('Priority')),
        DropdownMenuItem(value: 'Due Date', child: Text('Due Date')),
        DropdownMenuItem(value: 'Title', child: Text('Title')),
      ],
      onChanged: ctrl.setSortBy,
    );

    final addBtn = canManage
        ? ActionButton(
            icon: Icons.add,
            text: isMobile ? 'Add' : 'Add Task',
            onPressed: () => _openAddTaskDialog(context),
          )
        : null;

    if (isMobile) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          searchField,
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(child: statusDropdown),
              const SizedBox(width: 8),
              Expanded(child: priorityDropdown),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(child: sortDropdown),
              if (addBtn != null) ...[
                const SizedBox(width: 8),
                addBtn,
              ],
            ],
          ),
        ],
      );
    }

    return Row(
      children: [
        Expanded(child: searchField),
        const SizedBox(width: 10),
        statusDropdown,
        const SizedBox(width: 10),
        priorityDropdown,
        const SizedBox(width: 10),
        sortDropdown,
        if (addBtn != null) ...[
          const SizedBox(width: 10),
          addBtn,
        ],
      ],
    );
  }
}

class _ErrorBanner extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;

  const _ErrorBanner({
    required this.message,
    required this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.error.withValues(alpha: 0.12),
        borderRadius: AppDimensions.roundedMedium,
        border: Border.all(color: AppColors.error.withValues(alpha: 0.4)),
      ),
      child: Row(
        children: [
          const Icon(Icons.error_outline_rounded, color: AppColors.error, size: 18),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: AppTextStyles.bodySmall(
                color: AppColors.error,
                weight: FontWeight.w600,
              ),
            ),
          ),
          TextButton(
            onPressed: onRetry,
            child: const Text(
              'Retry',
              style: TextStyle(
                color: AppColors.primary,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TaskCard extends StatefulWidget {
  final TaskItem task;
  final bool canManage;
  final bool isBusy;
  final VoidCallback onToggle;
  final ValueChanged<String> onStatusChange;
  final VoidCallback onDelete;
  final VoidCallback onEdit;
  final VoidCallback onTap;

  const _TaskCard({
    required this.task,
    required this.canManage,
    required this.isBusy,
    required this.onToggle,
    required this.onStatusChange,
    required this.onDelete,
    required this.onEdit,
    required this.onTap,
  });

  @override
  State<_TaskCard> createState() => _TaskCardState();
}

class _TaskCardState extends State<_TaskCard> {
  bool _isHovered = false;

  Color _getPriorityColor(String priority) {
    switch (priority.toLowerCase()) {
      case 'high':
      case 'urgent':
        return AppColors.error;
      case 'medium':
        return AppColors.warning;
      case 'low':
        return AppColors.success;
      default:
        return AppColors.primary;
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isMobile = ResponsiveBreakpoints.isMobile(context);
    final task = widget.task;
    final priorityColor = _getPriorityColor(task.priority);

    final cardBg = isDark
        ? AppColors.darkCard
        : (_isHovered ? Colors.white : const Color(0xFFFAFCFF));
    final borderColor = _isHovered
        ? AppColors.primary.withValues(alpha: 0.5)
        : (isDark ? AppColors.darkBorder : AppColors.lightBorder);

    return MouseRegion(
      onEnter: (_) => setState(() => _isHovered = true),
      onExit: (_) => setState(() => _isHovered = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        decoration: BoxDecoration(
          color: cardBg,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: borderColor, width: 1),
        ),
        child: Material(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(14),
          child: InkWell(
            onTap: widget.onTap,
            borderRadius: BorderRadius.circular(14),
            child: Padding(
              padding: EdgeInsets.all(isMobile ? 12 : 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      GestureDetector(
                        onTap: (widget.canManage && !widget.isBusy)
                            ? widget.onToggle
                            : null,
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 160),
                          width: 22,
                          height: 22,
                          margin: const EdgeInsets.only(top: 1, right: 10),
                          decoration: BoxDecoration(
                            color: task.isCompleted
                                ? AppColors.primary
                                : (isDark
                                    ? AppColors.darkBackground
                                    : const Color(0xFFF1F5F9)),
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(
                              color: task.isCompleted
                                  ? AppColors.primary
                                  : (isDark
                                      ? AppColors.darkBorder
                                      : const Color(0xFFCBD5E1)),
                              width: 1.5,
                            ),
                          ),
                          alignment: Alignment.center,
                          child: widget.isBusy
                              ? const SizedBox(
                                  width: 12,
                                  height: 12,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 1.8,
                                    color: AppColors.primary,
                                  ),
                                )
                              : (task.isCompleted
                                  ? const Icon(
                                      Icons.check_rounded,
                                      size: 14,
                                      color: Colors.white,
                                    )
                                  : null),
                        ),
                      ),
                      Expanded(
                        child: Text(
                          task.title,
                          style: AppTextStyles.bodyMedium(
                            color: isDark
                                ? (task.isCompleted
                                    ? AppColors.darkTextMuted
                                    : AppColors.darkTextPrimary)
                                : (task.isCompleted
                                    ? AppColors.lightTextMuted
                                    : AppColors.lightTextPrimary),
                            weight: FontWeight.w600,
                          ).copyWith(
                            decoration: task.isCompleted
                                ? TextDecoration.lineThrough
                                : null,
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 8),
                      StatusBadge.fromStatus(task.status),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      if (task.project.isNotEmpty)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: isDark
                                ? AppColors.darkBackground
                                : const Color(0xFFEEF2F6),
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(
                              color: isDark
                                  ? AppColors.darkBorder
                                  : AppColors.lightBorder,
                              width: 0.8,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.folder_outlined,
                                size: 12,
                                color: isDark
                                    ? AppColors.darkTextMuted
                                    : AppColors.lightTextMuted,
                              ),
                              const SizedBox(width: 4),
                              ConstrainedBox(
                                constraints: const BoxConstraints(maxWidth: 140),
                                child: Text(
                                  task.project,
                                  style: AppTextStyles.caption(
                                    color: isDark
                                        ? AppColors.darkTextSecondary
                                        : AppColors.lightTextSecondary,
                                    weight: FontWeight.w500,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                        ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: priorityColor.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(
                            color: priorityColor.withValues(alpha: 0.3),
                            width: 0.8,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 6,
                              height: 6,
                              decoration: BoxDecoration(
                                color: priorityColor,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 5),
                            Text(
                              task.priority,
                              style: AppTextStyles.caption(
                                color: priorityColor,
                                weight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (task.isOverdue)
                        const StatusBadge(
                          label: 'Overdue',
                          color: AppColors.error,
                          style: BadgeStyle.pill,
                        ),
                    ],
                  ),
                  if (task.description.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text(
                      task.description,
                      style: AppTextStyles.caption(
                        color: isDark
                            ? AppColors.darkTextMuted
                            : AppColors.lightTextMuted,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    child: Container(
                      height: 1,
                      color:
                          isDark ? AppColors.darkBorder : const Color(0xFFF1F5F9),
                    ),
                  ),
                  Row(
                    children: [
                      Expanded(
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            EmployeeAvatar(
                              initials: task.initials,
                              photoUrl: task.photoUrl,
                              size: 24,
                            ),
                            const SizedBox(width: 6),
                            Flexible(
                              child: Text(
                                task.assignedEmployeeName,
                                style: AppTextStyles.caption(
                                  color: isDark
                                      ? AppColors.darkTextPrimary
                                      : AppColors.lightTextPrimary,
                                  weight: FontWeight.w600,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: task.isOverdue
                                ? AppColors.error.withValues(alpha: 0.1)
                                : (isDark
                                    ? AppColors.darkBackground
                                    : const Color(0xFFF8FAFC)),
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(
                              color: task.isOverdue
                                  ? AppColors.error.withValues(alpha: 0.35)
                                  : (isDark
                                      ? AppColors.darkBorder
                                      : AppColors.lightBorder),
                              width: 0.8,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.schedule_rounded,
                                size: 12,
                                color: task.isOverdue
                                    ? AppColors.error
                                    : (isDark
                                        ? AppColors.darkTextMuted
                                        : AppColors.lightTextMuted),
                              ),
                              const SizedBox(width: 3),
                              Flexible(
                                child: Text(
                                  task.dueDate,
                                  style: AppTextStyles.caption(
                                    color: task.isOverdue
                                        ? AppColors.error
                                        : (isDark
                                            ? AppColors.darkTextSecondary
                                            : AppColors.lightTextSecondary),
                                    weight: FontWeight.w500,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      if (widget.canManage) ...[
                        const SizedBox(width: 4),
                        _ActionIcon(
                          tooltip: 'Edit Task',
                          icon: Icons.edit_outlined,
                          color: AppColors.primary,
                          onTap: widget.isBusy ? null : widget.onEdit,
                        ),
                        _ActionIcon(
                          tooltip: 'Delete Task',
                          icon: Icons.delete_outline_rounded,
                          color: AppColors.error,
                          onTap: widget.isBusy ? null : widget.onDelete,
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ActionIcon extends StatelessWidget {
  final String tooltip;
  final IconData icon;
  final Color color;
  final VoidCallback? onTap;

  const _ActionIcon({
    required this.tooltip,
    required this.icon,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(6),
        child: Padding(
          padding: const EdgeInsets.all(5),
          child: Icon(
            icon,
            size: 16,
            color: onTap == null ? color.withValues(alpha: 0.35) : color,
          ),
        ),
      ),
    );
  }
}
