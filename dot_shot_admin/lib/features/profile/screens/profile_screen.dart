import 'package:flutter/material.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_dimensions.dart';
import '../../../app/theme/app_text_styles.dart';
import '../../../core/responsive/screen_type.dart';
import '../../../core/services/auth_service.dart';
import '../../../models/user_model.dart';
import '../../../widgets/common/action_button.dart';
import '../../../widgets/common/employee_avatar.dart';
import 'edit_profile_screen.dart';

class ProfileScreen extends StatefulWidget {
  final AuthService authService;
  final ValueChanged<int>? onNavigateToSection;

  const ProfileScreen({
    super.key,
    required this.authService,
    this.onNavigateToSection,
  });

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  bool _isLoggingOut = false;

  void _showLogoutDialog() {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    showDialog(
      context: context,
      barrierDismissible: !_isLoggingOut,
      builder: (dialogCtx) {
        return StatefulBuilder(
          builder: (_, setDialogState) {
            return PopScope(
              canPop: !_isLoggingOut,
              child: AlertDialog(
                backgroundColor: isDark ? AppColors.darkCard : AppColors.lightCard,
                shape: RoundedRectangleBorder(
                  borderRadius: AppDimensions.roundedLarge,
                  side: BorderSide(
                    color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                  ),
                ),
                title: _isLoggingOut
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
                          Text(
                            'Confirm Logout',
                            style: AppTextStyles.h3(
                              color: isDark
                                  ? AppColors.darkTextPrimary
                                  : AppColors.lightTextPrimary,
                            ),
                          ),
                        ],
                      ),
                content: _isLoggingOut
                    ? Padding(
                        padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const SizedBox(
                              width: 42,
                              height: 42,
                              child: CircularProgressIndicator(
                                strokeWidth: 3.5,
                                valueColor: AlwaysStoppedAnimation<Color>(AppColors.primary),
                              ),
                            ),
                            const SizedBox(height: 20),
                            Text(
                              'Logging out...',
                              style: AppTextStyles.body(
                                color: isDark
                                    ? AppColors.darkTextPrimary
                                    : AppColors.lightTextPrimary,
                              ).copyWith(
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                              ),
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
                actions: _isLoggingOut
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
                            setDialogState(() => _isLoggingOut = true);
                            setState(() => _isLoggingOut = true);

                            try {
                              await widget.authService.logout();
                            } catch (e) {
                              if (dialogCtx.mounted && Navigator.of(dialogCtx).canPop()) {
                                Navigator.pop(dialogCtx);
                              }
                              if (mounted) {
                                setState(() => _isLoggingOut = false);
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      e.toString().replaceFirst('Exception: ', '').isNotEmpty
                                          ? e.toString().replaceFirst('Exception: ', '')
                                          : 'Logout failed. Please try again.',
                                      style: AppTextStyles.body(color: Colors.white),
                                    ),
                                    backgroundColor: AppColors.error,
                                    behavior: SnackBarBehavior.floating,
                                  ),
                                );
                              }
                              return;
                            }

                            if (dialogCtx.mounted && Navigator.of(dialogCtx).canPop()) {
                              Navigator.pop(dialogCtx);
                            }
                            if (mounted) {
                              setState(() => _isLoggingOut = false);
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
          },
        );
      },
    );
  }

