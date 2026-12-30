import 'package:flutter/material.dart';
import '../../app/theme/app_colors.dart';
import '../../app/theme/app_dimensions.dart';
import '../../app/theme/app_text_styles.dart';
import '../../models/user_model.dart';
import '../common/employee_avatar.dart';

class DesktopSidebar extends StatelessWidget {
  final int selectedIndex;
  final ValueChanged<int> onItemSelected;
  final int leaveBadgeCount;
  final int lateArrivalBadgeCount;
  final int notificationBadgeCount;
  final int chatBadgeCount;
  final UserModel? currentUser;

  const DesktopSidebar({
    super.key,
    required this.selectedIndex,
    required this.onItemSelected,
    this.leaveBadgeCount = 4,
    this.lateArrivalBadgeCount = 0,
    this.notificationBadgeCount = 7,
    this.chatBadgeCount = 0,
    this.currentUser,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? AppColors.darkSidebar : AppColors.lightSidebar;
    final border = isDark ? AppColors.darkBorder : AppColors.lightBorder;

    return Container(
      width: AppDimensions.desktopSidebarWidth,
      decoration: BoxDecoration(
        color: bg,
        border: Border(right: BorderSide(color: border, width: 1)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Logo & Branding
          Padding(
            padding: const EdgeInsets.only(left: 20, right: 20, top: 24, bottom: 28),
            child: Row(
              children: [
                // "DS" orange icon box
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: AppColors.primary,
                    borderRadius: AppDimensions.roundedMedium,
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.primary.withValues(alpha: 0.35),
                        blurRadius: 10,
                        offset: const Offset(0, 3),
                      ),
                    ],
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    'DS',
                    style: AppTextStyles.h2(
                      color: Colors.white,
                      weight: FontWeight.w800,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'DOTSHOT',
                      style: AppTextStyles.h3(
                        color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
                        weight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      'Digital Admin',
                      style: AppTextStyles.caption(
                        color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          // Navigation Links
          Expanded(
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              children: [
                // WORKSPACE Section
                Padding(
                  padding: const EdgeInsets.only(left: 12, bottom: 10, top: 4),
                  child: Text(
                    'WORKSPACE',
                    style: AppTextStyles.caption(
                      color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
                      uppercase: true,
                      weight: FontWeight.w600,
                    ),
                  ),
                ),

                _SidebarItem(
                  icon: Icons.home_outlined,
                  activeIcon: Icons.home,
                  label: 'Dashboard',
                  isSelected: selectedIndex == 0,
                  onTap: () => onItemSelected(0),
                ),
                _SidebarItem(
                  icon: Icons.people_outline,
                  activeIcon: Icons.people,
                  label: 'Employees',
                  isSelected: selectedIndex == 1,
                  onTap: () => onItemSelected(1),
                ),
                _SidebarItem(
                  icon: Icons.calendar_today_outlined,
                  activeIcon: Icons.calendar_today,
                  label: 'Attendance',
                  isSelected: selectedIndex == 2,
                  onTap: () => onItemSelected(2),
                ),
                _SidebarItem(
                  icon: Icons.description_outlined,
                  activeIcon: Icons.description,
                  label: 'Leave Requests',
                  badgeCount: leaveBadgeCount,
                  isSelected: selectedIndex == 3,
                  onTap: () => onItemSelected(3),
                ),
                _SidebarItem(
                  icon: Icons.schedule_outlined,
                  activeIcon: Icons.schedule_rounded,
                  label: 'Late Arrivals',
                  badgeCount: lateArrivalBadgeCount,
                  isSelected: selectedIndex == 10,
                  onTap: () => onItemSelected(10),
                ),
                _SidebarItem(
                  icon: Icons.check_circle_outline,
                  activeIcon: Icons.check_circle,
                  label: 'Tasks',
                  isSelected: selectedIndex == 4,
                  onTap: () => onItemSelected(4),
                ),
                _SidebarItem(
                  icon: Icons.assignment_outlined,
                  activeIcon: Icons.assignment,
                  label: 'EOD Reports',
                  isSelected: selectedIndex == 5,
                  onTap: () => onItemSelected(5),
                ),
                _SidebarItem(
                  icon: Icons.chat_bubble_outline_rounded,
                  activeIcon: Icons.chat_bubble_rounded,
                  label: 'Messages',
                  badgeCount: chatBadgeCount,
                  isSelected: selectedIndex == 6,
                  onTap: () => onItemSelected(6),
                ),
                _SidebarItem(
                  icon: Icons.notifications_none_outlined,
                  activeIcon: Icons.notifications,
                  label: 'Notifications',
                  badgeCount: notificationBadgeCount,
                  isSelected: selectedIndex == 7,
                  onTap: () => onItemSelected(7),
                ),

                const SizedBox(height: 24),

                // SYSTEM Section
                Padding(
                  padding: const EdgeInsets.only(left: 12, bottom: 10),
                  child: Text(
                    'SYSTEM',
                    style: AppTextStyles.caption(
                      color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
                      uppercase: true,
                      weight: FontWeight.w600,
                    ),
                  ),
                ),

                _SidebarItem(
                  icon: Icons.settings_outlined,
                  activeIcon: Icons.settings,
                  label: 'Settings',
                  isSelected: selectedIndex == 8,
                  onTap: () => onItemSelected(8),
                ),
              ],
            ),
          ),

          // Bottom User Profile Card
          Padding(
            padding: const EdgeInsets.all(14),
            child: Tooltip(
              message: 'View & Edit Profile (${currentUser?.name ?? 'Admin'})',
              child: InkWell(
                onTap: () => onItemSelected(9),
                borderRadius: AppDimensions.roundedMedium,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(
                    color: selectedIndex == 9
                        ? AppColors.primaryTint
                        : (isDark ? const Color(0xFF131A29) : const Color(0xFFF1F5F9)),
                    borderRadius: AppDimensions.roundedMedium,
                    border: Border.all(
                      color: selectedIndex == 9
                          ? AppColors.primaryBorder
                          : (isDark ? AppColors.darkBorder : AppColors.lightBorder),
                      width: 1,
                    ),
                  ),
                  child: Row(
                    children: [
                      EmployeeAvatar(
                        initials: currentUser?.initials ?? 'AD',
                        photoUrl: currentUser?.avatarPath,
                        size: 34,
                        borderRadius: AppDimensions.roundedSmall,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              currentUser?.name ?? 'Admin',
                              style: AppTextStyles.bodyMedium(
                                color: selectedIndex == 9
                                    ? AppColors.primary
                                    : (isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary),
                                weight: FontWeight.w700,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            Text(
                              currentUser?.designation ?? 'Super Admin',
                              style: AppTextStyles.caption(
                                color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                      Icon(
                        Icons.chevron_right,
                        size: 16,
                        color: selectedIndex == 9
                            ? AppColors.primary
                            : (isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SidebarItem extends StatefulWidget {
  final IconData icon;
  final IconData activeIcon;
  final String label;
  final bool isSelected;
  final int? badgeCount;
  final VoidCallback onTap;

  const _SidebarItem({
    required this.icon,
    required this.activeIcon,
    required this.label,
    required this.isSelected,
    this.badgeCount,
    required this.onTap,
  });

  @override
  State<_SidebarItem> createState() => _SidebarItemState();
}

class _SidebarItemState extends State<_SidebarItem> {
  bool _isHovered = false;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final Color itemColor = widget.isSelected
        ? AppColors.primary
        : (_isHovered
            ? (isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary)
            : (isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary));

    final Color bgColor = widget.isSelected
        ? AppColors.primaryTint
        : (_isHovered
            ? (isDark ? const Color(0xFF141C2D) : const Color(0xFFF1F5F9))
            : Colors.transparent);

    final Color borderColor = widget.isSelected
        ? AppColors.primaryBorder
        : Colors.transparent;

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _isHovered = true),
      onExit: (_) => setState(() => _isHovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          margin: const EdgeInsets.symmetric(vertical: 2.5),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
          decoration: BoxDecoration(
            color: bgColor,
            borderRadius: AppDimensions.roundedMedium,
            border: Border.all(color: borderColor, width: 1),
          ),
          child: Row(
            children: [
              Icon(
                widget.isSelected ? widget.activeIcon : widget.icon,
                size: 19,
                color: itemColor,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  widget.label,
                  style: AppTextStyles.body(
                    color: itemColor,
                    weight: widget.isSelected ? FontWeight.w600 : FontWeight.w500,
                  ),
                ),
              ),
              if (widget.badgeCount != null && widget.badgeCount! > 0)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                  decoration: BoxDecoration(
                    color: const Color(0xFF381F0A),
                    borderRadius: AppDimensions.roundedFull,
                    border: Border.all(
                      color: AppColors.primary.withValues(alpha: 0.5),
                      width: 1,
                    ),
                  ),
                  child: Text(
                    '${widget.badgeCount}',
                    style: AppTextStyles.caption(
                      color: AppColors.primary,
                      weight: FontWeight.w700,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
