import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_dimensions.dart';
import '../../../app/theme/app_text_styles.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/responsive/screen_type.dart';
import '../../../models/admin_leave.dart';
import '../../../models/user_model.dart';
import '../../../repositories/admin_leave_repository.dart';

class AdminLeaveDialog extends StatefulWidget {
  final AdminLeaveRepository adminLeaveRepo;
  final AdminLeave? existingLeave;
  final List<DateTime>? initialDates;
  final UserModel? currentUser;
  final VoidCallback? onSaved;

  const AdminLeaveDialog({
    super.key,
    required this.adminLeaveRepo,
    this.existingLeave,
    this.initialDates,
    this.currentUser,
    this.onSaved,
  });

  static Future<void> show(
    BuildContext context, {
    required AdminLeaveRepository adminLeaveRepo,
    AdminLeave? existingLeave,
    List<DateTime>? initialDates,
    UserModel? currentUser,
    VoidCallback? onSaved,
  }) {
    return showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AdminLeaveDialog(
        adminLeaveRepo: adminLeaveRepo,
        existingLeave: existingLeave,
        initialDates: initialDates,
        currentUser: currentUser,
        onSaved: onSaved,
      ),
    );
  }

  @override
  State<AdminLeaveDialog> createState() => _AdminLeaveDialogState();
}

class _AdminLeaveDialogState extends State<AdminLeaveDialog> {
  final _formKey = GlobalKey<FormState>();
  final TextEditingController _titleController = TextEditingController();
  final TextEditingController _messageController = TextEditingController();
  final TextEditingController _customNameController = TextEditingController();

  late String _selectedLeaveType;
  late List<DateTime> _selectedDates;
  bool _isLoading = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    if (widget.existingLeave != null) {
      final leave = widget.existingLeave!;
      _selectedLeaveType = leave.leaveType;
      _titleController.text = leave.title;
      _messageController.text = leave.message;
      _customNameController.text = leave.customLeaveName ?? '';
      _selectedDates = leave.dates.map((d) {
        try {
          return DateTime.parse(d);
        } catch (_) {
          return DateTime.now();
        }
      }).toList();
    } else {
      _selectedLeaveType = AppConstants.leaveTypeOfficeLeave;
      if (widget.initialDates != null && widget.initialDates!.isNotEmpty) {
        _selectedDates = List.from(widget.initialDates!);
      } else {
        _selectedDates = [DateTime.now()];
      }
      _titleController.text = _selectedLeaveType;
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _messageController.dispose();
    _customNameController.dispose();
    super.dispose();
  }

  void _onLeaveTypeSelected(String type) {
    setState(() {
      _selectedLeaveType = type;
      if (_titleController.text.isEmpty ||
          AppConstants.adminLeaveTypes.contains(_titleController.text.trim())) {
        _titleController.text = type;
      }
    });
  }

