import 'package:flutter/material.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_dimensions.dart';
import '../../../app/theme/app_text_styles.dart';
import '../../../core/responsive/screen_type.dart';
import '../../../models/task_item.dart';
import '../../../repositories/employee_repository.dart';
import '../../../repositories/task_repository.dart';
import '../../../widgets/common/action_button.dart';
import '../../../widgets/common/employee_avatar.dart';
import '../../../widgets/common/empty_state.dart';
import '../../../widgets/common/search_input.dart';
import '../../../widgets/common/shimmer_loading.dart';
import '../../../widgets/common/status_badge.dart';
import '../widgets/add_task_dialog.dart';

class TasksScreen extends StatefulWidget {
  final TaskRepository taskRepo;
  final EmployeeRepository employeeRepo;

  const TasksScreen({
    super.key,
    required this.taskRepo,
    required this.employeeRepo,
  });

  @override
  State<TasksScreen> createState() => _TasksScreenState();
}

class _TasksScreenState extends State<TasksScreen> {
  void _openAddTaskDialog() {
    showDialog(
      context: context,
      builder: (context) => AddTaskDialog(
        employees: widget.employeeRepo.employees,
        onTaskAdded: (newTask) async {
          try {
            await widget.taskRepo.addTask(newTask);
          } catch (e) {
            debugPrint('Error adding task: $e');
          }
        },
      ),
    );
  }

  void _openEditTaskDialog(TaskItem task) {
    showDialog(
      context: context,
      builder: (context) => AddTaskDialog(
        taskToEdit: task,
        employees: widget.employeeRepo.employees,
        onTaskAdded: (updatedTask) async {
          try {
            await widget.taskRepo.updateTask(updatedTask);
          } catch (e) {
            debugPrint('Error updating task: $e');
          }
        },
      ),
    );
  }

