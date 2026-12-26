import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../app/theme/app_colors.dart';
import '../../app/theme/app_dimensions.dart';
import '../../app/theme/app_text_styles.dart';
import '../../app/theme/theme_controller.dart';
import '../../core/responsive/screen_type.dart';
import '../../models/user_model.dart';
import '../common/action_button.dart';
import '../common/employee_avatar.dart';

class AppHeader extends StatelessWidget {
  final String title;
  final String subtitle;
  final String? mobileSubtitle;
  final ThemeController themeProvider;
  final int unreadNotificationsCount;
  final int unreadMessagesCount;
  final UserModel? currentUser;
  final VoidCallback onNotificationsTap;
  final VoidCallback? onMessagesTap;
  final VoidCallback? onProfileTap;
  final VoidCallback onExportTap;
  final VoidCallback onAddEmployeeTap;
  final VoidCallback? onBackTap;
  final bool automaticallyImplyLeading;

  const AppHeader({
    super.key,
    required this.title,
    required this.subtitle,
    this.mobileSubtitle,
    required this.themeProvider,
    required this.unreadNotificationsCount,
    this.unreadMessagesCount = 0,
    this.currentUser,
    required this.onNotificationsTap,
    this.onMessagesTap,
    this.onProfileTap,
    required this.onExportTap,
    required this.onAddEmployeeTap,
    this.onBackTap,
    this.automaticallyImplyLeading = false,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = themeProvider.isDark;
    final screenType = ResponsiveBreakpoints.getScreenType(context);

    if (screenType == ScreenType.mobile) {
      return _buildMobileHeader(context, isDark);
    } else if (screenType == ScreenType.tablet) {
      return _buildTabletHeader(context, isDark);
    } else {
      return _buildDesktopHeader(context, isDark);
    }
  }

  Widget _buildDesktopHeader(BuildContext context, bool isDark) {
    return Container(
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkBackground : AppColors.lightBackground,
        border: Border(
          bottom: BorderSide(
            color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
            width: 1,
          ),
        ),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 14),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          // Left: Title and Subtitle
          Expanded(
            child: Row(
              children: [
                if (automaticallyImplyLeading && onBackTap != null)
                  GestureDetector(
                    onTap: onBackTap,
                    child: Container(
                      width: 38,
                      height: 38,
                      margin: const EdgeInsets.only(right: 14),
                      decoration: BoxDecoration(
                        color: isDark ? const Color(0xFF141D30) : const Color(0xFFF1F5F9),
                        borderRadius: AppDimensions.roundedMedium,
                        border: Border.all(
                          color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                        ),
                      ),
                      child: Icon(
                        Icons.arrow_back_ios_new_rounded,
                        size: 16,
                        color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
                      ),
                    ),
                  ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        title,
                        style: AppTextStyles.h1(
                          color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        subtitle,
                        style: AppTextStyles.body(
                          color: isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(width: 16),

          // Right: Action buttons on one clean row
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Notification Bell button
              _buildNotificationButton(isDark),

              const SizedBox(width: 10),

              // Messages button
              _buildMessagesButton(isDark),

              const SizedBox(width: 10),

              // Theme Toggle button
              _buildThemeToggleButton(isDark),

              const SizedBox(width: 10),

              // Export button
              ActionButton(
                icon: Icons.file_download_outlined,
                text: 'Export',
                variant: ButtonVariant.secondary,
                height: 38,
                onPressed: onExportTap,
              ),

              const SizedBox(width: 10),

              // Add Employee button
              ActionButton(
                icon: Icons.add,
                text: 'Add Employee',
                variant: ButtonVariant.primary,
                height: 38,
                onPressed: onAddEmployeeTap,
              ),

              const SizedBox(width: 10),

              // Profile Avatar Button
              _buildProfileAvatarButton(isDark),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildTabletHeader(BuildContext context, bool isDark) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Row(
              children: [
                if (automaticallyImplyLeading && onBackTap != null)
                  GestureDetector(
                    onTap: onBackTap,
                    child: Container(
                      width: 34,
                      height: 34,
                      margin: const EdgeInsets.only(right: 12),
                      decoration: BoxDecoration(
                        color: isDark ? const Color(0xFF141D30) : const Color(0xFFF1F5F9),
                        borderRadius: AppDimensions.roundedMedium,
                        border: Border.all(
                          color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                        ),
                      ),
                      child: Icon(
                        Icons.arrow_back_ios_new_rounded,
                        size: 15,
                        color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
                      ),
                    ),
                  ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        title,
                        style: AppTextStyles.h2(
                          color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        style: AppTextStyles.bodySmall(
                          color: isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _buildNotificationButton(isDark),
              const SizedBox(width: 8),
              _buildMessagesButton(isDark),
              const SizedBox(width: 8),
              _buildThemeToggleButton(isDark),
              const SizedBox(width: 8),
              ActionButton(
                icon: Icons.add,
                text: 'Add',
                variant: ButtonVariant.primary,
                onPressed: onAddEmployeeTap,
              ),
              const SizedBox(width: 8),
              _buildProfileAvatarButton(isDark),
            ],
          ),
        ],
      ),
    );
  }

  String _getMobileSubtitle(String title) {
    if (mobileSubtitle != null && mobileSubtitle!.trim().isNotEmpty) {
      return mobileSubtitle!;
    }
    switch (title.toLowerCase()) {
      case 'dashboard':
        return 'Overview & Real-time Stats';
      case 'employees':
        return 'Directory & Face ID';
      case 'attendance':
        return '${DateFormat('MMMM yyyy').format(DateTime.now())} Records';
      case 'leave requests':
        return 'Team Applications';
      case 'tasks':
        return 'Sprint Deliverables';
      case 'eod reports':
        return 'Daily Submissions';
      case 'messages':
        return 'Staff Direct Chat';
      case 'notifications':
        return 'System & Alerts';
      case 'settings':
        return 'System Configuration';
      case 'profile':
        return 'Administrator Account';
      default:
        return 'DOTSHOT Admin';
    }
  }

  Widget _buildMobileHeader(BuildContext context, bool isDark) {
    return Container(
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkBackground : AppColors.lightBackground,
        border: Border(
          bottom: BorderSide(
            color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
            width: 1,
          ),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.2 : 0.04),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: SafeArea(
        bottom: false,
        child: Container(
          height: 58,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              // Left: Back button or Logo + Title
              Expanded(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (automaticallyImplyLeading && onBackTap != null)
                      GestureDetector(
                        onTap: onBackTap,
                        child: Container(
                          width: 34,
                          height: 34,
                          margin: const EdgeInsets.only(right: 10),
                          decoration: BoxDecoration(
                            color: isDark ? const Color(0xFF141D30) : const Color(0xFFF1F5F9),
                            borderRadius: AppDimensions.roundedMedium,
                            border: Border.all(
                              color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                            ),
                          ),
                          child: Icon(
                            Icons.arrow_back_ios_new_rounded,
                            size: 15,
                            color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
                          ),
                        ),
                      )
                    else
                      Container(
                        width: 34,
                        height: 34,
                        margin: const EdgeInsets.only(right: 10),
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            colors: [AppColors.primary, Color(0xFFFF9533)],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                          borderRadius: AppDimensions.roundedMedium,
                          boxShadow: [
                            BoxShadow(
                              color: AppColors.primary.withValues(alpha: 0.35),
                              blurRadius: 8,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          'DS',
                          style: AppTextStyles.caption(
                            color: Colors.white,
                            weight: FontWeight.w800,
                          ),
                        ),
                      ),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            title,
                            style: AppTextStyles.h3(
                              color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
                            ).copyWith(fontSize: 16, fontWeight: FontWeight.w700),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 1),
                          Text(
                            _getMobileSubtitle(title),
                            style: AppTextStyles.caption(
                              color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
                            ).copyWith(fontSize: 11),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(width: 8),

              // Actions
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Notification Bell
                  _buildNotificationButton(isDark),

                  const SizedBox(width: 4),

                  // Theme Toggle Icon
                  IconButton(
                    icon: Icon(
                      isDark ? Icons.light_mode_outlined : Icons.dark_mode_outlined,
                      size: 20,
                      color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
                    ),
                    tooltip: isDark ? 'Light Mode' : 'Dark Mode',
                    onPressed: () => themeProvider.toggleTheme(),
                  ),

                  const SizedBox(width: 4),

                  // Overflow Menu
                  PopupMenuButton<String>(
                    icon: Icon(
                      Icons.more_vert,
                      color: isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary,
                    ),
                    color: isDark ? AppColors.darkCard : AppColors.lightCard,
                    shape: RoundedRectangleBorder(
                      borderRadius: AppDimensions.roundedMedium,
                      side: BorderSide(
                        color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                      ),
                    ),
                    onSelected: (val) {
                      if (val == 'profile') {
                        onProfileTap?.call();
                      } else if (val == 'messages') {
                        onMessagesTap?.call();
                      } else if (val == 'add') {
                        onAddEmployeeTap();
                      }
                    },
                    itemBuilder: (context) => [
                      if (onProfileTap != null)
                        PopupMenuItem(
                          value: 'profile',
                          child: Row(
                            children: [
                              const Icon(Icons.person_outline, size: 18, color: AppColors.primary),
                              const SizedBox(width: 8),
                              Text('My Profile', style: AppTextStyles.body()),
                            ],
                          ),
                        ),
                      if (onMessagesTap != null)
                        PopupMenuItem(
                          value: 'messages',
                          child: Row(
                            children: [
                              const Icon(Icons.chat_bubble_outline_rounded, size: 18, color: AppColors.primary),
                              const SizedBox(width: 8),
                              Text('Messages', style: AppTextStyles.body()),
                              if (unreadMessagesCount > 0) ...[
                                const Spacer(),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                                  decoration: BoxDecoration(
                                    color: AppColors.primary,
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Text(
                                    '$unreadMessagesCount',
                                    style: AppTextStyles.caption(color: Colors.white, weight: FontWeight.w700),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      PopupMenuItem(
                        value: 'add',
                        child: Row(
                          children: [
                            const Icon(Icons.add, size: 18, color: AppColors.primary),
                            const SizedBox(width: 8),
                            Text('Add Employee', style: AppTextStyles.body()),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildNotificationButton(bool isDark) {
    return Tooltip(
      message: 'Notifications ($unreadNotificationsCount unread)',
      child: GestureDetector(
        onTap: onNotificationsTap,
        child: Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: isDark ? AppColors.darkCard : AppColors.lightCard,
            borderRadius: AppDimensions.roundedMedium,
            border: Border.all(
              color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
              width: 1,
            ),
          ),
          child: Stack(
            alignment: Alignment.center,
            children: [
              Icon(
                Icons.notifications_none_outlined,
                size: 20,
                color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
              ),
              if (unreadNotificationsCount > 0)
                Positioned(
                  top: 9,
                  right: 9,
                  child: Container(
                    width: 7,
                    height: 7,
                    decoration: const BoxDecoration(
                      color: AppColors.primary,
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMessagesButton(bool isDark) {
    if (onMessagesTap == null) return const SizedBox.shrink();
    return Tooltip(
      message: 'Messages ($unreadMessagesCount unread)',
      child: GestureDetector(
        onTap: onMessagesTap,
        child: Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: isDark ? AppColors.darkCard : AppColors.lightCard,
            borderRadius: AppDimensions.roundedMedium,
            border: Border.all(
              color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
              width: 1,
            ),
          ),
          child: Stack(
            alignment: Alignment.center,
            children: [
              Icon(
                Icons.chat_bubble_outline_rounded,
                size: 19,
                color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
              ),
              if (unreadMessagesCount > 0)
                Positioned(
                  top: 9,
                  right: 9,
                  child: Container(
                    width: 7,
                    height: 7,
                    decoration: const BoxDecoration(
                      color: AppColors.primary,
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildThemeToggleButton(bool isDark) {
    return ActionButton(
      icon: isDark ? Icons.light_mode_outlined : Icons.dark_mode_outlined,
      text: isDark ? 'Light Mode' : 'Dark Mode',
      variant: ButtonVariant.secondary,
      onPressed: () => themeProvider.toggleTheme(),
    );
  }

  Widget _buildProfileAvatarButton(bool isDark) {
    if (onProfileTap == null) return const SizedBox.shrink();
    return Tooltip(
      message: 'My Profile (${currentUser?.name ?? 'Admin'})',
      child: GestureDetector(
        onTap: onProfileTap,
        child: Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: isDark ? AppColors.darkCard : AppColors.lightCard,
            borderRadius: AppDimensions.roundedMedium,
            border: Border.all(
              color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
              width: 1,
            ),
          ),
          alignment: Alignment.center,
          child: _buildAvatarImage(),
        ),
      ),
    );
  }

  Widget _buildAvatarImage() {
    return EmployeeAvatar(
      initials: currentUser?.initials ?? 'AD',
      photoUrl: currentUser?.avatarPath,
      size: 32,
      borderRadius: AppDimensions.roundedSmall,
    );
  }
}