  Future<void> _pickAdditionalDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDates.isNotEmpty ? _selectedDates.last : now,
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
      builder: (context, child) {
        final isDark = Theme.of(context).brightness == Brightness.dark;
        return Theme(
          data: isDark
              ? ThemeData.dark().copyWith(
                  colorScheme: const ColorScheme.dark(
                    primary: AppColors.primary,
                    surface: AppColors.darkCard,
                  ),
                )
              : ThemeData.light().copyWith(
                  colorScheme: const ColorScheme.light(
                    primary: AppColors.primary,
                    surface: AppColors.lightCard,
                  ),
                ),
          child: child!,
        );
      },
    );

    if (picked != null) {
      final normalized = DateTime(picked.year, picked.month, picked.day);
      final exists = _selectedDates.any((d) =>
          d.year == normalized.year &&
          d.month == normalized.month &&
          d.day == normalized.day);
      if (!exists) {
        setState(() {
          _selectedDates.add(normalized);
          _selectedDates.sort();
        });
      }
    }
  }

  void _removeDate(DateTime dt) {
    if (_selectedDates.length <= 1) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('At least one date must remain selected.'),
          backgroundColor: AppColors.warning,
          duration: Duration(seconds: 2),
        ),
      );
      return;
    }
    setState(() {
      _selectedDates.removeWhere((d) =>
          d.year == dt.year && d.month == dt.month && d.day == dt.day);
    });
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;

    if (_selectedDates.isEmpty) {
      setState(() {
        _errorMessage = 'Please select at least one date.';
      });
      return;
    }
                                                                              
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    final dateKeys = _selectedDates.map((d) {
      return '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
    }).toList();

    try {
      if (widget.existingLeave != null) {
        // Confirmation before updating previously created leave
        final confirm = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            backgroundColor: Theme.of(ctx).brightness == Brightness.dark
                ? AppColors.darkCard
                : AppColors.lightCard,
            shape: RoundedRectangleBorder(
              borderRadius: AppDimensions.roundedLarge,
            ),
            title: Text(
              'Update Leave Entry?',
              style: AppTextStyles.h3(
                color: Theme.of(ctx).brightness == Brightness.dark
                    ? AppColors.darkTextPrimary
                    : AppColors.lightTextPrimary,
              ),
            ),
            content: Text(
              'Are you sure you want to update this leave entry? The changes will sync across all employees and attendance logs.',
              style: AppTextStyles.body(
                color: Theme.of(ctx).brightness == Brightness.dark
                    ? AppColors.darkTextSecondary
                    : AppColors.lightTextSecondary,
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(false),
                child: const Text('Cancel'),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                ),
                onPressed: () => Navigator.of(ctx).pop(true),
                child: const Text('Yes, Update'),
              ),
            ],
          ),
        );

        if (confirm != true) {
          setState(() => _isLoading = false);
          return;
        }

        await widget.adminLeaveRepo.updateAdminLeave(
          existingLeave: widget.existingLeave!,
          updatedDates: dateKeys,
          updatedLeaveType: _selectedLeaveType,
          updatedMessage: _messageController.text.trim(),
          updatedTitle: _titleController.text.trim(),
          updatedCustomLeaveName: _selectedLeaveType == AppConstants.leaveTypeCustomLeave
              ? _customNameController.text.trim()
              : null,
          adminUser: widget.currentUser,
        );
      } else {
        await widget.adminLeaveRepo.createAdminLeave(
          dates: dateKeys,
          leaveType: _selectedLeaveType,
          message: _messageController.text.trim(),
          title: _titleController.text.trim(),
          customLeaveName: _selectedLeaveType == AppConstants.leaveTypeCustomLeave
              ? _customNameController.text.trim()
              : null,
          adminUser: widget.currentUser,
        );
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppColors.success,
            content: Text(
              widget.existingLeave != null
                  ? 'Leave details updated successfully!'
                  : 'Admin leave declared and synced successfully!',
              style: AppTextStyles.body(color: Colors.white),
            ),
            duration: const Duration(seconds: 3),
          ),
        );
        widget.onSaved?.call();
        Navigator.of(context).pop();
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _errorMessage = e.toString().replaceAll('Exception: ', '');
        });
      }
    }
  }

  Color _getColorForType(String type) {
    switch (type) {
      case AppConstants.leaveTypeOfficeLeave:
        return AppColors.officeLeave;
      case AppConstants.leaveTypePublicHoliday:
        return AppColors.publicHoliday;
      case AppConstants.leaveTypeWeekOff:
        return AppColors.weekOff;
      case AppConstants.leaveTypeEmergencyLeave:
        return AppColors.emergencyLeave;
      case AppConstants.leaveTypeCustomLeave:
        return AppColors.customLeave;
      default:
        return AppColors.primary;
    }
  }

  IconData _getIconForType(String type) {
    switch (type) {
      case AppConstants.leaveTypeOfficeLeave:
        return Icons.business_outlined;
      case AppConstants.leaveTypePublicHoliday:
        return Icons.celebration_outlined;
      case AppConstants.leaveTypeWeekOff:
        return Icons.weekend_outlined;
      case AppConstants.leaveTypeEmergencyLeave:
        return Icons.warning_amber_rounded;
      case AppConstants.leaveTypeCustomLeave:
        return Icons.star_outline_rounded;
      default:
        return Icons.event_available_outlined;
    }
  }

  String _getSubtitleForType(String type) {
    switch (type) {
      case AppConstants.leaveTypeOfficeLeave:
        return 'Office closed for team';
      case AppConstants.leaveTypePublicHoliday:
        return 'Gazetted/national holiday';
      case AppConstants.leaveTypeWeekOff:
        return 'Admin declared day off';
      case AppConstants.leaveTypeEmergencyLeave:
        return 'Weather/urgent closure';
      case AppConstants.leaveTypeCustomLeave:
        return 'Special company occasion';
      default:
        return '';
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isMobile = ResponsiveBreakpoints.isMobile(context);
    final cardBg = isDark ? AppColors.darkCard : AppColors.lightCard;
    final border = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    final isEdit = widget.existingLeave != null;

    final bool doesNotCountAsAbsence =
        _selectedLeaveType == AppConstants.leaveTypeOfficeLeave ||
        _selectedLeaveType == AppConstants.leaveTypePublicHoliday ||
        _selectedLeaveType == AppConstants.leaveTypeWeekOff;

    return Dialog(
      backgroundColor: cardBg,
      shape: RoundedRectangleBorder(
        borderRadius: AppDimensions.roundedLarge,
        side: BorderSide(color: border, width: 1),
      ),
      insetPadding: EdgeInsets.symmetric(
        horizontal: isMobile ? 12 : 24,
        vertical: 20,
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 640),
        child: SingleChildScrollView(
          padding: EdgeInsets.all(isMobile ? 14 : 22),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                // Header Row (Fully constrained and responsive, preventing any 41px overflow)
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: _getColorForType(_selectedLeaveType).withValues(alpha: 0.15),
                        borderRadius: AppDimensions.roundedMedium,
                      ),
                      child: Icon(
                        _getIconForType(_selectedLeaveType),
                        color: _getColorForType(_selectedLeaveType),
                        size: 22,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            isEdit ? 'Edit Admin Leave' : 'Declare Admin Leave',
                            style: AppTextStyles.h2(
                              color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          Text(
                            isEdit
                                ? 'Update company leave dates, type, or announcement'
                                : 'Publish company holidays, office leaves, and week offs',
                            style: AppTextStyles.caption(
                              color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
                            ),
                            softWrap: true,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 4),
                    IconButton(
                      icon: const Icon(Icons.close),
                      color: isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary,
                      onPressed: _isLoading ? null : () => Navigator.of(context).pop(),
                      tooltip: 'Close',
                    ),
                  ],
                ),

                const SizedBox(height: 18),
                const Divider(height: 1),
                const SizedBox(height: 18),

                // Error Message Banner
                if (_errorMessage != null) ...[
                  Container(
                    padding: const EdgeInsets.all(12),
                    margin: const EdgeInsets.only(bottom: 16),
                    decoration: BoxDecoration(
                      color: AppColors.error.withValues(alpha: 0.12),
                      borderRadius: AppDimensions.roundedMedium,
                      border: Border.all(color: AppColors.error.withValues(alpha: 0.4)),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.error_outline, color: AppColors.error, size: 20),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            _errorMessage!,
                            style: AppTextStyles.body(color: AppColors.error),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],

                // 1. Leave Type Selector
                Text(
                  'LEAVE TYPE',
                  style: AppTextStyles.caption(
                    color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
                    weight: FontWeight.w700,
                    uppercase: true,
                  ),
                ),
                const SizedBox(height: 8),

                // Leave Type Cards (Grid / Wrap)
                LayoutBuilder(
                  builder: (context, constraints) {
                    final itemWidth = isMobile
                        ? (constraints.maxWidth - 8) / 2
                        : (constraints.maxWidth - 16) / 3;

                    return Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: AppConstants.adminLeaveTypes.map((type) {
                        final isSelected = _selectedLeaveType == type;
                        final color = _getColorForType(type);
                        final icon = _getIconForType(type);
                        final subtitle = _getSubtitleForType(type);

                        return InkWell(
                          onTap: _isLoading ? null : () => _onLeaveTypeSelected(type),
                          borderRadius: AppDimensions.roundedMedium,
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 150),
                            width: itemWidth,
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                            decoration: BoxDecoration(
                              color: isSelected
                                  ? color.withValues(alpha: isDark ? 0.20 : 0.12)
                                  : (isDark ? const Color(0xFF131A29) : const Color(0xFFF8FAFC)),
                              borderRadius: AppDimensions.roundedMedium,
                              border: Border.all(
                                color: isSelected ? color : border,
                                width: isSelected ? 2.0 : 1.0,
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Icon(icon, color: isSelected ? color : (isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary), size: 18),
                                    const Spacer(),
                                    if (isSelected)
                                      Icon(Icons.check_circle_rounded, color: color, size: 16),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  type,
                                  style: AppTextStyles.body(
                                    color: isSelected ? (isDark ? Colors.white : color) : (isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary),
                                    weight: isSelected ? FontWeight.w700 : FontWeight.w600,
                                  ).copyWith(fontSize: 12.5),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  subtitle,
                                  style: AppTextStyles.caption(
                                    color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
                                  ).copyWith(fontSize: 10.5),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ],
                            ),
                          ),
                        );
                      }).toList(),
                    );
                  },
                ),

                const SizedBox(height: 18),

                // Custom Leave Name Field (Conditional)
                if (_selectedLeaveType == AppConstants.leaveTypeCustomLeave) ...[
                  Text(
                    'CUSTOM LEAVE NAME',
                    style: AppTextStyles.caption(
                      color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
                      weight: FontWeight.w700,
                      uppercase: true,
                    ),
                  ),
                  const SizedBox(height: 6),
                  TextFormField(
                    controller: _customNameController,
                    decoration: InputDecoration(
                      hintText: 'e.g. Annual Sports Day, Founder\'s Day',
                      hintStyle: AppTextStyles.body(color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted),
                      filled: true,
                      fillColor: isDark ? const Color(0xFF131A29) : const Color(0xFFF8FAFC),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                      border: OutlineInputBorder(
                        borderRadius: AppDimensions.roundedMedium,
                        borderSide: BorderSide(color: border),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: AppDimensions.roundedMedium,
                        borderSide: BorderSide(color: border),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: AppDimensions.roundedMedium,
                        borderSide: const BorderSide(color: AppColors.customLeave, width: 2),
                      ),
                    ),
                    style: AppTextStyles.body(
                      color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
                    ),
                    validator: (val) {
                      if (_selectedLeaveType == AppConstants.leaveTypeCustomLeave &&
                          (val == null || val.trim().isEmpty)) {
                        return 'Please enter a name for the custom leave.';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 16),
                ],

                // 2. Selected Dates Section (Multi-date support)
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'APPLICABLE DATES (${_selectedDates.length})',
                      style: AppTextStyles.caption(
                        color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
                        weight: FontWeight.w700,
                        uppercase: true,
                      ),
                    ),
                    TextButton.icon(
                      icon: const Icon(Icons.add, size: 16, color: AppColors.primary),
                      label: Text(
                        'Add Date',
                        style: AppTextStyles.caption(
                          color: AppColors.primary,
                          weight: FontWeight.w700,
                        ),
                      ),
                      onPressed: _isLoading ? null : _pickAdditionalDate,
                    ),
                  ],
                ),
                const SizedBox(height: 6),

                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: isDark ? const Color(0xFF131A29) : const Color(0xFFF8FAFC),
                    borderRadius: AppDimensions.roundedMedium,
                    border: Border.all(color: border),
                  ),
                  child: _selectedDates.isEmpty
                      ? Center(
                          child: Text(
                            'No dates selected. Click "Add Date" to select.',
                            style: AppTextStyles.caption(
                              color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
                            ),
                          ),
                        )
                      : Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          children: _selectedDates.map((dt) {
                            final label = DateFormat('EEE, dd MMM yyyy').format(dt);
                            return Chip(
                              label: Text(
                                label,
                                style: AppTextStyles.caption(
                                  color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
                                  weight: FontWeight.w600,
                                ),
                              ),
                              backgroundColor: _getColorForType(_selectedLeaveType).withValues(alpha: 0.15),
                              shape: RoundedRectangleBorder(
                                borderRadius: AppDimensions.roundedSmall,
                                side: BorderSide(
                                  color: _getColorForType(_selectedLeaveType).withValues(alpha: 0.35),
                                ),
                              ),
                              deleteIcon: const Icon(Icons.close, size: 15),
                              deleteIconColor: isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary,
                              onDeleted: _isLoading ? null : () => _removeDate(dt),
                            );
                          }).toList(),
                        ),
                ),

                const SizedBox(height: 16),

                // 3. Message / Announcement / Reason Field
                Text(
                  'REASON / ANNOUNCEMENT MESSAGE',
                  style: AppTextStyles.caption(
                    color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
                    weight: FontWeight.w700,
                    uppercase: true,
                  ),
                ),
                const SizedBox(height: 6),
                TextFormField(
                  controller: _messageController,
                  maxLines: 3,
                  maxLength: 300,
                  decoration: InputDecoration(
                    hintText: 'Enter a detailed reason or message for employees (e.g. Office closed for Diwali festival celebration. Wishing you and your family a joyful holiday!)...',
                    hintStyle: AppTextStyles.body(color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted).copyWith(fontSize: 13),
                    filled: true,
                    fillColor: isDark ? const Color(0xFF131A29) : const Color(0xFFF8FAFC),
                    contentPadding: const EdgeInsets.all(12),
                    border: OutlineInputBorder(
                      borderRadius: AppDimensions.roundedMedium,
                      borderSide: BorderSide(color: border),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: AppDimensions.roundedMedium,
                      borderSide: BorderSide(color: border),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: AppDimensions.roundedMedium,
                      borderSide: BorderSide(color: _getColorForType(_selectedLeaveType), width: 2),
                    ),
                  ),
                  style: AppTextStyles.body(
                    color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
                  ),
                  validator: (val) {
                    if (val == null || val.trim().isEmpty) {
                      return 'Please enter a reason or announcement message.';
                    }
                    if (val.trim().length < 5) {
                      return 'Message must be at least 5 characters.';
                    }
                    return null;
                  },
                ),

                const SizedBox(height: 12),

                // 4. Policy Notice (Absence exemption)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(
                    color: doesNotCountAsAbsence
                        ? AppColors.success.withValues(alpha: 0.10)
                        : AppColors.info.withValues(alpha: 0.10),
                    borderRadius: AppDimensions.roundedMedium,
                    border: Border.all(
                      color: doesNotCountAsAbsence
                          ? AppColors.success.withValues(alpha: 0.3)
                          : AppColors.info.withValues(alpha: 0.3),
                    ),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        doesNotCountAsAbsence ? Icons.check_circle_outline : Icons.info_outline,
                        color: doesNotCountAsAbsence ? AppColors.success : AppColors.info,
                        size: 18,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          doesNotCountAsAbsence
                              ? 'Automatic Exemption: $_selectedLeaveType dates will NOT be counted as employee absences in reports, attendance records, or scorecards.'
                              : 'Real-time Sync: This leave and announcement will immediately sync to all employee attendance apps.',
                          style: AppTextStyles.caption(
                            color: isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary,
                            weight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 14),

                // Admin Attribution Banner
                Row(
                  children: [
                    Icon(Icons.shield_outlined, size: 14, color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'Admin: ${widget.currentUser?.name ?? "Admin"} (${widget.currentUser?.employeeId ?? widget.currentUser?.email ?? "DOTSHOT"})',
                        style: AppTextStyles.caption(
                          color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 20),
                const Divider(height: 1),
                const SizedBox(height: 16),

                // Actions: Cancel & Save
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary,
                        side: BorderSide(color: border),
                        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                        shape: RoundedRectangleBorder(borderRadius: AppDimensions.roundedMedium),
                      ),
                      onPressed: _isLoading ? null : () => Navigator.of(context).pop(),
                      child: const Text('Cancel'),
                    ),
                    const SizedBox(width: 12),
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _getColorForType(_selectedLeaveType),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                        shape: RoundedRectangleBorder(borderRadius: AppDimensions.roundedMedium),
                        elevation: 2,
                      ),
                      onPressed: _isLoading ? null : _save,
                      child: _isLoading
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                            )
                          : Text(
                              isEdit ? 'Update Details' : 'Publish Leave',
                              style: AppTextStyles.body(color: Colors.white, weight: FontWeight.w700),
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
}
