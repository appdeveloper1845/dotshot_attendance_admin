import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_text_styles.dart';
import '../../../models/employee.dart';
import '../../../models/task_item.dart';
import '../../../widgets/common/action_button.dart';
import '../../../widgets/common/employee_avatar.dart';

class AddTaskDialog extends StatefulWidget {
  final List<Employee> employees;
  final Future<({bool ok, String message})> Function(TaskItem task) onTaskSaved;
  final TaskItem? taskToEdit;

  const AddTaskDialog({
    super.key,
    required this.employees,
    required this.onTaskSaved,
    this.taskToEdit,
  });

  @override
  State<AddTaskDialog> createState() => _AddTaskDialogState();
}

class _AddTaskDialogState extends State<AddTaskDialog> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _projectController =
      TextEditingController(text: 'DotShot Digital Attendance');
  final _descriptionController = TextEditingController();
  final _dueDateController = TextEditingController();

  late final List<Employee> _availableEmployees;
  Employee? _selectedEmployee;
  String _priority = 'High';
  String _status = 'Pending';
  bool _submitting = false;
  String? _inlineError;

  static String _employeeKey(Employee e) =>
      e.uid.trim().isNotEmpty ? e.uid.trim() : e.id.trim();

  @override
  void initState() {
    super.initState();
    final edit = widget.taskToEdit;
    _availableEmployees = List<Employee>.from(widget.employees);

    if (edit != null) {
      _titleController.text = edit.title;
      _projectController.text = edit.project;
      _descriptionController.text = edit.description;
      _dueDateController.text = edit.dueDate;
      _priority = ['Low', 'Medium', 'High', 'Urgent'].contains(edit.priority)
          ? edit.priority
          : 'Medium';
      _status = ['Pending', 'In Progress', 'Completed'].contains(edit.status)
          ? edit.status
          : (edit.isCompleted ? 'Completed' : 'Pending');

      Employee? matched;
      for (final e in _availableEmployees) {
        if ((e.uid.isNotEmpty && e.uid == edit.assignedEmployeeId) ||
            (e.id.isNotEmpty && e.id == edit.assignedEmployeeId) ||
            e.name.toLowerCase() == edit.assignedEmployeeName.toLowerCase()) {
          matched = e;
          break;
        }
      }

      if (matched == null && edit.assignedEmployeeId.trim().isNotEmpty) {
        matched = Employee(
          uid: edit.assignedEmployeeId.trim(),
          id: edit.assignedEmployeeId.trim(),
          name: edit.assignedEmployeeName.trim().isNotEmpty
              ? edit.assignedEmployeeName.trim()
              : edit.assignedEmployeeId.trim(),
          email: '',
          department: 'General',
          faceIdStatus: 'Pending',
          status: 'Active',
          initials: edit.initials,
          photoUrl: edit.photoUrl,
        );
        _availableEmployees.insert(0, matched);
      }

      _selectedEmployee =
          matched ?? (_availableEmployees.isNotEmpty ? _availableEmployees.first : null);
    } else {
      _dueDateController.text = DateFormat('yyyy-MM-dd').format(DateTime.now());
      _selectedEmployee =
          _availableEmployees.isNotEmpty ? _availableEmployees.first : null;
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

  Future<void> _pickDueDate() async {
    final now = DateTime.now();
    final existing = DateTime.tryParse(_dueDateController.text.trim());
    final picked = await showDatePicker(
      context: context,
      initialDate: existing ?? now,
      firstDate: DateTime(now.year - 1, 1, 1),
      lastDate: DateTime(now.year + 3, 12, 31),
    );
    if (picked != null && mounted) {
      setState(() {
        _dueDateController.text = DateFormat('yyyy-MM-dd').format(picked);
      });
    }
  }

  Future<void> _submit() async {
    if (_submitting) return;
    setState(() => _inlineError = null);

    if (!(_formKey.currentState?.validate() ?? false)) {
      return;
    }

    final selected = _selectedEmployee;
    final assigneeUid = selected != null ? _employeeKey(selected) : '';
    if (selected == null || assigneeUid.isEmpty) {
      setState(() {
        _inlineError =
            'No active employee is selected. Add or sync employees before assigning tasks.';
      });
      return;
    }

    final edit = widget.taskToEdit;
    final task = TaskItem(
      id: edit?.id ?? 'TSK-${DateTime.now().millisecondsSinceEpoch}',
      title: _titleController.text.trim(),
      project: _projectController.text.trim().isNotEmpty
          ? _projectController.text.trim()
          : 'General',
      description: _descriptionController.text.trim(),
      assignedEmployeeId: assigneeUid,
      assignedEmployeeName: selected.name,
      initials: selected.initials,
      photoUrl: selected.photoUrl,
      dueDate: _dueDateController.text.trim(),
      status: _status,
      priority: _priority,
      isCompleted: _status == 'Completed',
      assignedBy: edit?.assignedBy,
      assignedByUid: edit?.assignedByUid,
      createdAt: edit?.createdAt,
    );

    setState(() => _submitting = true);
    try {
      final result = await widget.onTaskSaved(task);
      if (!mounted) return;
      if (result.ok) {
        Navigator.of(context).pop(result);
      } else {
        setState(() {
          _submitting = false;
          _inlineError = result.message;
        });
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _inlineError = 'Failed to save task: $e';
      });
    }
  }

  InputDecoration _customInputDecoration({
    required bool isDark,
    required String hintText,
    required IconData prefixIcon,
    Widget? suffixIcon,
  }) {
    final fillColor = isDark ? AppColors.darkBackground : const Color(0xFFF8FAFC);
    final borderColor = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    final iconColor =
        isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted;

    return InputDecoration(
      hintText: hintText,
      hintStyle: AppTextStyles.bodySmall(color: iconColor),
      filled: true,
      fillColor: fillColor,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      prefixIcon: Icon(prefixIcon, size: 20, color: iconColor),
      suffixIcon: suffixIcon,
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
    final hasEmployees = _availableEmployees.isNotEmpty;

    return Dialog(
      backgroundColor: isDark ? AppColors.darkCard : AppColors.lightCard,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      elevation: 12,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: dialogWidth,
          maxHeight: MediaQuery.sizeOf(context).height * 0.9,
        ),
        child: SingleChildScrollView(
          child: Padding(
            padding: EdgeInsets.all(isMobile ? 16 : 24),
            child: Form(
              key: _formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: AppColors.primary.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Icon(
                                isEdit
                                    ? Icons.edit_note_rounded
                                    : Icons.add_task_rounded,
                                color: AppColors.primary,
                                size: 20,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                isEdit ? 'Edit Task' : 'Create New Task',
                                style: AppTextStyles.h2(
                                  color: isDark
                                      ? AppColors.darkTextPrimary
                                      : AppColors.lightTextPrimary,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close),
                        splashRadius: 20,
                        onPressed:
                            _submitting ? null : () => Navigator.of(context).pop(),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  if (_inlineError != null) ...[
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppColors.error.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: AppColors.error.withValues(alpha: 0.4),
                        ),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.error_outline_rounded,
                            color: AppColors.error,
                            size: 18,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              _inlineError!,
                              style: AppTextStyles.caption(
                                color: AppColors.error,
                                weight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                  ],
                  Text(
                    'Task Title *',
                    style: AppTextStyles.caption(
                      color: isDark
                          ? AppColors.darkTextPrimary
                          : AppColors.lightTextPrimary,
                      weight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 6),
                  TextFormField(
                    controller: _titleController,
                    style: AppTextStyles.body(
                      color: isDark
                          ? AppColors.darkTextPrimary
                          : AppColors.lightTextPrimary,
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
                  _ResponsiveFormRow(
                    isMobile: isMobile,
                    first: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Project',
                          style: AppTextStyles.caption(
                            color: isDark
                                ? AppColors.darkTextPrimary
                                : AppColors.lightTextPrimary,
                            weight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 6),
                        TextFormField(
                          controller: _projectController,
                          style: AppTextStyles.body(
                            color: isDark
                                ? AppColors.darkTextPrimary
                                : AppColors.lightTextPrimary,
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
                          'Due Date *',
                          style: AppTextStyles.caption(
                            color: isDark
                                ? AppColors.darkTextPrimary
                                : AppColors.lightTextPrimary,
                            weight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 6),
                        TextFormField(
                          controller: _dueDateController,
                          style: AppTextStyles.body(
                            color: isDark
                                ? AppColors.darkTextPrimary
                                : AppColors.lightTextPrimary,
                          ),
                          decoration: _customInputDecoration(
                            isDark: isDark,
                            hintText: 'YYYY-MM-DD',
                            prefixIcon: Icons.calendar_today_outlined,
                            suffixIcon: IconButton(
                              tooltip: 'Pick date',
                              icon: const Icon(
                                Icons.date_range_rounded,
                                size: 18,
                                color: AppColors.primary,
                              ),
                              onPressed: _pickDueDate,
                            ),
                          ),
                          validator: (value) {
                            if (value == null || value.trim().isEmpty) {
                              return 'Due date is required';
                            }
                            return null;
                          },
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Assign To *',
                    style: AppTextStyles.caption(
                      color: isDark
                          ? AppColors.darkTextPrimary
                          : AppColors.lightTextPrimary,
                      weight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 6),
                  if (!hasEmployees)
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppColors.warning.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: AppColors.warning.withValues(alpha: 0.4),
                        ),
                      ),
                      child: Text(
                        'No employees available to assign. Please ensure active employees are loaded.',
                        style: AppTextStyles.caption(
                          color: AppColors.warning,
                          weight: FontWeight.w600,
                        ),
                      ),
                    )
                  else
                    DropdownButtonFormField<String>(
                      initialValue: _selectedEmployee != null
                          ? _employeeKey(_selectedEmployee!)
                          : null,
                      isExpanded: true,
                      icon: Icon(
                        Icons.keyboard_arrow_down,
                        color: isDark
                            ? AppColors.darkTextSecondary
                            : AppColors.lightTextSecondary,
                      ),
                      decoration: _customInputDecoration(
                        isDark: isDark,
                        hintText: 'Select Employee',
                        prefixIcon: Icons.person_outline_rounded,
                      ),
                      dropdownColor:
                          isDark ? AppColors.darkCard : AppColors.lightCard,
                      validator: (val) {
                        if (val == null || val.trim().isEmpty) {
                          return 'Please select an employee';
                        }
                        return null;
                      },
                      items: _availableEmployees.map((emp) {
                        final key = _employeeKey(emp);
                        return DropdownMenuItem<String>(
                          value: key,
                          child: Row(
                            children: [
                              EmployeeAvatar(
                                initials: emp.initials,
                                photoUrl: emp.photoUrl,
                                size: 24,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  emp.name,
                                  style: AppTextStyles.body(
                                    color: isDark
                                        ? AppColors.darkTextPrimary
                                        : AppColors.lightTextPrimary,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                        );
                      }).toList(),
                      onChanged: (key) {
                        if (key == null) return;
                        final match = _availableEmployees
                            .firstWhere((e) => _employeeKey(e) == key);
                        setState(() => _selectedEmployee = match);
                      },
                    ),
                  const SizedBox(height: 16),
                  Text(
                    'Description / Action Items',
                    style: AppTextStyles.caption(
                      color: isDark
                          ? AppColors.darkTextPrimary
                          : AppColors.lightTextPrimary,
                      weight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 6),
                  TextFormField(
                    controller: _descriptionController,
                    maxLines: 3,
                    style: AppTextStyles.body(
                      color: isDark
                          ? AppColors.darkTextPrimary
                          : AppColors.lightTextPrimary,
                    ),
                    decoration: _customInputDecoration(
                      isDark: isDark,
                      hintText:
                          'Provide task details or clear instructions for the employee...',
                      prefixIcon: Icons.notes_outlined,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Priority Level',
                    style: AppTextStyles.caption(
                      color: isDark
                          ? AppColors.darkTextPrimary
                          : AppColors.lightTextPrimary,
                      weight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 8),
                  _buildPrioritySelector(isDark),
                  const SizedBox(height: 16),
                  Text(
                    'Status',
                    style: AppTextStyles.caption(
                      color: isDark
                          ? AppColors.darkTextPrimary
                          : AppColors.lightTextPrimary,
                      weight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 8),
                  _buildStatusSelector(isDark),
                  const SizedBox(height: 24),
                  _buildActions(isEdit, hasEmployees),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPrioritySelector(bool isDark) {
    const priorities = ['Low', 'Medium', 'High', 'Urgent'];
    return Row(
      children: priorities.map((p) {
        final isSelected = _priority == p;
        Color accentColor = AppColors.primary;
        if (p == 'High' || p == 'Urgent') accentColor = AppColors.error;
        if (p == 'Medium') accentColor = AppColors.warning;
        if (p == 'Low') accentColor = AppColors.success;

        return Expanded(
          child: Padding(
            padding: EdgeInsets.only(right: p == priorities.last ? 0 : 8),
            child: InkWell(
              onTap: () => setState(() => _priority = p),
              borderRadius: BorderRadius.circular(8),
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 10),
                decoration: BoxDecoration(
                  color: isSelected
                      ? accentColor.withValues(alpha: 0.15)
                      : (isDark
                          ? AppColors.darkBackground
                          : const Color(0xFFF1F5F9)),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: isSelected
                        ? accentColor
                        : (isDark
                            ? AppColors.darkBorder
                            : AppColors.lightBorder),
                    width: isSelected ? 1.5 : 1,
                  ),
                ),
                alignment: Alignment.center,
                child: Text(
                  p,
                  style: AppTextStyles.caption(
                    color: isSelected
                        ? accentColor
                        : (isDark
                            ? AppColors.darkTextSecondary
                            : AppColors.lightTextSecondary),
                    weight: isSelected ? FontWeight.w700 : FontWeight.w500,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildStatusSelector(bool isDark) {
    const statuses = ['Pending', 'In Progress', 'Completed'];
    return Row(
      children: statuses.map((s) {
        final isSelected = _status == s;
        return Expanded(
          child: Padding(
            padding: EdgeInsets.only(right: s == statuses.last ? 0 : 8),
            child: InkWell(
              onTap: () => setState(() => _status = s),
              borderRadius: BorderRadius.circular(8),
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
                decoration: BoxDecoration(
                  color: isSelected
                      ? AppColors.primary.withValues(alpha: 0.15)
                      : (isDark
                          ? AppColors.darkBackground
                          : const Color(0xFFF1F5F9)),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: isSelected
                        ? AppColors.primary
                        : (isDark
                            ? AppColors.darkBorder
                            : AppColors.lightBorder),
                    width: isSelected ? 1.5 : 1,
                  ),
                ),
                alignment: Alignment.center,
                child: Text(
                  s,
                  style: AppTextStyles.caption(
                    color: isSelected
                        ? AppColors.primary
                        : (isDark
                            ? AppColors.darkTextSecondary
                            : AppColors.lightTextSecondary),
                    weight: isSelected ? FontWeight.w700 : FontWeight.w500,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildActions(bool isEdit, bool hasEmployees) {
    return Wrap(
      alignment: WrapAlignment.end,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 12,
      runSpacing: 8,
      children: [
        TextButton(
          onPressed: _submitting ? null : () => Navigator.of(context).pop(),
          child: Text(
            'Cancel',
            style: AppTextStyles.body(color: AppColors.darkTextMuted),
          ),
        ),
        ActionButton(
          text: _submitting
              ? 'Saving...'
              : (isEdit ? 'Save Changes' : 'Create Task'),
          icon: _submitting
              ? Icons.hourglass_top_rounded
              : (isEdit ? Icons.check_rounded : Icons.add_rounded),
          onPressed: (!hasEmployees || _submitting) ? null : _submit,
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
