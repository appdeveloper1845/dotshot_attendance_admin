import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_dimensions.dart';
import '../../../app/theme/app_text_styles.dart';
import '../../../core/constants/app_constants.dart';
import '../../../data/repositories/profile_data_repository.dart';
import '../../../models/user_model.dart';
import '../../../widgets/common/employee_avatar.dart';
import '../controllers/profile_controller.dart';

class EditProfileScreen extends StatefulWidget {
  final ProfileController? controller;
  final UserModel? currentUser;

  const EditProfileScreen({
    super.key,
    this.controller,
    this.currentUser,
  });

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  final ImagePicker _picker = ImagePicker();

  late final TextEditingController _nameController;
  late final TextEditingController _phoneController;
  late final TextEditingController _designationController;
  late final List<String> _departments;
  late String _selectedDepartment;
  late UserModel _user;

  Uint8List? _pickedBytes;
  String _pickedMimeType = 'image/jpeg';
  String? _inlineError;

  ProfileController get _ctrl => widget.controller ?? ProfileController.to;

  @override
  void initState() {
    super.initState();
    _user = widget.currentUser ?? _ctrl.currentUser!;
    _nameController = TextEditingController(text: _user.name);
    _phoneController = TextEditingController(text: _user.phoneNumber);
    _designationController = TextEditingController(text: _user.designation);

    final baseDepts = AppConstants.departments
        .where((d) => d != 'All Departments')
        .toList();
    // Preserve the user's actual department even if it's custom (e.g. 'Administration').
    if (_user.department.trim().isNotEmpty &&
        !baseDepts.contains(_user.department.trim())) {
      baseDepts.insert(0, _user.department.trim());
    }
    _departments = baseDepts;
    _selectedDepartment = _user.department.trim().isNotEmpty
        ? _user.department.trim()
        : _departments.first;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _designationController.dispose();
    super.dispose();
  }

  Future<void> _pickImage() async {
    setState(() => _inlineError = null);
    try {
      final XFile? image = await _picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 600,
        maxHeight: 600,
        imageQuality: 85,
      );
      if (image == null) return;
      final bytes = await image.readAsBytes();
      final mime = image.mimeType ?? 'image/jpeg';
      final validationErr = ProfileDataRepository.validateProfileImage(
        bytes: bytes,
        contentType: mime,
      );
      if (validationErr != null) {
        if (mounted) setState(() => _inlineError = validationErr);
        return;
      }
      if (mounted) {
        setState(() {
          _pickedBytes = bytes;
          _pickedMimeType = mime;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _inlineError = 'Could not load image: $e');
      }
    }
  }

  Future<void> _saveProfile() async {
    setState(() => _inlineError = null);
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final res = await _ctrl.saveProfile(
      name: _nameController.text,
      phoneNumber: _phoneController.text,
      department: _selectedDepartment,
      designation: _designationController.text,
      newImageBytes: _pickedBytes,
      imageContentType: _pickedMimeType,
    );

    if (!mounted) return;
    if (res.ok) {
      final messenger = ScaffoldMessenger.maybeOf(context);
      Navigator.of(context).pop();
      messenger?.showSnackBar(
        SnackBar(
          backgroundColor: AppColors.success,
          behavior: SnackBarBehavior.floating,
          content: Text(
            res.message,
            style: AppTextStyles.body(color: Colors.white),
          ),
        ),
      );
    } else {
      setState(() => _inlineError = res.message);
    }
  }