  void _confirmDeleteTask(TaskItem task) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: isDark ? AppColors.darkCard : AppColors.lightCard,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            Container(
              padding:  EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: AppColors.error.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(8),
              ),
              child:  Icon(Icons.delete_outline_rounded, color: AppColors.error, size: 20),
            ),
            const SizedBox(width: 12),
            Text(
              'Delete Task',
              style: AppTextStyles.h2(
                color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
              ),
            ),
          ],
        ),
        content: Text(
          'Are you sure you want to permanently delete "${task.title}"? This cannot be undone.',
          style: AppTextStyles.body(
            color: isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('Cancel', style: AppTextStyles.body(color: AppColors.darkTextMuted)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.error,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
            onPressed: () async {
              Navigator.pop(context);
              try {
                await widget.taskRepo.deleteTask(task.id);
              } catch (e) {
                debugPrint('Error deleting task: $e');
              }
            },
            child: const Text('Delete', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
          ),
        ],
      ),
    );
  }

  void _showTaskDetails(TaskItem task) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final screenWidth = MediaQuery.sizeOf(context).width;
    showDialog(
      context: context,
      builder: (context) => Dialog(
        backgroundColor: isDark ? AppColors.darkCard : AppColors.lightCard,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        insetPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 20),
        child: Container(
          width: (screenWidth - 28).clamp(0.0, 480.0),
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * 0.85,
          ),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final dialogWidth = constraints.maxWidth;
              final isVeryNarrow = dialogWidth < 330;
              final isCompact = dialogWidth < 430;

              return SingleChildScrollView(
                padding: EdgeInsets.all(isVeryNarrow ? 14 : (isCompact ? 16 : 22)),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Header: Title and Close Button
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Text(
                            task.title,
                            style: AppTextStyles.h2(
                              color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
                            ).copyWith(
                              fontSize: isVeryNarrow ? 16 : (isCompact ? 18 : 20),
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        IconButton(
                          icon: const Icon(Icons.close),
                          splashRadius: 20,
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(minWidth: 30, minHeight: 30),
                          onPressed: () => Navigator.pop(context),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    // Badges Wrap (Status, Priority, Project)
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        StatusBadge.fromStatus(task.status),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: AppColors.primary.withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            'Priority: ${task.priority}',
                            style: AppTextStyles.caption(color: AppColors.primary, weight: FontWeight.w600),
                          ),
                        ),
                        if (task.project.isNotEmpty)
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: (isDark ? Colors.white : Colors.black).withValues(alpha: 0.08),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.folder_outlined,
                                  size: 13,
                                  color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
                                ),
                                const SizedBox(width: 4),
                                ConstrainedBox(
                                  constraints: BoxConstraints(
                                    maxWidth: (dialogWidth - 90).clamp(60.0, 240.0),
                                  ),
                                  child: Text(
                                    task.project,
                                    style: AppTextStyles.caption(
                                      color: isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary,
                                      weight: FontWeight.w600,
                                    ),
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 14),

                    // Description
                    if (task.description.isNotEmpty) ...[
                      Text(
                        'Description / Action Items:',
                        style: AppTextStyles.caption(
                          color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
                          weight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        task.description,
                        style: AppTextStyles.body(
                          color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
                        ),
                      ),
                      const SizedBox(height: 14),
                    ],

                    // Assigned Member
                    Text(
                      'Assigned Member:',
                      style: AppTextStyles.caption(
                        color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
                        weight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        EmployeeAvatar(initials: task.initials, photoUrl: task.photoUrl, size: 26),
                        SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            task.assignedEmployeeName,
                            style: AppTextStyles.body(
                              color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
                              weight: FontWeight.w600,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),

                    // Due Date
                    Row(
                      children: [
                        Icon(
                          Icons.schedule_rounded,
                          size: 14,
                          color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
                        ),
                        const SizedBox(width: 5),
                        Expanded(
                          child: Text(
                            'Due Date: ${task.dueDate}',
                            style: AppTextStyles.caption(
                              color: isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),
                    if (isVeryNarrow)
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          OutlinedButton.icon(
                            onPressed: () {
                              Navigator.pop(context);
                              _openEditTaskDialog(task);
                            },
                            icon: const Icon(Icons.edit_outlined, size: 15),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: AppColors.primary,
                              side: const BorderSide(color: AppColors.primary),
                              padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 8),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                            ),
                            label: const Text('Edit Task'),
                          ),
                          const SizedBox(height: 6),
                          ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.primary,
                              padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 8),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                            ),
                            onPressed: () => Navigator.pop(context),
                            child: const Text('Close', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
                          ),
                          const SizedBox(height: 4),
                          TextButton.icon(
                            onPressed: () {
                              Navigator.pop(context);
                              _confirmDeleteTask(task);
                            },
                            icon: const Icon(Icons.delete_outline_rounded, size: 15),
                            style: TextButton.styleFrom(
                              foregroundColor: AppColors.error,
                              padding: const EdgeInsets.symmetric(vertical: 6),
                            ),
                            label: const Text('Delete Task'),
                          ),
                        ],
                      )
                    else if (isCompact)
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: OutlinedButton.icon(
                                  onPressed: () {
                                    Navigator.pop(context);
                                    _openEditTaskDialog(task);
                                  },
                                  icon: const Icon(Icons.edit_outlined, size: 16),
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: AppColors.primary,
                                    side: const BorderSide(color: AppColors.primary),
                                    padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                  ),
                                  label: const Text(
                                    'Edit Task',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: ElevatedButton(
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: AppColors.primary,
                                    padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                  ),
                                  onPressed: () => Navigator.pop(context),
                                  child: const Text(
                                    'Close',
                                    style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          TextButton.icon(
                            onPressed: () {
                              Navigator.pop(context);
                              _confirmDeleteTask(task);
                            },
                            icon: const Icon(Icons.delete_outline_rounded, size: 16),
                            style: TextButton.styleFrom(
                              foregroundColor: AppColors.error,
                              padding: const EdgeInsets.symmetric(vertical: 8),
                            ),
                            label: const Text('Delete Task'),
                          ),
                        ],
                      )
                    else
                      Wrap(
                        alignment: WrapAlignment.end,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          TextButton.icon(
                            onPressed: () {
                              Navigator.pop(context);
                              _confirmDeleteTask(task);
                            },
                            icon: const Icon(Icons.delete_outline_rounded, size: 16),
                            style: TextButton.styleFrom(foregroundColor: AppColors.error),
                            label: const Text('Delete Task'),
                          ),
                          OutlinedButton.icon(
                            onPressed: () {
                              Navigator.pop(context);
                              _openEditTaskDialog(task);
                            },
                            icon: const Icon(Icons.edit_outlined, size: 16),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: AppColors.primary,
                              side: const BorderSide(color: AppColors.primary),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                            ),
                            label: const Text('Edit Task'),
                          ),
                          ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.primary,
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                            ),
                            onPressed: () => Navigator.pop(context),
                            child: const Text('Close', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
                          ),
                        ],
                      ),
                  ],
                ),
              );
            },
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
    final repo = widget.taskRepo;

    return ListenableBuilder(
      listenable: repo,
      builder: (context, _) {
        if (repo.isLoading && repo.allTasks.isEmpty) {
          return const TasksSkeleton();
        }

        final tasks = repo.tasks;

        return SingleChildScrollView(
          padding: EdgeInsets.symmetric(
            horizontal: isMobile ? 12 : 28,
            vertical: isMobile ? 12 : 19,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Filter and Add Task Bar
              _buildFilterBar(context, isDark, isMobile),

              SizedBox(height: isMobile ? 12 : 18),

              // Content: Tasks Grid or List or Empty State
              if (tasks.isEmpty)
                EmptyState(
                  icon: Icons.check_circle_outline,
                  title: 'No Tasks Found',
                  description:
                  'No tasks match your current search and filter settings.',
                  actionText: 'Clear Filters',
                  onAction: () {
                    repo.setSearchQuery('');
                    repo.setStatusFilter('All');
                  },
                )
              else if (isDesktop)
              // 2-column layout on Desktop
                Column(
                  children: [
                    for (int i = 0; i < tasks.length; i += 2) ...[
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: _TaskCard(
                              task: tasks[i],
                              onToggle: () => repo.toggleTaskCompletion(tasks[i].id),
                              onStatusChange: (status) => repo.updateTaskStatus(tasks[i].id, status),
                              onDelete: () => _confirmDeleteTask(tasks[i]),
                              onEdit: () => _openEditTaskDialog(tasks[i]),
                              onTap: () => _showTaskDetails(tasks[i]),
                            ),
                          ),
                          const SizedBox(width: 14),
                          if (i + 1 < tasks.length)
                            Expanded(
                              child: _TaskCard(
                                task: tasks[i + 1],
                                onToggle: () => repo.toggleTaskCompletion(tasks[i + 1].id),
                                onStatusChange: (status) => repo.updateTaskStatus(tasks[i + 1].id, status),
                                onDelete: () => _confirmDeleteTask(tasks[i + 1]),
                                onEdit: () => _openEditTaskDialog(tasks[i + 1]),
                                onTap: () => _showTaskDetails(tasks[i + 1]),
                              ),
                            )
                          else
                            const Spacer(),
                        ],
                      ),
                      if (i + 2 < tasks.length) const SizedBox(height: 14),
                    ],
                  ],
                )
              else
              // 1-column list on Tablet / Mobile
                ListView.separated(
                  shrinkWrap: true,
                  padding: EdgeInsets.zero,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: tasks.length,
                  separatorBuilder: (_, _) => SizedBox(height: isMobile ? 10 : 14),
                  itemBuilder: (context, index) {
                    final t = tasks[index];
                    return _TaskCard(
                      task: t,
                      onToggle: () => repo.toggleTaskCompletion(t.id),
                      onStatusChange: (status) => repo.updateTaskStatus(t.id, status),
                      onDelete: () => _confirmDeleteTask(t),
                      onEdit: () => _openEditTaskDialog(t),
                      onTap: () => _showTaskDetails(t),
                    );
                  },
                ),

              SizedBox(height: isMobile ? 600 : 490),
            ],
          ),
        );
      },
    );
  }

  Widget _buildFilterBar(BuildContext context, bool isDark, bool isMobile) {
    final repo = widget.taskRepo;

    final searchField = SearchInput(
      hintText: 'Search tasks or assigned member...',
      initialValue: repo.searchQuery,
      onChanged: repo.setSearchQuery,
    );

    final statusDropdown = SizedBox(
      width: isMobile ? null : 160,
      height: 40,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12),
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
            value: repo.statusFilter,
            isExpanded: true,
            icon: Icon(
              Icons.keyboard_arrow_down,
              color: isDark
                  ? AppColors.darkTextSecondary
                  : AppColors.lightTextSecondary,
            ),
            dropdownColor: isDark ? AppColors.darkCard : AppColors.lightCard,
            style: AppTextStyles.body(
              color: isDark
                  ? AppColors.darkTextPrimary
                  : AppColors.lightTextPrimary,
            ),
            items: const [
              DropdownMenuItem(value: 'All', child: Text('All Statuses')),
              DropdownMenuItem(value: 'Pending', child: Text('Pending')),
              DropdownMenuItem(value: 'In Progress', child: Text('In Progress')),
              DropdownMenuItem(value: 'Completed', child: Text('Completed')),
            ],
            onChanged: (val) {
              if (val != null) repo.setStatusFilter(val);
            },
          ),
        ),
      ),
    );

    final addBtn = ActionButton(
      icon: Icons.add,
      text: 'Add Task',
      onPressed: _openAddTaskDialog,
    );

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
              addBtn,
            ],
          ),
        ],
      );
    }

    return Row(
      children: [
        Expanded(child: searchField),
        const SizedBox(width: 12),
        statusDropdown,
        const SizedBox(width: 12),
        addBtn,
      ],
    );
  }
}

