import 'package:flutter/material.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_text_styles.dart';
import '../../../models/employee.dart';
import '../../../models/task_item.dart';
import '../../../widgets/common/action_button.dart';
import '../../../widgets/common/employee_avatar.dart';

class AddTaskDialog extends StatefulWidget {
  final List<Employee> employees;
  final ValueChanged<TaskItem> onTaskAdded;
  final TaskItem? taskToEdit;

  const AddTaskDialog({
    super.key,
    required this.employees,
    required this.onTaskAdded,
    this.taskToEdit,
  });

  @override
  State<AddTaskDialog> createState() => _AddTaskDialogState();
}

class _AddTaskDialogState extends State<AddTaskDialog> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _projectController = TextEditingController(text: 'DotShot Digital Attendance');
  final _descriptionController = TextEditingController();
  final _dueDateController = TextEditingController(text: 'Today, 6:00 PM');
  late Employee _selectedEmployee;
  String _priority = 'High';
  String _status = 'Pending';

  @override
  void initState() {
    super.initState();
    final edit = widget.taskToEdit;
    if (edit != null) {
      _titleController.text = edit.title;
      _projectController.text = edit.project;
      _descriptionController.text = edit.description;
      _dueDateController.text = edit.dueDate;
      _priority = edit.priority;
      _status = edit.status;

      Employee? matched;
      for (final e in widget.employees) {
        if ((e.uid.isNotEmpty && e.uid == edit.assignedEmployeeId) ||
            (e.id.isNotEmpty && e.id == edit.assignedEmployeeId) ||
            e.name.toLowerCase() == edit.assignedEmployeeName.toLowerCase()) {
          matched = e;
          break;
        }
      }
      _selectedEmployee = matched ??
          (widget.employees.isNotEmpty
              ? widget.employees.first
              : Employee(
                  id: edit.assignedEmployeeId,
                  name: edit.assignedEmployeeName,
                  email: '',
                  department: 'General',
                  faceIdStatus: 'Registered',
                  status: 'Active',
                  initials: edit.initials,
                  photoUrl: edit.photoUrl,
                ));
    } else {
      _selectedEmployee = widget.employees.isNotEmpty
          ? widget.employees.first
          : const Employee(
              id: 'DDVP204',
              name: 'Ritik Pawar',
              email: 'ritikpawar005@gmail.com',
              department: 'Development',
              faceIdStatus: 'Registered',
              status: 'Active',
              initials: 'RP',
            );
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _projectController.dispose();
    _descriptionController.dispose();
    _dueDateController.dispose();
    super.dispose();
  }

  void _submit() {
    if (_formKey.currentState?.validate() ?? false) {
      final edit = widget.taskToEdit;
      final task = TaskItem(
        id: edit?.id ?? 'TSK-${DateTime.now().millisecondsSinceEpoch % 100000}',
        title: _titleController.text.trim(),
        project: _projectController.text.trim().isNotEmpty
            ? _projectController.text.trim()
            : 'General',
        description: _descriptionController.text.trim(),
        assignedEmployeeId: _selectedEmployee.uid.isNotEmpty
            ? _selectedEmployee.uid
            : _selectedEmployee.id,
        assignedEmployeeName: _selectedEmployee.name,
        initials: _selectedEmployee.initials,
        photoUrl: _selectedEmployee.photoUrl,
        dueDate: _dueDateController.text.trim(),
        status: _status,
        priority: _priority,
        isCompleted: _status == 'Completed',
        assignedBy: edit?.assignedBy ?? 'Administrator',
        assignedByUid: edit?.assignedByUid,
      );

      widget.onTaskAdded(task);
      Navigator.of(context).pop();
    }
  }

  InputDecoration _customInputDecoration({
    required bool isDark,
    required String hintText,
    required IconData prefixIcon,
  }) {
    final fillColor = isDark ? const Color(0xFF141D30) : const Color(0xFFF8FAFC);
    final borderColor = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    final iconColor = isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted;

    return InputDecoration(
      hintText: hintText,
      hintStyle: AppTextStyles.bodySmall(
        color: iconColor,
      ),
      filled: true,
      fillColor: fillColor,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      prefixIcon: Icon(prefixIcon, size: 20, color: iconColor),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(color: borderColor, width: 1),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(color: borderColor, width: 1),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: AppColors.primary, width: 1.5),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: AppColors.error, width: 1),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: AppColors.error, width: 1.5),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final screenWidth = MediaQuery.sizeOf(context).width;
    final isMobile = screenWidth < 600;
    final dialogWidth = (screenWidth - 32).clamp(0.0, 560.0);
    final isEdit = widget.taskToEdit != null;

    return Dialog(
      backgroundColor: isDark ? AppColors.darkCard : AppColors.lightCard,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      elevation: 12,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final contentConstraints = BoxConstraints(
            maxWidth: dialogWidth,
            maxHeight: MediaQuery.sizeOf(context).height * 0.9,
          );

          return ConstrainedBox(
            constraints: contentConstraints,
            child: SingleChildScrollView(
              child: Padding(
                padding: EdgeInsets.all(isMobile ? 18 : 24),
                child: Form(
                  key: _formKey,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Header Section
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(8),
                                decoration: BoxDecoration(
                                  color: AppColors.primary.withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Icon(
                                  isEdit ? Icons.edit_note_rounded : Icons.add_task_rounded,
                                  color: AppColors.primary,
                                  size: 20,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Text(
                                isEdit ? 'Edit Task' : 'Create New Task',
                                style: AppTextStyles.h2(
                                  color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
                                ),
                              ),
                            ],
                          ),
                          IconButton(
                            icon: const Icon(Icons.close),
                            splashRadius: 20,
                            onPressed: () => Navigator.of(context).pop(),
                          ),
                        ],
                      ),
                      const SizedBox(height: 20),

                      // Task Title Field
                      Text(
                        'Task Title *',
                        style: AppTextStyles.caption(
                          color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
                          weight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 6),
                      TextFormField(
                        controller: _titleController,
                        style: AppTextStyles.body(
                          color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
                        ),
                        decoration: _customInputDecoration(
                          isDark: isDark,
                          hintText: 'e.g. Design app screen layout',
                          prefixIcon: Icons.task_alt,
                        ),
                        validator: (value) {
                          if (value == null || value.trim().isEmpty) {
                            return 'Task title is required';
                          }
                          return null;
                        },
                      ),

                      const SizedBox(height: 16),

                      // Project & Due Date
                      _ResponsiveFormRow(
                        isMobile: isMobile,
                        first: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Project',
                              style: AppTextStyles.caption(
                                color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
                                weight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 6),
                            TextFormField(
                              controller: _projectController,
                              style: AppTextStyles.body(
                                color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
                              ),
                              decoration: _customInputDecoration(
                                isDark: isDark,
                                hintText: 'e.g. Attendance App',
                                prefixIcon: Icons.folder_outlined,
                              ),
                            ),
                          ],
                        ),
                        second: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Due Date / Time',
                              style: AppTextStyles.caption(
                                color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
                                weight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 6),
                            TextFormField(
                              controller: _dueDateController,
                              style: AppTextStyles.body(
                                color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
                              ),
                              decoration: _customInputDecoration(
                                isDark: isDark,
                                hintText: 'Today, 6:00 PM',
                                prefixIcon: Icons.calendar_today_outlined,
                              ),
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 16),

                      // Assignee Selection Dropdown
                      Text(
                        'Assign To',
                        style: AppTextStyles.caption(
                          color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
                          weight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 6),
                      DropdownButtonFormField<Employee>(
                        initialValue: _selectedEmployee,
                        isExpanded: true,
                        icon: Icon(
                          Icons.keyboard_arrow_down,
                          color: isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary,
                        ),
                        decoration: _customInputDecoration(
                          isDark: isDark,
                          hintText: 'Select Employee',
                          prefixIcon: Icons.person_outline_rounded,
                        ),
                        dropdownColor: isDark ? AppColors.darkCard : AppColors.lightCard,
                        items: widget.employees.map((emp) {
                          return DropdownMenuItem<Employee>(
                            value: emp,
                            child: Row(
                              children: [
                                EmployeeAvatar(initials: emp.initials, photoUrl: emp.photoUrl, size: 24),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    emp.name,
                                    style: AppTextStyles.body(
                                      color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ],
                            ),
                          );
                        }).toList(),
                        onChanged: (val) {
                          if (val != null) {
                            setState(() => _selectedEmployee = val);
                          }
                        },
                      ),

                      const SizedBox(height: 16),

                      // Description Field
                      Text(
                        'Description / Action Items',
                        style: AppTextStyles.caption(
                          color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
                          weight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 6),
                      TextFormField(
                        controller: _descriptionController,
                        maxLines: 3,
                        style: AppTextStyles.body(
                          color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
                        ),
                        decoration: _customInputDecoration(
                          isDark: isDark,
                          hintText: 'Provide task details or clear instructions for the employee...',
                          prefixIcon: Icons.notes_outlined,
                        ),
                      ),

                      const SizedBox(height: 18),

                      // Priority Selector Section
                      Text(
                        'Priority Level',
                        style: AppTextStyles.caption(
                          color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
                          weight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 8),
                      _buildPrioritySelector(isDark),

                      const SizedBox(height: 18),

                      // Initial Status Selector Section
                      Text(
                        'Status',
                        style: AppTextStyles.caption(
                          color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
                          weight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 8),
                      _buildStatusSelector(isDark),

                      const SizedBox(height: 28),

                      // Dialog Footer Actions
                      _buildActions(isEdit),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildPrioritySelector(bool isDark) {
    const priorities = ['Low', 'Medium', 'High', 'Urgent'];
    return LayoutBuilder(
      builder: (context, constraints) {
        final itemWidth = (constraints.maxWidth - (priorities.length - 1) * 8) / priorities.length;
        return Row(
          children: priorities.map((p) {
            final isSelected = _priority == p;
            Color accentColor = AppColors.primary;
            if (p == 'High' || p == 'Urgent') accentColor = AppColors.error;
            if (p == 'Medium') accentColor = AppColors.warning;
            if (p == 'Low') accentColor = AppColors.success;

            return Container(
              width: itemWidth,
              margin: EdgeInsets.only(right: p == priorities.last ? 0 : 8),
              child: InkWell(
                onTap: () => setState(() => _priority = p),
                borderRadius: BorderRadius.circular(8),
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  decoration: BoxDecoration(
                    color: isSelected
                        ? accentColor.withValues(alpha: 0.15)
                        : (isDark ? const Color(0xFF141D30) : const Color(0xFFF1F5F9)),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: isSelected
                          ? accentColor
                          : (isDark ? AppColors.darkBorder : AppColors.lightBorder),
                      width: isSelected ? 1.5 : 1,
                    ),
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    p,
                    style: AppTextStyles.caption(
                      color: isSelected
                          ? accentColor
                          : (isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary),
                      weight: isSelected ? FontWeight.w700 : FontWeight.w500,
                    ),
                  ),
                ),
              ),
            );
          }).toList(),
        );
      },
    );
  }

  Widget _buildStatusSelector(bool isDark) {
    const statuses = ['Pending', 'In Progress', 'Completed'];
    return LayoutBuilder(
      builder: (context, constraints) {
        final itemWidth = (constraints.maxWidth - (statuses.length - 1) * 8) / statuses.length;
        return Row(
          children: statuses.map((s) {
            final isSelected = _status == s;
            return Container(
              width: itemWidth,
              margin: EdgeInsets.only(right: s == statuses.last ? 0 : 8),
              child: InkWell(
                onTap: () => setState(() => _status = s),
                borderRadius: BorderRadius.circular(8),
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  decoration: BoxDecoration(
                    color: isSelected
                        ? AppColors.primary.withValues(alpha: 0.15)
                        : (isDark ? const Color(0xFF141D30) : const Color(0xFFF1F5F9)),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: isSelected
                          ? AppColors.primary
                          : (isDark ? AppColors.darkBorder : AppColors.lightBorder),
                      width: isSelected ? 1.5 : 1,
                    ),
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    s,
                    style: AppTextStyles.caption(
                      color: isSelected
                          ? AppColors.primary
                          : (isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary),
                      weight: isSelected ? FontWeight.w700 : FontWeight.w500,
                    ),
                  ),
                ),
              ),
            );
          }).toList(),
        );
      },
    );
  }

  Widget _buildActions(bool isEdit) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(
            'Cancel',
            style: AppTextStyles.body(color: AppColors.darkTextMuted),
          ),
        ),
        const SizedBox(width: 12),
        ActionButton(
          text: isEdit ? 'Save Changes' : 'Create Task',
          icon: isEdit ? Icons.check_rounded : Icons.add_rounded,
          onPressed: _submit,
        ),
      ],
    );
  }
}

class _ResponsiveFormRow extends StatelessWidget {
  final bool isMobile;
  final Widget first;
  final Widget second;

  const _ResponsiveFormRow({
    required this.isMobile,
    required this.first,
    required this.second,
  });

  @override
  Widget build(BuildContext context) {
    if (isMobile) {
      return Column(
        children: [
          first,
          const SizedBox(height: 16),
          second,
        ],
      );
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: first),
        const SizedBox(width: 16),
        Expanded(child: second),
      ],
    );
  }
}
