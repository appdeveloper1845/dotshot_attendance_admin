import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_dimensions.dart';
import '../../../app/theme/app_text_styles.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/services/auth_service.dart';
import '../../../core/services/storage_service.dart';
import '../../../models/user_model.dart';
import '../../../widgets/common/employee_avatar.dart';

class EditProfileScreen extends StatefulWidget {
  final AuthService authService;
  final UserModel currentUser;

  const EditProfileScreen({
    super.key,
    required this.authService,
    required this.currentUser,
  });

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  final _formKey = GlobalKey<FormState>();

  late final TextEditingController _nameController;
  late final TextEditingController _phoneController;
  late final TextEditingController _designationController;
  late String _selectedDepartment;
  Uint8List? _pickedBytes;
  String? _newAvatarPath;
  bool _isLoading = false;

  final ImagePicker _picker = ImagePicker();

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.currentUser.name);
    _phoneController = TextEditingController(text: widget.currentUser.phoneNumber);
    _designationController = TextEditingController(text: widget.currentUser.designation);
    _selectedDepartment = widget.currentUser.department;
    _newAvatarPath = widget.currentUser.avatarPath;

    final validDepts = AppConstants.departments.where((d) => d != 'All Departments');
    if (!validDepts.contains(_selectedDepartment)) {
      _selectedDepartment = 'Development';
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _designationController.dispose();
    super.dispose();
  }

  Future<void> _pickImage() async {
    try {
      final XFile? image = await _picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 600,
        maxHeight: 600,
        imageQuality: 85,
      );

      if (image != null) {
        final bytes = await image.readAsBytes();
        setState(() {
          _pickedBytes = bytes;
          _newAvatarPath = image.path;
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppColors.error,
            content: Text(
              'Could not load image: ${e.toString()}',
              style: AppTextStyles.body(color: Colors.white),
            ),
          ),
        );
      }
    }
  }

  Future<void> _saveProfile() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isLoading = true);

    try {
      String? uploadedUrl = widget.currentUser.avatarPath;
      if (_pickedBytes != null) {
        try {
          uploadedUrl = await StorageService().uploadProfileImage(
            uid: widget.currentUser.id,
            bytes: _pickedBytes!,
          );
        } catch (storageErr) {
          debugPrint('[EditProfileScreen] Storage upload error: $storageErr');
          if (mounted) {
            setState(() => _isLoading = false);
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                backgroundColor: AppColors.error,
                content: Text(
                  'Failed to upload image to Firebase Storage: $storageErr',
                  style: AppTextStyles.body(color: Colors.white),
                ),
              ),
            );
          }
          return;
        }
      }

      final updatedName = _nameController.text.trim();
      final updatedUser = widget.currentUser.copyWith(
        name: updatedName,
        phoneNumber: _phoneController.text.trim(),
        department: _selectedDepartment,
        designation: _designationController.text.trim(),
        avatarPath: uploadedUrl,
        initials: UserModel.generateInitials(updatedName),
      );

      await widget.authService.updateProfile(updatedUser);

      if (mounted) {
        final messenger = ScaffoldMessenger.of(context);
        Navigator.pop(context);
        messenger.showSnackBar(
          SnackBar(
            backgroundColor: AppColors.success,
            behavior: SnackBarBehavior.floating,
            duration: const Duration(seconds: 2),
            shape: RoundedRectangleBorder(
              borderRadius: AppDimensions.roundedMedium,
            ),
            content: Row(
              children: [
                const Icon(Icons.check_circle, color: Colors.white, size: 20),
                const SizedBox(width: 10),
                Text(
                  'Profile updated successfully!',
                  style: AppTextStyles.body(color: Colors.white, weight: FontWeight.w600),
                ),
              ],
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppColors.error,
            content: Text(
              'Error updating profile: $e',
              style: AppTextStyles.body(color: Colors.white),
            ),
          ),
        );
      }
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
        _nameController.text.isNotEmpty
            ? _nameController.text
            : widget.currentUser.name,
      ),
      photoUrl: _newAvatarPath,
      size: size,
      isCircle: true,
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = isDark ? AppColors.darkCard : AppColors.lightCard;
    final border = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    final departments = AppConstants.departments
        .where((d) => d != 'All Departments')
        .toList();

    return Scaffold(
      backgroundColor: isDark ? AppColors.darkBackground : AppColors.lightBackground,
      appBar: AppBar(
        backgroundColor: isDark ? AppColors.darkBackground : AppColors.lightBackground,
        elevation: 0,
        leading: IconButton(
          icon: Icon(
            Icons.arrow_back,
            color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
          ),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          'Edit Profile',
          style: AppTextStyles.h2(
            color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
          ),
        ),
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
            child: Container(
              constraints: const BoxConstraints(maxWidth: 580),
              padding: const EdgeInsets.all(28),
              decoration: BoxDecoration(
                color: cardBg,
                borderRadius: AppDimensions.roundedLarge,
                border: Border.all(color: border, width: 1),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: isDark ? 0.25 : 0.06),
                    blurRadius: 18,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Avatar Editor Section
                    Center(
                      child: Stack(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(3),
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(color: AppColors.primary, width: 2.5),
                              boxShadow: [
                                BoxShadow(
                                  color: AppColors.primary.withValues(alpha: 0.35),
                                  blurRadius: 12,
                                  offset: const Offset(0, 3),
                                ),
                              ],
                            ),
                            child: _buildAvatarPreview(96),
                          ),
                          Positioned(
                            bottom: 0,
                            right: 0,
                            child: Tooltip(
                              message: 'Select photo from gallery',
                              child: GestureDetector(
                                onTap: _pickImage,
                                child: Container(
                                  width: 34,
                                  height: 34,
                                  decoration: const BoxDecoration(
                                    color: AppColors.primary,
                                    shape: BoxShape.circle,
                                    boxShadow: [
                                      BoxShadow(
                                        color: Colors.black26,
                                        blurRadius: 6,
                                        offset: Offset(0, 2),
                                      ),
                                    ],
                                  ),
                                  child: const Icon(
                                    Icons.camera_alt,
                                    color: Colors.white,
                                    size: 18,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                    Center(
                      child: TextButton.icon(
                        onPressed: _pickImage,
                        icon: const Icon(Icons.photo_library_outlined, size: 16, color: AppColors.primary),
                        label: Text(
                          'Upload Profile Picture',
                          style: AppTextStyles.caption(
                            color: AppColors.primary,
                            weight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),

                    const SizedBox(height: 24),
                    const Divider(height: 1),
                    const SizedBox(height: 24),

                    // Full Name Field
                    Text(
                      'Full Name',
                      style: AppTextStyles.bodyMedium(
                        color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
                        weight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextFormField(
                      controller: _nameController,
                      style: AppTextStyles.body(
                        color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
                      ),
                      decoration: const InputDecoration(
                        hintText: 'Enter full name',
                        prefixIcon: Icon(Icons.person_outline, size: 20),
                      ),
                      validator: (val) {
                        if (val == null || val.trim().isEmpty) {
                          return 'Full name cannot be empty';
                        }
                        return null;
                      },
                    ),

                    const SizedBox(height: 18),

                    // Phone Number Field
                    Text(
                      'Phone Number',
                      style: AppTextStyles.bodyMedium(
                        color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
                        weight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextFormField(
                      controller: _phoneController,
                      keyboardType: TextInputType.phone,
                      style: AppTextStyles.body(
                        color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
                      ),
                      decoration: const InputDecoration(
                        hintText: 'Enter phone number',
                        prefixIcon: Icon(Icons.phone_outlined, size: 20),
                      ),
                      validator: (val) {
                        if (val == null || val.trim().isEmpty) {
                          return 'Phone number cannot be empty';
                        }
                        return null;
                      },
                    ),

                    const SizedBox(height: 18),

                    // Department Field
                    Text(
                      'Department',
                      style: AppTextStyles.bodyMedium(
                        color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
                        weight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 8),
                    DropdownButtonFormField<String>(
                      initialValue: departments.contains(_selectedDepartment) ? _selectedDepartment : departments.first,
                      dropdownColor: isDark ? AppColors.darkCard : AppColors.lightCard,
                      decoration: const InputDecoration(
                        prefixIcon: Icon(Icons.business_outlined, size: 20),
                      ),
                      style: AppTextStyles.body(
                        color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
                      ),
                      items: departments.map((dept) {
                        return DropdownMenuItem(
                          value: dept,
                          child: Text(dept),
                        );
                      }).toList(),
                      onChanged: (val) {
                        if (val != null) {
                          setState(() => _selectedDepartment = val);
                        }
                      },
                    ),

                    const SizedBox(height: 18),

                    // Designation Field
                    Text(
                      'Designation / Title',
                      style: AppTextStyles.bodyMedium(
                        color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
                        weight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextFormField(
                      controller: _designationController,
                      style: AppTextStyles.body(
                        color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
                      ),
                      decoration: const InputDecoration(
                        hintText: 'e.g. Super Admin, Operations Manager',
                        prefixIcon: Icon(Icons.work_outline, size: 20),
                      ),
                      validator: (val) {
                        if (val == null || val.trim().isEmpty) {
                          return 'Designation cannot be empty';
                        }
                        return null;
                      },
                    ),

                    const SizedBox(height: 18),

                    // Read-only Info: Email & Employee ID
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: isDark ? AppColors.darkBackground : const Color(0xFFF1F5F9),
                        borderRadius: AppDimensions.roundedMedium,
                        border: Border.all(color: border),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.lock_outline, size: 18, color: AppColors.primary),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Employee ID: ${widget.currentUser.employeeId} • ${widget.currentUser.email}',
                                  style: AppTextStyles.caption(
                                    color: isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary,
                                    weight: FontWeight.w600,
                                  ),
                                ),
                                Text(
                                  'Official identifier & email are managed by root system administrator.',
                                  style: AppTextStyles.caption(
                                    color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 28),

                    // Buttons: Cancel & Save Changes
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: _isLoading ? null : () => Navigator.pop(context),
                            style: OutlinedButton.styleFrom(
                              side: BorderSide(color: border),
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              shape: RoundedRectangleBorder(
                                borderRadius: AppDimensions.roundedMedium,
                              ),
                            ),
                            child: Text(
                              'Cancel',
                              style: AppTextStyles.button(
                                color: isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: ElevatedButton(
                            onPressed: _isLoading ? null : _saveProfile,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.primary,
                              foregroundColor: Colors.white,
                              elevation: 0,
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              shape: RoundedRectangleBorder(
                                borderRadius: AppDimensions.roundedMedium,
                              ),
                            ),
                            child: _isLoading
                                ? const SizedBox(
                                    height: 20,
                                    width: 20,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                                    ),
                                  )
                                : Text(
                                    'Save Changes',
                                    style: AppTextStyles.button(color: Colors.white),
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
        ),
      ),
    );
  }
}