/// Redesigned Modern, High-End Enterprise SaaS Task Card
class _TaskCard extends StatefulWidget {
  final TaskItem task;
  final VoidCallback onToggle;
  final ValueChanged<String> onStatusChange;
  final VoidCallback onDelete;
  final VoidCallback? onEdit;
  final VoidCallback onTap;

  const _TaskCard({
    required this.task,
    required this.onToggle,
    required this.onStatusChange,
    required this.onDelete,
    this.onEdit,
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
        return const Color(0xFFEF4444);
      case 'medium':
        return const Color(0xFFF59E0B);
      case 'low':
        return const Color(0xFF10B981);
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

    // Modern SaaS gradient background
    final cardBgGradient = isDark
        ? (_isHovered
        ? const LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [Color(0xFF16233B), Color(0xFF10192A)],
    )
        : const LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [Color(0xFF121B2E), Color(0xFF0E1524)],
    ))
        : null;

    final cardSolidBg = isDark
        ? null
        : (_isHovered ? const Color(0xFFFFFFFF) : const Color(0xFFFAFCFF));

    final borderColor = _isHovered
        ? AppColors.primary.withValues(alpha: 0.5)
        : (isDark ? const Color(0xFF1E2D4A).withValues(alpha: 0.8) : const Color(0xFFE2E8F0));

