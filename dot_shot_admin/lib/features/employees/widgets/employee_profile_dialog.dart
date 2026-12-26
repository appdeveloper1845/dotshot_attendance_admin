import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import '../../../core/services/logger_service.dart';
import '../../../core/services/storage_service.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_dimensions.dart';
import '../../../app/theme/app_text_styles.dart';
import '../../../core/constants/app_constants.dart';
import '../../../models/employee.dart';
import '../../../widgets/common/action_button.dart';
import '../../../widgets/common/employee_avatar.dart';
import '../../../widgets/common/shimmer_loading.dart';
import '../../../widgets/common/status_badge.dart';

class EmployeeProfileDialog extends StatelessWidget {
  final Employee employee;
  final ValueChanged<Employee> onUpdate;
  final VoidCallback onToggleStatus;
  final VoidCallback onDelete;
  final bool canEdit;
  final bool canManageRoles;
  final bool canDelete;
  final bool isLoading;

  const EmployeeProfileDialog({
    super.key,
    required this.employee,
    required this.onUpdate,
    required this.onToggleStatus,
    required this.onDelete,
    this.canEdit = true,
    this.canManageRoles = false,
    this.canDelete = true,
    this.isLoading = false,
  });

  void _openEditDialog(BuildContext context) {
    Navigator.of(context).pop();
    showDialog(
      context: context,
      builder: (ctx) => _EditEmployeeDialog(
        employee: employee,
        canManageRoles: canManageRoles,
        onSave: onUpdate,
      ),
    );
  }