  Widget _buildAvatarPreview(double size) {
    if (_pickedBytes != null) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(size / 2),
        child: Image.memory(
          _pickedBytes!,
          width: size,
          height: size,
          fit: BoxFit.cover,
        ),
      );
    }
    return EmployeeAvatar(
      initials: UserModel.generateInitials(
        _nameController.text.isNotEmpty ? _nameController.text : _user.name,
      ),
      photoUrl: _user.avatarPath,
      size: size,
      isCircle: true,
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = isDark ? AppColors.darkCard : AppColors.lightCard;
    final border = isDark ? AppColors.darkBorder : AppColors.lightBorder;

    return Scaffold(
      backgroundColor:
          isDark ? AppColors.darkBackground : AppColors.lightBackground,
      appBar: AppBar(
        backgroundColor:
            isDark ? AppColors.darkBackground : AppColors.lightBackground,
        elevation: 0,
        leading: IconButton(
          icon: Icon(
            Icons.arrow_back,
            color: isDark
                ? AppColors.darkTextPrimary
                : AppColors.lightTextPrimary,
          ),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Text(
          'Edit Profile',
          style: AppTextStyles.h2(
            color: isDark
                ? AppColors.darkTextPrimary
                : AppColors.lightTextPrimary,
          ),
        ),
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
            child: Container(
              constraints: const BoxConstraints(maxWidth: 560),
              padding: const EdgeInsets.all(22),
              decoration: BoxDecoration(
                color: cardBg,
                borderRadius: AppDimensions.roundedLarge,
                border: Border.all(color: border),
              ),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Center(
                      child: Stack(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(3),
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: AppColors.primary,
                                width: 2.5,
                              ),
                            ),
                            child: _buildAvatarPreview(88),
                          ),
                          Positioned(
                            bottom: 0,
                            right: 0,
                            child: GestureDetector(
                              onTap: _pickImage,
                              child: Container(
                                width: 32,
                                height: 32,
                                decoration: const BoxDecoration(
                                  color: AppColors.primary,
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(
                                  Icons.camera_alt,
                                  color: Colors.white,
                                  size: 16,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                    Center(
                      child: TextButton.icon(
                        onPressed: _pickImage,
                        icon: const Icon(
                          Icons.photo_library_outlined,
                          size: 16,
                          color: AppColors.primary,
                        ),
                        label: Text(
                          'Upload Photo (≤ 5 MB)',
                          style: AppTextStyles.caption(
                            color: AppColors.primary,
                            weight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                    if (_inlineError != null) ...[
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: AppColors.error.withValues(alpha: 0.12),
                          borderRadius: AppDimensions.roundedSmall,
                          border: Border.all(
                            color: AppColors.error.withValues(alpha: 0.4),
                          ),
                        ),
                        child: Text(
                          _inlineError!,
                          style: AppTextStyles.caption(
                            color: AppColors.error,
                            weight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 18),
                    const Divider(height: 1),
                    const SizedBox(height: 18),
                    Text(
                      'Full Name',
                      style: AppTextStyles.bodyMedium(
                        color: isDark
                            ? AppColors.darkTextPrimary
                            : AppColors.lightTextPrimary,
                        weight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 6),
                    TextFormField(
                      controller: _nameController,
                      decoration: const InputDecoration(
                        hintText: 'Enter full name',
                        prefixIcon: Icon(Icons.person_outline, size: 20),
                      ),
                      validator: (val) => (val == null || val.trim().length < 2)
                          ? 'Full name must be at least 2 characters'
                          : null,
                    ),
                    const SizedBox(height: 14),
                    Text(
                      'Phone Number',
                      style: AppTextStyles.bodyMedium(
                        color: isDark
                            ? AppColors.darkTextPrimary
                            : AppColors.lightTextPrimary,
                        weight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 6),
                    TextFormField(
                      controller: _phoneController,
                      keyboardType: TextInputType.phone,
                      decoration: const InputDecoration(
                        hintText: 'Enter phone number',
                        prefixIcon: Icon(Icons.phone_outlined, size: 20),
                      ),
                      validator: (val) =>
                          ProfileDataRepository.validateProfileFields(
                        name: 'Valid Name',
                        phoneNumber: val ?? '',
                        department: _selectedDepartment,
                        designation: 'Admin',
                      ),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      'Department',
                      style: AppTextStyles.bodyMedium(
                        color: isDark
                            ? AppColors.darkTextPrimary
                            : AppColors.lightTextPrimary,
                        weight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 6),
                    DropdownButtonFormField<String>(
                      initialValue: _selectedDepartment,
                      isExpanded: true,
                      dropdownColor:
                          isDark ? AppColors.darkCard : AppColors.lightCard,
                      decoration: const InputDecoration(
                        prefixIcon: Icon(Icons.business_outlined, size: 20),
                      ),
                      items: _departments
                          .map((d) => DropdownMenuItem(value: d, child: Text(d)))
                          .toList(),
                      onChanged: (val) {
                        if (val != null) setState(() => _selectedDepartment = val);
                      },
                    ),
                    const SizedBox(height: 14),
                    Text(
                      'Designation / Title',
                      style: AppTextStyles.bodyMedium(
                        color: isDark
                            ? AppColors.darkTextPrimary
                            : AppColors.lightTextPrimary,
                        weight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 6),
                    TextFormField(
                      controller: _designationController,
                      decoration: const InputDecoration(
                        hintText: 'e.g. Super Admin, Operations Manager',
                        prefixIcon: Icon(Icons.work_outline, size: 20),
                      ),
                      validator: (val) => (val == null || val.trim().length < 2)
                          ? 'Designation must be at least 2 characters'
                          : null,
                    ),
                    const SizedBox(height: 16),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: isDark
                            ? AppColors.darkBackground
                            : const Color(0xFFF1F5F9),
                        borderRadius: AppDimensions.roundedMedium,
                        border: Border.all(color: border),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.lock_outline,
                            size: 18,
                            color: AppColors.primary,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'ID: ${_user.employeeId} • ${_user.email} • Role: ${_user.role}',
                                  style: AppTextStyles.caption(
                                    color: isDark
                                        ? AppColors.darkTextSecondary
                                        : AppColors.lightTextSecondary,
                                    weight: FontWeight.w600,
                                  ),
                                ),
                                Text(
                                  'Identity, email, and role cannot be changed from this form.',
                                  style: AppTextStyles.caption(
                                    color: isDark
                                        ? AppColors.darkTextMuted
                                        : AppColors.lightTextMuted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 22),
                    Obx(() {
                      final isSaving = _ctrl.isSaving.value;
                      return Row(
                        children: [
                          Expanded(
                            child: OutlinedButton(
                              onPressed: isSaving
                                  ? null
                                  : () => Navigator.of(context).pop(),
                              style: OutlinedButton.styleFrom(
                                side: BorderSide(color: border),
                                padding:
                                    const EdgeInsets.symmetric(vertical: 14),
                                shape: RoundedRectangleBorder(
                                  borderRadius: AppDimensions.roundedMedium,
                                ),
                              ),
                              child: const Text('Cancel'),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: ElevatedButton(
                              onPressed: isSaving ? null : _saveProfile,
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.primary,
                                foregroundColor: Colors.white,
                                padding:
                                    const EdgeInsets.symmetric(vertical: 14),
                                shape: RoundedRectangleBorder(
                                  borderRadius: AppDimensions.roundedMedium,
                                ),
                              ),
                              child: isSaving
                                  ? const SizedBox(
                                      height: 18,
                                      width: 18,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: Colors.white,
                                      ),
                                    )
                                  : const Text('Save Changes'),
                            ),
                          ),
                        ],
                      );
                    }),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