    return MouseRegion(
      onEnter: (_) => setState(() => _isHovered = true),
      onExit: (_) => setState(() => _isHovered = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeInOut,
        decoration: BoxDecoration(
          gradient: cardBgGradient,
          color: cardSolidBg,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: borderColor, width: 1.2),
          boxShadow: [
            if (_isHovered) ...[
              BoxShadow(
                color: AppColors.primary.withValues(alpha: isDark ? 0.10 : 0.08),
                blurRadius: 18,
                spreadRadius: 0,
                offset: const Offset(0, 4),
              ),
              BoxShadow(
                color: Colors.black.withValues(alpha: isDark ? 0.35 : 0.04),
                blurRadius: 10,
                offset: const Offset(0, 2),
              ),
            ] else
              BoxShadow(
                color: Colors.black.withValues(alpha: isDark ? 0.25 : 0.02),
                blurRadius: 6,
                offset: const Offset(0, 2),
              ),
          ],
        ),
        child: Material(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(16),
          child: InkWell(
            onTap: widget.onTap,
            borderRadius: BorderRadius.circular(16),
            hoverColor: Colors.transparent,
            child: Padding(
              padding: EdgeInsets.all(isMobile ? 12 : 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Row 1: Checkbox, Title & Status Badge
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Modern Custom Checkbox
                      GestureDetector(
                        onTap: widget.onToggle,
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 180),
                          width: 22,
                          height: 22,
                          margin: const EdgeInsets.only(top: 1, right: 10),
                          decoration: BoxDecoration(
                            gradient: task.isCompleted
                                ? const LinearGradient(
                              colors: [Color(0xFFFF8500), Color(0xFFFF5500)],
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            )
                                : null,
                            color: task.isCompleted
                                ? AppColors.primary
                                : (isDark
                                ? const Color(0xFF16233B)
                                : const Color(0xFFF1F5F9)),
                            borderRadius: BorderRadius.circular(6.5),
                            border: Border.all(
                              color: task.isCompleted
                                  ? AppColors.primary
                                  : (isDark
                                  ? const Color(0xFF334668)
                                  : const Color(0xFFCBD5E1)),
                              width: 1.5,
                            ),
                            boxShadow: task.isCompleted
                                ? [
                              BoxShadow(
                                color: AppColors.primary.withValues(alpha: 0.4),
                                blurRadius: 8,
                                offset: const Offset(0, 1),
                              ),
                            ]
                                : null,
                          ),
                          alignment: Alignment.center,
                          child: task.isCompleted
                              ? const Icon(Icons.check_rounded, size: 15, color: Colors.white)
                              : null,
                        ),
                      ),

                      // Task Title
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
                            decorationColor: isDark
                                ? AppColors.darkTextMuted
                                : AppColors.lightTextMuted,
                            height: 1.35,
                            letterSpacing: 0.15,
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),

                      const SizedBox(width: 8),

                      // Status Badge
                      StatusBadge.fromStatus(task.status),
                    ],
                  ),