  void _confirmDelete(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: isDark ? AppColors.darkCard : AppColors.lightCard,
        shape: RoundedRectangleBorder(
          borderRadius: AppDimensions.roundedLarge,
          side: BorderSide(
            color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
            width: 1,
          ),
        ),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: AppColors.error.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Icon(Icons.delete_forever_outlined, color: AppColors.error, size: 20),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                'Delete Employee Record',
                style: AppTextStyles.h3(
                  color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
                ),
              ),
            ),
          ],
        ),
        content: Text(
          'Are you sure you want to permanently remove ${employee.name} (${employee.id}) from the employee directory? All historical records will remain archived.',
          style: AppTextStyles.body(
            color: isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary,
          ),
        ),
        actionsPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
        actions: [
          ActionButton(
            text: 'Cancel',
            variant: ButtonVariant.ghost,
            onPressed: () => Navigator.of(ctx).pop(),
          ),
          const SizedBox(width: 8),
          ActionButton(
            text: 'Delete Record',
            variant: ButtonVariant.danger,
            icon: Icons.delete_outline,
            onPressed: () {
              Navigator.of(ctx).pop();
              Navigator.of(context).pop();
              onDelete();
            },
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (isLoading) {
      return const EmployeeProfileDialogSkeleton();
    }

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = isDark ? AppColors.darkCard : AppColors.lightCard;
    final border = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    final sectionBg = isDark ? const Color(0xFF111928) : const Color(0xFFF8FAFC);

    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      backgroundColor: cardBg,
      elevation: 16,
      shape: RoundedRectangleBorder(
        borderRadius: AppDimensions.roundedLarge,
        side: BorderSide(color: border, width: 1),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final dialogWidth = constraints.maxWidth.clamp(0.0, 580.0);
          final isCompact = dialogWidth < 500;
          final contentPadding = isCompact
              ? AppDimensions.space16
              : AppDimensions.space24;
          final maxDialogHeight = MediaQuery.sizeOf(context).height - 48;

          return SizedBox(
            width: dialogWidth,
            child: ConstrainedBox(
              constraints: BoxConstraints(maxHeight: maxDialogHeight),
              child: SingleChildScrollView(
                physics: const ClampingScrollPhysics(),
                padding: EdgeInsets.all(contentPadding),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Top Hero Profile Header Card
                    Container(
                      padding: EdgeInsets.all(isCompact ? 14 : 16),
                      decoration: BoxDecoration(
                        color: sectionBg,
                        borderRadius: AppDimensions.roundedMedium,
                        border: Border.all(color: border, width: 1),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Avatar
                          EmployeeAvatar(
                            initials: employee.initials,
                            photoUrl: employee.photoUrl,
                            size: isCompact ? 50 : 60,
                            borderRadius: AppDimensions.roundedMedium,
                          ),
                          const SizedBox(width: 14),

                          // Name, designation & badges
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        employee.name,
                                        style: AppTextStyles.h2(
                                          color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
                                        ),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 3),
                                Row(
                                  children: [
                                    Icon(
                                      Icons.work_outline_rounded,
                                      size: 14,
                                      color: isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary,
                                    ),
                                    const SizedBox(width: 4),
                                    Expanded(
                                      child: Text(
                                        '${employee.designation} · ${employee.department}',
                                        style: AppTextStyles.bodySmall(
                                          color: isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary,
                                          weight: FontWeight.w500,
                                        ),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 8),

                                // Tag Badges: Role, Status, ID
                                Wrap(
                                  spacing: 6,
                                  runSpacing: 6,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  children: [
                                    // Role Badge
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                      decoration: BoxDecoration(
                                        color: AppColors.primary.withValues(alpha: 0.15),
                                        borderRadius: BorderRadius.circular(6),
                                        border: Border.all(
                                          color: AppColors.primary.withValues(alpha: 0.3),
                                          width: 0.8,
                                        ),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(
                                            Icons.admin_panel_settings_outlined,
                                            size: 12,
                                            color: AppColors.primary,
                                          ),
                                          const SizedBox(width: 4),
                                          Text(
                                            employee.role.toUpperCase(),
                                            style: AppTextStyles.caption(
                                              color: AppColors.primary,
                                              weight: FontWeight.w700,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),

                                    // Status Badge
                                    StatusBadge.fromStatus(employee.status),

                                    // Employee ID Pill
                                    InkWell(
                                      onTap: () {
                                        Clipboard.setData(ClipboardData(text: employee.id));
                                        ScaffoldMessenger.of(context).showSnackBar(
                                          SnackBar(
                                            content: Text('Copied ID: ${employee.id}'),
                                            duration: const Duration(seconds: 1),
                                            backgroundColor: AppColors.primary,
                                          ),
                                        );
                                      },
                                      borderRadius: BorderRadius.circular(6),
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                                        decoration: BoxDecoration(
                                          color: isDark ? const Color(0xFF1E293B) : const Color(0xFFE2E8F0),
                                          borderRadius: BorderRadius.circular(6),
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Icon(
                                              Icons.badge_outlined,
                                              size: 12,
                                              color: isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary,
                                            ),
                                            const SizedBox(width: 4),
                                            Text(
                                              employee.id,
                                              style: AppTextStyles.caption(
                                                color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
                                                weight: FontWeight.w600,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),

                          const SizedBox(width: 8),

                          // Close button
                          IconButton(
                            icon: const Icon(Icons.close, size: 20),
                            color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
                            onPressed: () => Navigator.of(context).pop(),
                            splashRadius: 18,
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints(),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 18),

                    // Section 1: Contact Information
                    _buildSectionHeader(
                      icon: Icons.contact_mail_outlined,
                      title: 'Contact Information',
                      isDark: isDark,
                    ),
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: sectionBg,
                        borderRadius: AppDimensions.roundedMedium,
                        border: Border.all(color: border, width: 1),
                      ),
                      child: Column(
                        children: [
                          _buildDetailRow(
                            isCompact: isCompact,
                            firstItem: _DetailItem(
                              icon: Icons.alternate_email_rounded,
                              label: 'Work Email',
                              value: employee.email,
                              isDark: isDark,
                            ),
                            secondItem: _DetailItem(
                              icon: Icons.phone_outlined,
                              label: 'Mobile Phone',
                              value: employee.phoneNumber.isNotEmpty ? employee.phoneNumber : 'Not provided',
                              isDark: isDark,
                            ),
                          ),
                          const SizedBox(height: 10),
                          _buildDetailRow(
                            isCompact: isCompact,
                            firstItem: _DetailItem(
                              icon: Icons.cake_outlined,
                              label: 'Date of Birth',
                              value: employee.birthday.isNotEmpty ? employee.birthday : 'N/A',
                              isDark: isDark,
                            ),
                            secondItem: _DetailItem(
                              icon: Icons.calendar_month_outlined,
                              label: 'Joining Date',
                              value: employee.joiningDate,
                              isDark: isDark,
                            ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 16),

                    // Section 2: Department & Biometrics
                    _buildSectionHeader(
                      icon: Icons.verified_user_outlined,
                      title: 'Role & Security Settings',
                      isDark: isDark,
                    ),
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: sectionBg,
                        borderRadius: AppDimensions.roundedMedium,
                        border: Border.all(color: border, width: 1),
                      ),
                      child: Column(
                        children: [
                          _buildDetailRow(
                            isCompact: isCompact,
                            firstItem: _DetailItem(
                              icon: Icons.corporate_fare_outlined,
                              label: 'Assigned Department',
                              value: employee.department,
                              isDark: isDark,
                            ),
                            secondItem: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Icon(
                                      Icons.face_retouching_natural_rounded,
                                      size: 14,
                                      color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
                                    ),
                                    const SizedBox(width: 5),
                                    Expanded(
                                      child: Text(
                                        'Face Biometric Status',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: AppTextStyles.caption(
                                          color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
                                          weight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                StatusBadge.faceId(employee.faceIdStatus),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 14),

                    // Biometric Security Guard Banner
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      decoration: BoxDecoration(
                        color: (isDark ? const Color(0xFF101C33) : const Color(0xFFEFF6FF)),
                        borderRadius: AppDimensions.roundedMedium,
                        border: Border.all(
                          color: AppColors.info.withValues(alpha: 0.35),
                          width: 1,
                        ),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(Icons.shield_outlined, size: 16, color: AppColors.info),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Face registration status is synced from the companion employee attendance app.',
                              style: AppTextStyles.caption(
                                color: isDark ? const Color(0xFF93C5FD) : const Color(0xFF1D4ED8),
                                weight: FontWeight.w500,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 20),
                    Divider(height: 1, color: border),
                    const SizedBox(height: 16),

                    // Action Buttons Footer
                    Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (canDelete)
                              TextButton.icon(
                                style: TextButton.styleFrom(
                                  foregroundColor: AppColors.error,
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                                ),
                                icon: const Icon(Icons.delete_outline, size: 16),
                                label: const Text('Delete', style: TextStyle(fontWeight: FontWeight.w600)),
                                onPressed: () => _confirmDelete(context),
                              ),
                            if (canEdit)
                              TextButton.icon(
                                style: TextButton.styleFrom(
                                  foregroundColor: employee.isActive
                                      ? AppColors.warning
                                      : AppColors.success,
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                                ),
                                icon: Icon(
                                  employee.isActive
                                      ? Icons.pause_circle_outline_rounded
                                      : Icons.play_circle_outline_rounded,
                                  size: 16,
                                ),
                                label: Text(
                                  employee.isActive ? 'Deactivate' : 'Activate',
                                  style: const TextStyle(fontWeight: FontWeight.w600),
                                ),
                                onPressed: () {
                                  Navigator.of(context).pop();
                                  onToggleStatus();
                                },
                              ),
                          ],
                        ),
                        if (canEdit)
                          ActionButton(
                            icon: Icons.edit_outlined,
                            text: 'Edit Profile',
                            variant: ButtonVariant.primary,
                            height: 38,
                            onPressed: () => _openEditDialog(context),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildSectionHeader({
    required IconData icon,
    required String title,
    required bool isDark,
  }) {
    return Row(
      children: [
        Icon(icon, size: 14, color: AppColors.primary),
        const SizedBox(width: 6),
        Text(
          title.toUpperCase(),
          style: AppTextStyles.caption(
            color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
            weight: FontWeight.w700,
          ).copyWith(letterSpacing: 0.5),
        ),
      ],
    );
  }

  Widget _buildDetailRow({
    required bool isCompact,
    required Widget firstItem,
    required Widget secondItem,
  }) {
    if (isCompact) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          firstItem,
          const SizedBox(height: 10),
          secondItem,
        ],
      );
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: firstItem),
        const SizedBox(width: 14),
        Expanded(child: secondItem),
      ],
    );
  }
}

class _DetailItem extends StatelessWidget {
  final IconData? icon;
  final String label;
  final String value;
  final bool isDark;

  const _DetailItem({
    this.icon,
    required this.label,
    required this.value,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            if (icon != null) ...[
              Icon(
                icon,
                size: 13,
                color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
              ),
              const SizedBox(width: 4),
            ],
            Expanded(
              child: Text(
                label,
                style: AppTextStyles.caption(
                  color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
                  weight: FontWeight.w600,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        const SizedBox(height: 3),
        Text(
          value,
          style: AppTextStyles.body(
            color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
            weight: FontWeight.w500,
          ),
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
      ],
    );
  }
}

class _EditEmployeeDialog extends StatefulWidget {
  final Employee employee;
  final bool canManageRoles;
  final ValueChanged<Employee> onSave;

  const _EditEmployeeDialog({
    required this.employee,
    required this.canManageRoles,
    required this.onSave,
  });

  @override
  State<_EditEmployeeDialog> createState() => _EditEmployeeDialogState();
}

class _EditEmployeeDialogState extends State<_EditEmployeeDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _phoneController;
  late final TextEditingController _designationController;
  late String _selectedDepartment;
  late String _selectedRole;
  late final List<String> _departmentOptions;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.employee.name);
    _phoneController = TextEditingController(text: widget.employee.phoneNumber);
    _designationController = TextEditingController(text: widget.employee.designation);
    final baseDepts = AppConstants.departments.where((d) => d != 'All Departments').toList();
    final existingDept = widget.employee.department.trim();
    if (existingDept.isNotEmpty && !baseDepts.contains(existingDept)) {
      baseDepts.add(existingDept);
    }
    _departmentOptions = baseDepts;
    _selectedDepartment = existingDept.isNotEmpty ? existingDept : 'Development';
    _selectedRole = widget.employee.role;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _designationController.dispose();
    super.dispose();
  }

  Uint8List? _pickedPhotoBytes;
  bool _isUploadingPhoto = false;

  Future<void> _pickPhoto() async {
    try {
      final picker = ImagePicker();
      final image = await picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 600,
        maxHeight: 600,
        imageQuality: 85,
      );
      if (image != null) {
        final bytes = await image.readAsBytes();
        setState(() {
          _pickedPhotoBytes = bytes;
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppColors.error,
            content: Text('Could not load photo: $e'),
          ),
        );
      }
    }
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    setState(() => _isUploadingPhoto = true);
    String? finalPhotoUrl = widget.employee.photoUrl;

    if (_pickedPhotoBytes != null) {
      try {
        final targetUid = widget.employee.uid.trim();
        if (targetUid.isEmpty) {
          throw Exception('Missing account UID for photo upload.');
        }
        finalPhotoUrl = await StorageService().uploadProfileImage(
          uid: targetUid,
          bytes: _pickedPhotoBytes!,
        );
      } catch (e) {
        LoggerService.error('EditEmployeeDialog', 'Error uploading photo', e);
        if (mounted) {
          setState(() => _isUploadingPhoto = false);
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              backgroundColor: AppColors.error,
              content: Text('Failed to upload image to Firebase Storage: $e'),
            ),
          );
        }
        return;
      }
    }

    final updated = widget.employee.copyWith(
      name: _nameController.text.trim(),
      phoneNumber: _phoneController.text.trim(),
      designation: _designationController.text.trim(),
      department: _selectedDepartment,
      role: widget.canManageRoles ? _selectedRole : widget.employee.role,
      photoUrl: finalPhotoUrl,
    );
    widget.onSave(updated);
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      backgroundColor: isDark ? AppColors.darkCard : AppColors.lightCard,
      elevation: 12,
      shape: RoundedRectangleBorder(
        borderRadius: AppDimensions.roundedLarge,
        side: BorderSide(
          color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
          width: 1,
        ),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final dialogWidth = constraints.maxWidth.clamp(0.0, 520.0);
          final isCompact = dialogWidth < 460;
          final contentPadding = isCompact
              ? AppDimensions.space16
              : AppDimensions.space24;
          final maxDialogHeight = MediaQuery.sizeOf(context).height - 48;

          return SizedBox(
            width: dialogWidth,
            child: ConstrainedBox(
              constraints: BoxConstraints(maxHeight: maxDialogHeight),
              child: SingleChildScrollView(
                physics: const ClampingScrollPhysics(),
                padding: EdgeInsets.all(contentPadding),
                child: Form(
                  key: _formKey,
                  child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: AppColors.primary.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Icon(
                            Icons.edit_note_rounded,
                            color: AppColors.primary,
                            size: 22,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Edit Employee Profile',
                                style: AppTextStyles.h2(
                                  color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'Update employment, contact, and role assignments.',
                                style: AppTextStyles.bodySmall(
                                  color: isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.close, size: 20),
                          color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
                          onPressed: () => Navigator.of(context).pop(),
                          splashRadius: 18,
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Divider(
                      height: 1,
                      color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                    ),
                    const SizedBox(height: 16),
                    Center(
                      child: Stack(
                        children: [
                          if (_pickedPhotoBytes != null)
                            ClipRRect(
                              borderRadius: BorderRadius.circular(36),
                              child: Image.memory(
                                _pickedPhotoBytes!,
                                width: 72,
                                height: 72,
                                fit: BoxFit.cover,
                              ),
                            )
                          else
                            EmployeeAvatar(
                              initials: widget.employee.initials,
                              photoUrl: widget.employee.photoUrl,
                              size: 72,
                              borderRadius: BorderRadius.circular(36),
                            ),
                          Positioned(
                            bottom: 0,
                            right: 0,
                            child: InkWell(
                              onTap: _pickPhoto,
                              borderRadius: BorderRadius.circular(16),
                              child: Container(
                                padding: const EdgeInsets.all(6),
                                decoration: BoxDecoration(
                                  color: AppColors.primary,
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: isDark ? AppColors.darkCard : Colors.white,
                                    width: 2,
                                  ),
                                ),
                                child: const Icon(
                                  Icons.camera_alt,
                                  color: Colors.white,
                                  size: 14,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 6),
                    Center(
                      child: TextButton.icon(
                        onPressed: _pickPhoto,
                        icon: const Icon(Icons.photo_library_outlined, size: 16),
                        label: Text(
                          _pickedPhotoBytes != null ? 'Change Photo' : 'Upload Photo',
                          style: AppTextStyles.caption(
                            color: AppColors.primary,
                            weight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _nameController,
                      validator: (val) => val == null || val.trim().isEmpty
                          ? 'Full name is required'
                          : null,
                      decoration: const InputDecoration(
                        labelText: 'Full Name *',
                        prefixIcon: Icon(Icons.person_outline, size: 18),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _designationController,
                      decoration: const InputDecoration(
                        labelText: 'Designation',
                        prefixIcon: Icon(Icons.work_outline, size: 18),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _phoneController,
                      keyboardType: TextInputType.phone,
                      validator: (val) {
                        if (val == null || val.trim().isEmpty) return null;
                        if (val.replaceAll(RegExp(r'\D'), '').length < 7) {
                          return 'Enter a valid phone number';
                        }
                        return null;
                      },
                      decoration: const InputDecoration(
                        labelText: 'Phone Number',
                        prefixIcon: Icon(Icons.phone_outlined, size: 18),
                      ),
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      initialValue: _selectedDepartment,
                      decoration: const InputDecoration(
                        labelText: 'Department',
                        prefixIcon: Icon(Icons.corporate_fare_outlined, size: 18),
                      ),
                      dropdownColor: isDark ? AppColors.darkCard : AppColors.lightCard,
                      items: _departmentOptions
                          .map((d) => DropdownMenuItem(value: d, child: Text(d, style: AppTextStyles.body())))
                          .toList(),
                      onChanged: (val) {
                        if (val != null) setState(() => _selectedDepartment = val);
                      },
                    ),
                    if (widget.canManageRoles) ...[
                      const SizedBox(height: 12),
                      DropdownButtonFormField<String>(
                        initialValue: _selectedRole,
                        decoration: const InputDecoration(
                          labelText: 'Role / Access Level',
                          prefixIcon: Icon(Icons.admin_panel_settings_outlined, size: 18),
                        ),
                        dropdownColor: isDark ? AppColors.darkCard : AppColors.lightCard,
                        items: [
                          DropdownMenuItem(value: 'employee', child: Text('Employee (Standard)', style: AppTextStyles.body())),
                          DropdownMenuItem(value: 'manager', child: Text('Manager (Department Access)', style: AppTextStyles.body())),
                          DropdownMenuItem(value: 'admin', child: Text('Admin (Full Access)', style: AppTextStyles.body())),
                        ],
                        onChanged: (val) {
                          if (val != null) setState(() => _selectedRole = val);
                        },
                      ),
                    ],
                    const SizedBox(height: 20),
                    Divider(
                      height: 1,
                      color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                    ),
                    const SizedBox(height: 16),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        ActionButton(
                          text: 'Cancel',
                          variant: ButtonVariant.ghost,
                          onPressed: () => Navigator.of(context).pop(),
                        ),
                        const SizedBox(width: 12),
                        ActionButton(
                          icon: Icons.check_rounded,
                          text: _isUploadingPhoto ? 'Uploading...' : 'Save Changes',
                          variant: ButtonVariant.primary,
                          onPressed: _isUploadingPhoto ? null : _submit,
                        ),
                      ],
                    ),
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
}
