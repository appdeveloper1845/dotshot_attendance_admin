import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import '../../../core/services/storage_service.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_dimensions.dart';
import '../../../app/theme/app_text_styles.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/services/firestore_service.dart';
import '../../../core/services/logger_service.dart';
import '../../../models/employee.dart';
import '../../../widgets/common/action_button.dart';
import '../../../widgets/common/employee_avatar.dart';

class AddEmployeeDialog extends StatefulWidget {
  final ValueChanged<Employee> onEmployeeAdded;

  const AddEmployeeDialog({super.key, required this.onEmployeeAdded});

  @override
  State<AddEmployeeDialog> createState() => _AddEmployeeDialogState();
}

class _AddEmployeeDialogState extends State<AddEmployeeDialog> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _phoneController = TextEditingController();
  final _designationController = TextEditingController(text: 'Software Engineer');
  late final TextEditingController _idController;

  String _selectedDept = 'Development';
  final String _faceIdStatus = 'Pending';
  String _status = 'Active';
  bool _isSubmitting = false;
  bool _idEditedManually = false;

  @override
  void initState() {
    super.initState();
    final randomNum = 100 + Random().nextInt(899);
    _idController = TextEditingController(text: 'DDEM$randomNum');
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _designationController.dispose();
    _idController.dispose();
    super.dispose();
  }

  void _onNameChanged(String val) {
    if (_idEditedManually) return;
    final initials = Employee.generateInitials(val);
    final suffix = (val.trim().hashCode.abs() % 900) + 100;
    _idController.text = 'DD$initials$suffix';
    setState(() {});
  }

  Uint8List? _pickedPhotoBytes;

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
    if (_formKey.currentState?.validate() ?? false) {
      setState(() => _isSubmitting = true);
      final name = _nameController.text.trim();
      final initials = Employee.generateInitials(name);
      final todayFormatted = FirestoreService.formatDateKey(DateTime.now());
      final empId = _idController.text.trim();

      String? uploadedPhotoUrl;
      if (_pickedPhotoBytes != null) {
        try {
          uploadedPhotoUrl = await StorageService().uploadProfileImage(
            uid: empId,
            bytes: _pickedPhotoBytes!,
          );
        } catch (e) {
          LoggerService.error('AddEmployeeDialog', 'Error uploading photo', e);
          if (mounted) {
            setState(() => _isSubmitting = false);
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

      final newEmployee = Employee(
        id: empId,
        name: name,
        email: _emailController.text.trim(),
        phoneNumber: _phoneController.text.trim(),
        department: _selectedDept,
        designation: _designationController.text.trim(),
        role: AppConstants.roleEmployee,
        joiningDate: todayFormatted,
        birthday: 'N/A',
        faceIdStatus: _faceIdStatus,
        faceRegistered: _faceIdStatus == 'Registered',
        status: _status,
        initials: initials,
        photoUrl: uploadedPhotoUrl,
        createdAt: DateTime.now(),
      );

      widget.onEmployeeAdded(newEmployee);
      if (mounted) Navigator.of(context).pop();
    }
  }

  Widget _buildFieldRow({
    required bool isCompact,
    required Widget firstField,
    required Widget secondField,
  }) {
    if (isCompact) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          firstField,
          const SizedBox(height: 14),
          secondField,
        ],
      );
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: firstField),
        const SizedBox(width: 14),
        Expanded(child: secondField),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final depts = AppConstants.departments.where((d) => d != 'All Departments').toList();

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
          final dialogWidth = constraints.maxWidth.clamp(0.0, 540.0);
          final isCompact = dialogWidth < 480;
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
                      // Header with Icon Badge
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: AppColors.primary.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: const Icon(
                              Icons.person_add_alt_1_rounded,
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
                                  'Add New Employee',
                                  style: AppTextStyles.h2(
                                    color: isDark
                                        ? AppColors.darkTextPrimary
                                        : AppColors.lightTextPrimary,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'Provision an employee profile for attendance & system access.',
                                  style: AppTextStyles.bodySmall(
                                    color: isDark
                                        ? AppColors.darkTextSecondary
                                        : AppColors.lightTextSecondary,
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

                      // Avatar Preview & Upload Button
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
                                initials: _nameController.text.trim().isNotEmpty
                                    ? Employee.generateInitials(_nameController.text)
                                    : 'EM',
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

                      // Name & Phone
                      _buildFieldRow(
                        isCompact: isCompact,
                        firstField: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Full Name *',
                              style: AppTextStyles.caption(
                                color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
                                weight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 6),
                            TextFormField(
                              controller: _nameController,
                              onChanged: _onNameChanged,
                              validator: (val) => val == null || val.trim().isEmpty ? 'Full name is required' : null,
                              decoration: const InputDecoration(
                                hintText: 'e.g. Ritik Pawar',
                                prefixIcon: Icon(Icons.person_outline, size: 18),
                              ),
                            ),
                          ],
                        ),
                        secondField: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Mobile Number',
                              style: AppTextStyles.caption(
                                color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
                                weight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 6),
                            TextFormField(
                              controller: _phoneController,
                              keyboardType: TextInputType.phone,
                              decoration: const InputDecoration(
                                hintText: '+91 98765 43210',
                                prefixIcon: Icon(Icons.phone_outlined, size: 18),
                              ),
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 14),

                      // Email & Designation
                      _buildFieldRow(
                        isCompact: isCompact,
                        firstField: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Work Email *',
                              style: AppTextStyles.caption(
                                color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
                                weight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 6),
                            TextFormField(
                              controller: _emailController,
                              keyboardType: TextInputType.emailAddress,
                              validator: (val) => val == null || !val.contains('@') ? 'Valid email required' : null,
                              decoration: const InputDecoration(
                                hintText: 'user@company.com',
                                prefixIcon: Icon(Icons.mail_outline, size: 18),
                              ),
                            ),
                          ],
                        ),
                        secondField: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Designation',
                              style: AppTextStyles.caption(
                                color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
                                weight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 6),
                            TextFormField(
                              controller: _designationController,
                              decoration: const InputDecoration(
                                hintText: 'e.g. Flutter Developer',
                                prefixIcon: Icon(Icons.work_outline, size: 18),
                              ),
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 14),

                      // Employee ID & Department
                      _buildFieldRow(
                        isCompact: isCompact,
                        firstField: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  'Employee ID *',
                                  style: AppTextStyles.caption(
                                    color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
                                    weight: FontWeight.w600,
                                  ),
                                ),
                                Text(
                                  'Auto-generated',
                                  style: AppTextStyles.caption(
                                    color: AppColors.primary,
                                    weight: FontWeight.w500,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            TextFormField(
                              controller: _idController,
                              onChanged: (_) => _idEditedManually = true,
                              validator: (val) => val == null || val.trim().isEmpty ? 'Employee ID is required' : null,
                              decoration: const InputDecoration(
                                hintText: 'DDVP212',
                                prefixIcon: Icon(Icons.badge_outlined, size: 18),
                              ),
                            ),
                          ],
                        ),
                        secondField: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Department',
                              style: AppTextStyles.caption(
                                color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
                                weight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 6),
                            DropdownButtonFormField<String>(
                              initialValue: _selectedDept,
                              decoration: const InputDecoration(
                                prefixIcon: Icon(Icons.corporate_fare_outlined, size: 18),
                              ),
                              dropdownColor: isDark ? AppColors.darkCard : AppColors.lightCard,
                              items: depts.map((d) {
                                return DropdownMenuItem(value: d, child: Text(d, style: AppTextStyles.body()));
                              }).toList(),
                              onChanged: (val) => setState(() => _selectedDept = val!),
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 14),

                      // Role Notice (always 'employee') & Status
                      _buildFieldRow(
                        isCompact: isCompact,
                        firstField: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Assigned Role',
                              style: AppTextStyles.caption(
                                color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
                                weight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                              decoration: BoxDecoration(
                                color: isDark ? AppColors.darkInputFill : AppColors.lightInputFill,
                                borderRadius: AppDimensions.roundedMedium,
                                border: Border.all(
                                  color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                                ),
                              ),
                              child: Row(
                                children: [
                                  const Icon(Icons.badge_outlined, size: 18, color: AppColors.primary),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      'Employee (Standard)',
                                      style: AppTextStyles.body(
                                        color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        secondField: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Status',
                              style: AppTextStyles.caption(
                                color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
                                weight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 6),
                            DropdownButtonFormField<String>(
                              initialValue: _status,
                              decoration: const InputDecoration(
                                prefixIcon: Icon(Icons.toggle_on_outlined, size: 18),
                              ),
                              dropdownColor: isDark ? AppColors.darkCard : AppColors.lightCard,
                              items: ['Active', 'Inactive'].map((s) {
                                return DropdownMenuItem(value: s, child: Text(s, style: AppTextStyles.body()));
                              }).toList(),
                              onChanged: (val) => setState(() => _status = val!),
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                        decoration: BoxDecoration(
                          color: isDark ? AppColors.darkInputFill : AppColors.lightInputFill,
                          borderRadius: AppDimensions.roundedMedium,
                          border: Border.all(
                            color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                          ),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Icon(Icons.info_outline, size: 15, color: AppColors.info),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Creates a directory profile only. Firebase Auth login credentials must be provisioned separately through an authorized admin process.',
                                style: AppTextStyles.caption(
                                  color: isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 20),
                      Divider(
                        height: 1,
                        color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                      ),
                      const SizedBox(height: 16),

                      // Action Buttons Footer
                      Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          ActionButton(
                            text: 'Cancel',
                            variant: ButtonVariant.ghost,
                            onPressed: _isSubmitting ? null : () => Navigator.of(context).pop(),
                          ),
                          const SizedBox(width: 12),
                          ActionButton(
                            icon: Icons.person_add_alt_1_outlined,
                            text: _isSubmitting ? 'Adding...' : 'Add Employee',
                            variant: ButtonVariant.primary,
                            onPressed: _isSubmitting ? null : _submit,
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