  void _navigateToEditProfile(BuildContext context, UserModel user) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) =>
            EditProfileScreen(authService: widget.authService, currentUser: user),
      ),
    );
  }

  Widget _buildRequestsSection(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isMobile = ResponsiveBreakpoints.isMobile(context);
    final textColor = isDark
        ? AppColors.darkTextPrimary
        : AppColors.lightTextPrimary;
    final mutedColor = isDark
        ? AppColors.darkTextSecondary
        : AppColors.lightTextSecondary;

    final leaveTile = _buildAccountActivityTile(
      context: context,
      icon: Icons.description_outlined,
      title: 'Leave Requests',
      description: 'Review and manage leave applications',
      destinationIndex: 3,
    );
    final eodTile = _buildAccountActivityTile(
      context: context,
      icon: Icons.assignment_outlined,
      title: 'EOD Requests',
      description: 'Daily reports and progress updates',
      destinationIndex: 5,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Requests & Approvals', style: AppTextStyles.h2(color: textColor)),
        const SizedBox(height: 4),
        Text(
          'Manage employee leave applications and daily EOD progress reports',
          style: AppTextStyles.bodySmall(color: mutedColor),
        ),
        const SizedBox(height: 14),
        if (isMobile) ...[
          leaveTile,
          eodTile,
        ] else ...[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: leaveTile),
              const SizedBox(width: 14),
              Expanded(child: eodTile),
            ],
          ),
        ],
      ],
    );
  }

  Widget _buildPreferencesSection(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isMobile = ResponsiveBreakpoints.isMobile(context);
    final textColor = isDark
        ? AppColors.darkTextPrimary
        : AppColors.lightTextPrimary;
    final mutedColor = isDark
        ? AppColors.darkTextSecondary
        : AppColors.lightTextSecondary;

    final messagesTile = _buildAccountActivityTile(
      context: context,
      icon: Icons.chat_bubble_outline_rounded,
      title: 'Messages',
      description: 'Conversations with your team',
      destinationIndex: 6,
    );
    final notificationsTile = _buildAccountActivityTile(
      context: context,
      icon: Icons.notifications_none_outlined,
      title: 'Notifications',
      description: 'Updates and system alerts',
      destinationIndex: 7,
    );
    final settingsTile = _buildAccountActivityTile(
      context: context,
      icon: Icons.settings_outlined,
      title: 'Settings',
      description: 'Manage preferences and rules',
      destinationIndex: 8,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Preferences & System', style: AppTextStyles.h2(color: textColor)),
        const SizedBox(height: 4),
        Text(
          'Direct messaging, notification alerts, and system rules',
          style: AppTextStyles.bodySmall(color: mutedColor),
        ),
        const SizedBox(height: 14),
        if (isMobile) ...[
          messagesTile,
          notificationsTile,
          settingsTile,
        ] else ...[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: messagesTile),
              const SizedBox(width: 14),
              Expanded(child: notificationsTile),
              const SizedBox(width: 14),
              Expanded(child: settingsTile),
            ],
          ),
        ],
      ],
    );
  }

  Widget _buildAccountActivityTile({
    required BuildContext context,
    required IconData icon,
    required String title,
    required String description,
    required int destinationIndex,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardColor = isDark ? AppColors.darkCard : AppColors.lightCard;
    final borderColor = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    final titleColor = isDark
        ? AppColors.darkTextPrimary
        : AppColors.lightTextPrimary;
    final subtitleColor = isDark
        ? AppColors.darkTextSecondary
        : AppColors.lightTextSecondary;

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: AppDimensions.roundedMedium,
          onTap: () => widget.onNavigateToSection?.call(destinationIndex),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: cardColor,
              borderRadius: AppDimensions.roundedMedium,
              border: Border.all(color: borderColor),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: isDark ? 0.14 : 0.035),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: isDark
                        ? AppColors.primary.withValues(alpha: 0.16)
                        : AppColors.primaryTint,
                    borderRadius: AppDimensions.roundedSmall,
                  ),
                  child: Icon(icon, color: AppColors.primary, size: 21),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: AppTextStyles.bodyMedium(
                          color: titleColor,
                          weight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        description,
                        style: AppTextStyles.caption(color: subtitleColor),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Icon(Icons.chevron_right, color: subtitleColor, size: 20),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildAvatarWidget(UserModel user, double size) {
    return EmployeeAvatar(
      initials: user.initials,
      photoUrl: user.avatarPath,
      size: size,
      borderRadius: BorderRadius.circular(AppDimensions.radiusMedium),
    );
  }

  Widget _buildDesktopHeader({
    required BuildContext context,
    required UserModel user,
    required bool isDark,
    required Widget editProfileButton,
    required Widget logoutButton,
    required Color cardBg,
    required Color border,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 22),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: AppDimensions.roundedLarge,
        border: Border.all(color: border, width: 1),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(
              alpha: isDark ? 0.25 : 0.05,
            ),
            blurRadius: 16,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          // Left: Avatar with border & subtle glow
          Container(
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              shape: BoxShape.rectangle,
              borderRadius: AppDimensions.roundedMedium,
              border: Border.all(
                color: AppColors.primary,
                width: 2,
              ),
              boxShadow: [
                BoxShadow(
                  color: AppColors.primary.withValues(alpha: 0.28),
                  blurRadius: 12,
                  spreadRadius: 1,
                ),
              ],
            ),
            child: _buildAvatarWidget(user, 76),
          ),
          const SizedBox(width: 22),
          // Center/left: Name, Active Status badge, Designation/Department, Employee ID
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        user.name,
                        style: AppTextStyles.h1(
                          color: isDark
                              ? AppColors.darkTextPrimary
                              : AppColors.lightTextPrimary,
                        ).copyWith(
                          fontSize: 24,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.3,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.successTint,
                        borderRadius: AppDimensions.roundedFull,
                        border: Border.all(
                          color: AppColors.success.withValues(alpha: 0.4),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 6,
                            height: 6,
                            decoration: const BoxDecoration(
                              color: AppColors.success,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 5),
                          Text(
                            'Active Account',
                            style: AppTextStyles.caption(
                              color: AppColors.success,
                              weight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 5),
                Text(
                  '${user.designation} • ${user.department}',
                  style: AppTextStyles.body(
                    color: isDark
                        ? AppColors.darkTextSecondary
                        : AppColors.lightTextSecondary,
                    weight: FontWeight.w500,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.primaryTint,
                    borderRadius: AppDimensions.roundedSmall,
                    border: Border.all(
                      color: AppColors.primaryBorder,
                    ),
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
            ),
          ),
          const SizedBox(width: 20),
          // Right: Action buttons (Edit Profile & Logout)
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              editProfileButton,
              const SizedBox(width: 12),
              logoutButton,
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildMobileHeader({
    required BuildContext context,
    required UserModel user,
    required bool isDark,
    required Widget editProfileButton,
    required Widget logoutButton,
    required Color cardBg,
    required Color border,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: AppDimensions.roundedLarge,
        border: Border.all(color: border, width: 1),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(
              alpha: isDark ? 0.25 : 0.05,
            ),
            blurRadius: 16,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  shape: BoxShape.rectangle,
                  borderRadius: AppDimensions.roundedMedium,
                  border: Border.all(
                    color: AppColors.primary,
                    width: 2,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.primary.withValues(alpha: 0.3),
                      blurRadius: 12,
                      spreadRadius: 1,
                    ),
                  ],
                ),
                child: _buildAvatarWidget(user, 64),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      user.name,
                      style: AppTextStyles.h1(
                        color: isDark
                            ? AppColors.darkTextPrimary
                            : AppColors.lightTextPrimary,
                      ).copyWith(fontSize: 20),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Active Account',
                      style: AppTextStyles.caption(
                        color: AppColors.success,
                        weight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${user.designation} • ${user.department}',
                      style: AppTextStyles.body(
                        color: isDark
                            ? AppColors.darkTextSecondary
                            : AppColors.lightTextSecondary,
                        weight: FontWeight.w500,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 3),
                    Text(
                      user.email,
                      style: AppTextStyles.caption(
                        color: isDark
                            ? AppColors.darkTextMuted
                            : AppColors.lightTextMuted,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.primaryTint,
                        borderRadius: AppDimensions.roundedSmall,
                        border: Border.all(
                          color: AppColors.primaryBorder,
                        ),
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
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          const Divider(height: 1),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(child: editProfileButton),
              const SizedBox(width: 12),
              Expanded(child: logoutButton),
            ],
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isMobile = ResponsiveBreakpoints.isMobile(context);
    final cardBg = isDark ? AppColors.darkCard : AppColors.lightCard;
    final border = isDark ? AppColors.darkBorder : AppColors.lightBorder;

    return ListenableBuilder(
      listenable: widget.authService,
      builder: (context, _) {
        final user =
            widget.authService.currentUser ?? UserModel.defaultAdmin;
        final editProfileButton = ActionButton(
          icon: Icons.edit_outlined,
          text: 'Edit Profile',
          variant: ButtonVariant.primary,
          onPressed: () => _navigateToEditProfile(context, user),
        );
        final logoutButton = OutlinedButton.icon(
          onPressed: _isLoggingOut ? null : _showLogoutDialog,
          icon: const Icon(Icons.logout, size: 18, color: AppColors.error),
          label: Text(
            'Logout',
            style: AppTextStyles.button(color: AppColors.error),
          ),
          style: OutlinedButton.styleFrom(
            side: BorderSide(color: AppColors.error.withValues(alpha: 0.5)),
            backgroundColor: AppColors.errorTint,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            shape: RoundedRectangleBorder(
              borderRadius: AppDimensions.roundedMedium,
            ),
          ),
        );

        final mainContent = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Top Profile Card Banner
            if (isMobile)
              _buildMobileHeader(
                context: context,
                user: user,
                isDark: isDark,
                editProfileButton: editProfileButton,
                logoutButton: logoutButton,
                cardBg: cardBg,
                border: border,
              )
            else
              _buildDesktopHeader(
                context: context,
                user: user,
                isDark: isDark,
                editProfileButton: editProfileButton,
                logoutButton: logoutButton,
                cardBg: cardBg,
                border: border,
              ),

            const SizedBox(height: 20),
            _buildRequestsSection(context),
            const SizedBox(height: 18),
            _buildPreferencesSection(context),

            SizedBox(height: isMobile ? 18 : 32),

            // Section: Personal & Work Details
            Text(
              'Personal & Work Details',
              style: AppTextStyles.h2(
                color: isDark
                    ? AppColors.darkTextPrimary
                    : AppColors.lightTextPrimary,
              ).copyWith(
                fontSize: isMobile ? 18 : 20,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Official records, corporate credentials and contact information.',
              style: AppTextStyles.bodySmall(
                color: isDark
                    ? AppColors.darkTextSecondary
                    : AppColors.lightTextSecondary,
              ),
            ),

            SizedBox(height: isMobile ? 12 : 20),

            // Details Grid
            LayoutBuilder(
              builder: (context, constraints) {
                final isWide = constraints.maxWidth >= 640;
                final tiles = [
                  _ProfileDetailTile(
                    icon: Icons.badge_outlined,
                    label: 'Employee ID',
                    value: user.employeeId,
                    isDark: isDark,
                    isMobile: isMobile,
                    badgeText: 'Verified',
                    badgeColor: AppColors.success,
                  ),
                  _ProfileDetailTile(
                    icon: Icons.email_outlined,
                    label: 'Work Email Address',
                    value: user.email,
                    isDark: isDark,
                    isMobile: isMobile,
                  ),
                  _ProfileDetailTile(
                    icon: Icons.phone_outlined,
                    label: 'Phone Number',
                    value: user.phoneNumber,
                    isDark: isDark,
                    isMobile: isMobile,
                  ),
                  _ProfileDetailTile(
                    icon: Icons.business_outlined,
                    label: 'Department',
                    value: user.department,
                    isDark: isDark,
                    isMobile: isMobile,
                  ),
                  _ProfileDetailTile(
                    icon: Icons.work_outline,
                    label: 'Designation / Title',
                    value: user.designation,
                    isDark: isDark,
                    isMobile: isMobile,
                  ),
                  _ProfileDetailTile(
                    icon: Icons.calendar_today_outlined,
                    label: 'Date of Joining',
                    value: user.joiningDate,
                    isDark: isDark,
                    isMobile: isMobile,
                  ),
                ];

                if (isWide) {
                  const crossAxisSpacing = 22.0;
                  const mainAxisSpacing = 20.0;
                  final itemWidth =
                      (constraints.maxWidth - crossAxisSpacing) / 2;
                  const targetItemHeight = 84.0;
                  final aspectRatio =
                      (itemWidth / targetItemHeight).clamp(2.8, 8.0);

                  return GridView.count(
                    crossAxisCount: 2,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    crossAxisSpacing: crossAxisSpacing,
                    mainAxisSpacing: mainAxisSpacing,
                    childAspectRatio: aspectRatio,
                    children: tiles,
                  );
                } else {
                  return ListView.separated(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: tiles.length,
                    separatorBuilder: (context, index) =>
                        const SizedBox(height: 12),
                    itemBuilder: (context, index) => tiles[index],
                  );
                }
              },
            ),
          ],
        );

        return SingleChildScrollView(
          padding: EdgeInsets.symmetric(
            horizontal: isMobile ? 16 : 10,
            vertical: isMobile ? 16 : 28,
          ),
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1240),
              child: mainContent,
            ),
          ),
        );
      },
    );
  }
}

