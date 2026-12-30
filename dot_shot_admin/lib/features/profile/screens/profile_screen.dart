import 'package:flutter/material.dart';
import 'package:get/get.dart' hide ScreenType;
import '../../../app/routes/app_routes.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_dimensions.dart';
import '../../../app/theme/app_text_styles.dart';
import '../../../core/responsive/screen_type.dart';
import '../../../core/services/auth_service.dart';
import '../../../data/repositories/profile_data_repository.dart';
import '../../../models/user_model.dart';
import '../../../widgets/common/action_button.dart';
import '../../../widgets/common/employee_avatar.dart';
import '../controllers/profile_controller.dart';
import 'edit_profile_screen.dart';

class ProfileScreen extends StatefulWidget {
  final ProfileController? controller;
  final AuthService? authService;
  final ValueChanged<int>? onNavigateToSection;

  const ProfileScreen({
    super.key,
    this.controller,
    this.authService,
    this.onNavigateToSection,
  });

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  ProfileController? _fallbackController;

  ProfileController get _ctrl {
    if (widget.controller != null) return widget.controller!;
    if (Get.isRegistered<ProfileController>()) return ProfileController.to;
    return _fallbackController ??= ProfileController(
      repository: ProfileDataRepository(),
      authServiceOverride: widget.authService,
    );
  }