                  const SizedBox(height: 10),

                  // Row 2: Metadata Badges (Project & Priority)
                  Row(
                    children: [
                      // Project Badge
                      if (task.project.isNotEmpty) ...[
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: isDark
                                ? const Color(0xFF182642).withValues(alpha: 0.7)
                                : const Color(0xFFEEF2F6),
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(
                              color: isDark
                                  ? const Color(0xFF26395C)
                                  : const Color(0xFFE2E8F0),
                              width: 0.8,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.folder_outlined,
                                size: 12.5,
                                color: isDark
                                    ? AppColors.darkTextMuted
                                    : AppColors.lightTextMuted,
                              ),
                              const SizedBox(width: 4.5),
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
                        const SizedBox(width: 6),
                      ],

                      // Priority Badge with Glowing Indicator Dot
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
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
                                boxShadow: [
                                  BoxShadow(
                                    color: priorityColor.withValues(alpha: 0.6),
                                    blurRadius: 4,
                                  ),
                                ],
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
                    ],
                  ),

                  // Optional description snippet preview
                  if (task.description.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Icon(
                          Icons.notes_rounded,
                          size: 12,
                          color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
                        ),
                        const SizedBox(width: 5),
                        Expanded(
                          child: Text(
                            task.description,
                            style: AppTextStyles.caption(
                              color: isDark
                                  ? AppColors.darkTextMuted
                                  : AppColors.lightTextMuted,
                            ).copyWith(height: 1.3),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ],

                  // Elegant Hairline Divider
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    child: Container(
                      height: 1,
                      color: isDark
                          ? const Color(0xFF1E2D4A).withValues(alpha: 0.6)
                          : const Color(0xFFF1F5F9),
                    ),
                  ),

                  // Row 3: Assigned Member & Due Date + Action buttons (Edit, Delete)
                  Row(
                    children: [
                      // Assigned Member Avatar + Name
                      Expanded(
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: AppColors.primary.withValues(alpha: 0.4),
                                  width: 1.2,
                                ),
                              ),
                              child: EmployeeAvatar(
                                initials: task.initials,
                                photoUrl: task.photoUrl,
                                size: isMobile ? 22 : 24,
                              ),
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

                      const SizedBox(width: 4),

                      // Due Date / Time Badge
                      Container(
                        padding: EdgeInsets.symmetric(
                          horizontal: isMobile ? 5 : 7.5,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: isDark
                              ? const Color(0xFF141F36)
                              : const Color(0xFFF8FAFC),
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(
                            color: isDark
                                ? const Color(0xFF202E4C)
                                : const Color(0xFFE2E8F0),
                            width: 0.8,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.schedule_rounded,
                              size: isMobile ? 11 : 12.5,
                              color: isDark
                                  ? AppColors.darkTextMuted
                                  : AppColors.lightTextMuted,
                            ),
                            const SizedBox(width: 3),
                            Text(
                              task.dueDate,
                              style: AppTextStyles.caption(
                                color: isDark
                                    ? AppColors.darkTextSecondary
                                    : AppColors.lightTextSecondary,
                                weight: FontWeight.w500,
                              ).copyWith(
                                fontSize: isMobile ? 10.5 : 12,
                              ),
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(width: 4),

                      // Edit Button
                      if (widget.onEdit != null) ...[
                        _ActionButtonItem(
                          tooltip: 'Edit Task',
                          icon: Icons.edit_outlined,
                          iconColor: AppColors.primary,
                          hoverBgColor: AppColors.primary.withValues(alpha: 0.16),
                          onTap: widget.onEdit!,
                        ),
                        const SizedBox(width: 2),
                      ],

                      // Delete Button
                      _ActionButtonItem(
                        tooltip: 'Delete Task',
                        icon: Icons.delete_outline_rounded,
                        iconColor: AppColors.error,
                        hoverBgColor: AppColors.error.withValues(alpha: 0.16),
                        onTap: widget.onDelete,
                      ),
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

/// Clean, micro-interactive Action Icon Button with Hover State & Tooltip
class _ActionButtonItem extends StatefulWidget {
  final String tooltip;
  final IconData icon;
  final Color iconColor;
  final Color hoverBgColor;
  final VoidCallback onTap;

  const _ActionButtonItem({
    required this.tooltip,
    required this.icon,
    required this.iconColor,
    required this.hoverBgColor,
    required this.onTap,
  });

  @override
  State<_ActionButtonItem> createState() => _ActionButtonItemState();
}

class _ActionButtonItemState extends State<_ActionButtonItem> {
  bool _isHovered = false;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: widget.tooltip,
      child: MouseRegion(
        onEnter: (_) => setState(() => _isHovered = true),
        onExit: (_) => setState(() => _isHovered = false),
        child: Material(
          color: _isHovered ? widget.hoverBgColor : Colors.transparent,
          borderRadius: BorderRadius.circular(6),
          child: InkWell(
            onTap: widget.onTap,
            borderRadius: BorderRadius.circular(6),
            child: Padding(
              padding: const EdgeInsets.all(5),
              child: Icon(
                widget.icon,
                size: 15,
                color: _isHovered ? widget.iconColor : widget.iconColor.withValues(alpha: 0.8),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