class _ProfileDetailTile extends StatefulWidget {
  final IconData icon;
  final String label;
  final String value;
  final bool isDark;
  final bool isMobile;
  final String? badgeText;
  final Color? badgeColor;

  const _ProfileDetailTile({
    required this.icon,
    required this.label,
    required this.value,
    required this.isDark,
    this.isMobile = false,
    this.badgeText,
    this.badgeColor,
  });

  @override
  State<_ProfileDetailTile> createState() => _ProfileDetailTileState();
}

class _ProfileDetailTileState extends State<_ProfileDetailTile> {
  bool _isHovered = false;

  @override
  Widget build(BuildContext context) {
    final isDark = widget.isDark;
    final isMobile = widget.isMobile;

    final defaultBg = isDark ? AppColors.darkCard : AppColors.lightCard;
    final hoverBg = isDark
        ? const Color(0xFF141D30)
        : const Color(0xFFF1F5F9);
    final defaultBorder = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    final hoverBorder = isDark
        ? AppColors.primary.withValues(alpha: 0.5)
        : AppColors.primary.withValues(alpha: 0.4);

    return MouseRegion(
      onEnter: (_) => setState(() => _isHovered = true),
      onExit: (_) => setState(() => _isHovered = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: EdgeInsets.symmetric(
          horizontal: isMobile ? 16 : 22,
          vertical: isMobile ? 16 : 18,
        ),
        decoration: BoxDecoration(
          color: _isHovered && !isMobile ? hoverBg : defaultBg,
          borderRadius: AppDimensions.roundedMedium,
          border: Border.all(
            color: _isHovered && !isMobile ? hoverBorder : defaultBorder,
            width: 1,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(
                alpha: isDark
                    ? (_isHovered ? 0.22 : 0.12)
                    : (_isHovered ? 0.06 : 0.02),
              ),
              blurRadius: _isHovered ? 12 : 6,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Container(
              width: isMobile ? 40 : 44,
              height: isMobile ? 40 : 44,
              decoration: BoxDecoration(
                color: isDark
                    ? AppColors.primary.withValues(alpha: 0.14)
                    : AppColors.primaryTint,
                borderRadius: AppDimensions.roundedSmall,
                border: Border.all(
                  color: isDark
                      ? AppColors.primary.withValues(alpha: 0.28)
                      : AppColors.primaryBorder,
                ),
              ),
              child: Icon(
                widget.icon,
                color: AppColors.primary,
                size: isMobile ? 20 : 21,
              ),
            ),
            SizedBox(width: isMobile ? 14 : 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    widget.label,
                    style: AppTextStyles.caption(
                      color: isDark
                          ? AppColors.darkTextMuted
                          : AppColors.lightTextMuted,
                      weight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    widget.value,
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
            if (widget.badgeText != null) ...[
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 9,
                  vertical: 3.5,
                ),
                decoration: BoxDecoration(
                  color: (widget.badgeColor ?? AppColors.primary).withValues(
                    alpha: 0.14,
                  ),
                  borderRadius: AppDimensions.roundedFull,
                  border: Border.all(
                    color: (widget.badgeColor ?? AppColors.primary).withValues(
                      alpha: 0.38,
                    ),
                    width: 1,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.check_circle_rounded,
                      size: 13,
                      color: widget.badgeColor ?? AppColors.primary,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      widget.badgeText!,
                      style: AppTextStyles.caption(
                        color: widget.badgeColor ?? AppColors.primary,
                        weight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