  void _showLogoutDialog(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final messenger = ScaffoldMessenger.maybeOf(context);
    final ctrl = _ctrl;

    showDialog<void>(
      context: context,
      barrierDismissible: !ctrl.isLoggingOut.value,
      builder: (dialogCtx) => Obx(() {
        final loggingOut = ctrl.isLoggingOut.value;
        return PopScope(
          canPop: !loggingOut,
          child: AlertDialog(
            backgroundColor: isDark ? AppColors.darkCard : AppColors.lightCard,
            shape: RoundedRectangleBorder(
              borderRadius: AppDimensions.roundedLarge,
              side: BorderSide(
                color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
              ),
            ),
            title: loggingOut
                ? null
                : Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: AppColors.errorTint,
                          borderRadius: AppDimensions.roundedSmall,
                        ),
                        child: const Icon(
                          Icons.logout,
                          color: AppColors.error,
                          size: 22,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'Confirm Logout',
                          style: AppTextStyles.h3(
                            color: isDark
                                ? AppColors.darkTextPrimary
                                : AppColors.lightTextPrimary,
                          ),
                        ),
                      ),
                    ],
                  ),
            content: loggingOut
                ? Padding(
                    padding: const EdgeInsets.symmetric(
                      vertical: 20,
                      horizontal: 12,
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const SizedBox(
                          width: 40,
                          height: 40,
                          child: CircularProgressIndicator(
                            strokeWidth: 3.5,
                            valueColor: AlwaysStoppedAnimation<Color>(
                              AppColors.primary,
                            ),
                          ),
                        ),
                        const SizedBox(height: 18),
                        Text(
                          'Logging out...',
                          style: AppTextStyles.body(
                            color: isDark
                                ? AppColors.darkTextPrimary
                                : AppColors.lightTextPrimary,
                          ).copyWith(fontSize: 16, fontWeight: FontWeight.w600),
                        ),
                      ],
                    ),
                  )
                : Text(
                    'Are you sure you want to end your current session? You will need to sign in again to access the admin panel.',
                    style: AppTextStyles.body(
                      color: isDark
                          ? AppColors.darkTextSecondary
                          : AppColors.lightTextSecondary,
                    ),
                  ),
            actions: loggingOut
                ? null
                : [
                    TextButton(
                      onPressed: () => Navigator.pop(dialogCtx),
                      child: Text(
                        'Cancel',
                        style: AppTextStyles.button(
                          color: isDark
                              ? AppColors.darkTextMuted
                              : AppColors.lightTextMuted,
                        ),
                      ),
                    ),
                    ElevatedButton(
                      onPressed: () async {
                        final res = await ctrl.logout();
                        if (dialogCtx.mounted &&
                            Navigator.of(dialogCtx).canPop()) {
                          Navigator.pop(dialogCtx);
                        }
                        if (!res.ok && mounted) {
                          messenger?.showSnackBar(
                            SnackBar(
                              content: Text(
                                res.message,
                                style: AppTextStyles.body(color: Colors.white),
                              ),
                              backgroundColor: AppColors.error,
                              behavior: SnackBarBehavior.floating,
                            ),
                          );
                        }
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.error,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: AppDimensions.roundedMedium,
                        ),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 10,
                        ),
                      ),
                      child: Text(
                        'Logout',
                        style: AppTextStyles.button(color: Colors.white),
                      ),
                    ),
                  ],
          ),
        );
      }),
    );
  }

  void _navigateToEditProfile(BuildContext context, UserModel user) {
    final ctrl = _ctrl;
    if (Get.key.currentState != null &&
        Get.routeTree.routes.any((r) => r.name == AppRoutes.editProfile)) {
      Get.toNamed(AppRoutes.editProfile);
      return;
    }
    Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => EditProfileScreen(
          controller: ctrl,
          currentUser: user,
        ),
      ),
    );
  }

  Widget _buildAccountTile({
    required BuildContext context,
    required IconData icon,
    required String title,
    required String description,
    required int destinationIndex,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardColor = isDark ? AppColors.darkCard : AppColors.lightCard;
    final borderColor = isDark ? AppColors.darkBorder : AppColors.lightBorder;

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: AppDimensions.roundedMedium,
          onTap: () => widget.onNavigateToSection?.call(destinationIndex),
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: cardColor,
              borderRadius: AppDimensions.roundedMedium,
              border: Border.all(color: borderColor),
            ),
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: AppColors.primary.withValues(alpha: 0.14),
                    borderRadius: AppDimensions.roundedSmall,
                  ),
                  child: Icon(icon, color: AppColors.primary, size: 20),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: AppTextStyles.bodyMedium(
                          color: isDark
                              ? AppColors.darkTextPrimary
                              : AppColors.lightTextPrimary,
                          weight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        description,
                        style: AppTextStyles.caption(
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
                Icon(
                  Icons.chevron_right,
                  color: isDark
                      ? AppColors.darkTextSecondary
                      : AppColors.lightTextSecondary,
                  size: 20,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(
    BuildContext context,
    UserModel user,
    bool isDark,
    bool isMobile,
    Widget editBtn,
    Widget logoutBtn,
  ) {
    final cardBg = isDark ? AppColors.darkCard : AppColors.lightCard;
    final border = isDark ? AppColors.darkBorder : AppColors.lightBorder;

    final avatar = Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        borderRadius: AppDimensions.roundedMedium,
        border: Border.all(color: AppColors.primary, width: 2),
      ),
      child: EmployeeAvatar(
        initials: user.initials,
        photoUrl: user.avatarPath,
        size: isMobile ? 60 : 72,
        borderRadius: BorderRadius.circular(AppDimensions.radiusMedium),
      ),
    );

    final info = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 8,
          runSpacing: 4,
          children: [
            Text(
              user.name,
              style: AppTextStyles.h1(
                color: isDark
                    ? AppColors.darkTextPrimary
                    : AppColors.lightTextPrimary,
              ).copyWith(fontSize: isMobile ? 19 : 22),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: AppColors.successTint,
                borderRadius: AppDimensions.roundedFull,
                border: Border.all(
                  color: AppColors.success.withValues(alpha: 0.4),
                ),
              ),
              child: Text(
                'Active',
                style: AppTextStyles.caption(
                  color: AppColors.success,
                  weight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          '${user.designation} • ${user.department}',
          style: AppTextStyles.bodySmall(
            color: isDark
                ? AppColors.darkTextSecondary
                : AppColors.lightTextSecondary,
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        const SizedBox(height: 6),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2.5),
          decoration: BoxDecoration(
            color: AppColors.primaryTint,
            borderRadius: AppDimensions.roundedSmall,
            border: Border.all(color: AppColors.primaryBorder),
          ),
          child: Text(
            'Employee ID: ${user.employeeId}',
            style: AppTextStyles.caption(
              color: AppColors.primary,
              weight: FontWeight.w700,
            ),
          ),
        ),
      ],
    );

    return Container(
      padding: EdgeInsets.all(isMobile ? 14 : 20),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: AppDimensions.roundedLarge,
        border: Border.all(color: border),
      ),
      child: isMobile
          ? Column(
              children: [
                Row(
                  children: [
                    avatar,
                    const SizedBox(width: 14),
                    Expanded(child: info),
                  ],
                ),
                const SizedBox(height: 14),
                const Divider(height: 1),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(child: editBtn),
                    const SizedBox(width: 10),
                    Expanded(child: logoutBtn),
                  ],
                ),
              ],
            )
          : Row(
              children: [
                avatar,
                const SizedBox(width: 18),
                Expanded(child: info),
                const SizedBox(width: 12),
                editBtn,
                const SizedBox(width: 10),
                logoutBtn,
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
      final user = ctrl.currentUser;
      if (user == null) {
        return Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text(
              'No active administrator profile available.',
              style: AppTextStyles.body(
                color: isDark
                    ? AppColors.darkTextMuted
                    : AppColors.lightTextMuted,
              ),
            ),
          ),
        );
      }

      final editBtn = ActionButton(
        icon: Icons.edit_outlined,
        text: 'Edit Profile',
        variant: ButtonVariant.primary,
        onPressed: () => _navigateToEditProfile(context, user),
      );
      final logoutBtn = OutlinedButton.icon(
        onPressed:
            ctrl.isLoggingOut.value ? null : () => _showLogoutDialog(context),
        icon: const Icon(Icons.logout, size: 18, color: AppColors.error),
        label: Text(
          'Logout',
          style: AppTextStyles.button(color: AppColors.error),
        ),
        style: OutlinedButton.styleFrom(
          side: BorderSide(color: AppColors.error.withValues(alpha: 0.5)),
          backgroundColor: AppColors.errorTint,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          shape: RoundedRectangleBorder(
            borderRadius: AppDimensions.roundedMedium,
          ),
        ),
      );

      final detailTiles = [
        _DetailTile(
          icon: Icons.badge_outlined,
          label: 'Employee ID',
          value: user.employeeId,
          isDark: isDark,
        ),
        _DetailTile(
          icon: Icons.email_outlined,
          label: 'Work Email',
          value: user.email,
          isDark: isDark,
        ),
        _DetailTile(
          icon: Icons.phone_outlined,
          label: 'Phone Number',
          value: user.phoneNumber,
          isDark: isDark,
        ),
        _DetailTile(
          icon: Icons.business_outlined,
          label: 'Department',
          value: user.department,
          isDark: isDark,
        ),
        _DetailTile(
          icon: Icons.work_outline,
          label: 'Designation',
          value: user.designation,
          isDark: isDark,
        ),
        _DetailTile(
          icon: Icons.calendar_today_outlined,
          label: 'Date of Joining',
          value: user.joiningDate,
          isDark: isDark,
        ),
      ];

      return SingleChildScrollView(
        padding: EdgeInsets.symmetric(
          horizontal: isMobile ? 12 : 24,
          vertical: isMobile ? 14 : 20,
        ),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1240),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildHeader(context, user, isDark, isMobile, editBtn, logoutBtn),
                const SizedBox(height: 18),
                Text(
                  'Requests & Approvals',
                  style: AppTextStyles.h2(
                    color: isDark
                        ? AppColors.darkTextPrimary
                        : AppColors.lightTextPrimary,
                  ),
                ),
                const SizedBox(height: 10),
                if (isMobile) ...[
                  _buildAccountTile(
                    context: context,
                    icon: Icons.description_outlined,
                    title: 'Leave Requests',
                    description: 'Review and manage leave applications',
                    destinationIndex: 3,
                  ),
                  _buildAccountTile(
                    context: context,
                    icon: Icons.schedule_outlined,
                    title: 'Late Arrivals',
                    description: 'Review employee late-arrival messages',
                    destinationIndex: 10,
                  ),
                  _buildAccountTile(
                    context: context,
                    icon: Icons.assignment_outlined,
                    title: 'EOD Reports',
                    description: 'Daily reports and progress updates',
                    destinationIndex: 5,
                  ),
                ] else
                  Row(
                    children: [
                      Expanded(
                        child: _buildAccountTile(
                          context: context,
                          icon: Icons.description_outlined,
                          title: 'Leave Requests',
                          description: 'Review and manage leave applications',
                          destinationIndex: 3,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _buildAccountTile(
                          context: context,
                          icon: Icons.schedule_outlined,
                          title: 'Late Arrivals',
                          description: 'Review employee late-arrival messages',
                          destinationIndex: 10,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _buildAccountTile(
                          context: context,
                          icon: Icons.assignment_outlined,
                          title: 'EOD Reports',
                          description: 'Daily reports and progress updates',
                          destinationIndex: 5,
                        ),
                      ),
                    ],
                  ),
                const SizedBox(height: 14),
                Text(
                  'Preferences & System',
                  style: AppTextStyles.h2(
                    color: isDark
                        ? AppColors.darkTextPrimary
                        : AppColors.lightTextPrimary,
                  ),
                ),
                const SizedBox(height: 10),
                if (isMobile) ...[
                  _buildAccountTile(
                    context: context,
                    icon: Icons.chat_bubble_outline_rounded,
                    title: 'Messages',
                    description: 'Conversations with your team',
                    destinationIndex: 6,
                  ),
                  _buildAccountTile(
                    context: context,
                    icon: Icons.notifications_none_outlined,
                    title: 'Notifications',
                    description: 'Updates and system alerts',
                    destinationIndex: 7,
                  ),
                  _buildAccountTile(
                    context: context,
                    icon: Icons.settings_outlined,
                    title: 'Settings',
                    description: 'Manage preferences and rules',
                    destinationIndex: 8,
                  ),
                ] else
                  Row(
                    children: [
                      Expanded(
                        child: _buildAccountTile(
                          context: context,
                          icon: Icons.chat_bubble_outline_rounded,
                          title: 'Messages',
                          description: 'Conversations with your team',
                          destinationIndex: 6,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _buildAccountTile(
                          context: context,
                          icon: Icons.notifications_none_outlined,
                          title: 'Notifications',
                          description: 'Updates and system alerts',
                          destinationIndex: 7,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _buildAccountTile(
                          context: context,
                          icon: Icons.settings_outlined,
                          title: 'Settings',
                          description: 'Manage preferences and rules',
                          destinationIndex: 8,
                        ),
                      ),
                    ],
                  ),
                const SizedBox(height: 16),
                Text(
                  'Personal & Work Details',
                  style: AppTextStyles.h2(
                    color: isDark
                        ? AppColors.darkTextPrimary
                        : AppColors.lightTextPrimary,
                  ),
                ),
                const SizedBox(height: 10),
                LayoutBuilder(
                  builder: (context, constraints) {
                    if (constraints.maxWidth >= 640) {
                      return GridView.count(
                        crossAxisCount: 2,
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        crossAxisSpacing: 14,
                        mainAxisSpacing: 12,
                        childAspectRatio:
                            ((constraints.maxWidth - 14) / 2 / 78)
                                .clamp(2.8, 8.0),
                        children: detailTiles,
                      );
                    }
                    return Column(
                      children: [
                        for (int i = 0; i < detailTiles.length; i++) ...[
                          detailTiles[i],
                          if (i != detailTiles.length - 1)
                            const SizedBox(height: 10),
                        ],
                      ],
                    );
                  },
                ),
                const SizedBox(height: 20),
              ],
            ),
          ),
        ),
      );
    });
  }
}

class _DetailTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final bool isDark;

  const _DetailTile({
    required this.icon,
    required this.label,
    required this.value,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkCard : AppColors.lightCard,
        borderRadius: AppDimensions.roundedMedium,
        border: Border.all(
          color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.14),
              borderRadius: AppDimensions.roundedSmall,
            ),
            child: Icon(icon, color: AppColors.primary, size: 19),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  label,
                  style: AppTextStyles.caption(
                    color: isDark
                        ? AppColors.darkTextMuted
                        : AppColors.lightTextMuted,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: AppTextStyles.bodyMedium(
                    color: isDark
                        ? AppColors.darkTextPrimary
                        : AppColors.lightTextPrimary,
                    weight: FontWeight.w600,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
