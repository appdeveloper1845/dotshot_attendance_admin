import 'package:flutter/material.dart';
import '../../app/theme/app_colors.dart';
import '../../app/theme/app_dimensions.dart';
import '../../app/theme/app_text_styles.dart';
import '../../models/user_model.dart';
import '../common/employee_avatar.dart';

class TabletSidebar extends StatelessWidget {
  final int selectedIndex;
  final ValueChanged<int> onItemSelected;
  final int leaveBadgeCount;
  final int lateArrivalBadgeCount;
  final int notificationBadgeCount;
  final int chatBadgeCount;
  final UserModel? currentUser;

  const TabletSidebar({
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
      width: AppDimensions.tabletSidebarWidth,
      decoration: BoxDecoration(
        color: bg,
        border: Border(right: BorderSide(color: border, width: 1)),
      ),
      child: Column(
        children: [
          // Logo
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 20),
            child: Container(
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
          ),

          const Divider(height: 1),
          const SizedBox(height: 12),

          // Icon items
          Expanded(
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              children: [
                _TabletIconItem(
                  icon: Icons.home_outlined,
                  activeIcon: Icons.home,
                  tooltip: 'Dashboard',
                  isSelected: selectedIndex == 0,
                  onTap: () => onItemSelected(0),
                ),
                _TabletIconItem(
                  icon: Icons.people_outline,
                  activeIcon: Icons.people,
                  tooltip: 'Employees',
                  isSelected: selectedIndex == 1,
                  onTap: () => onItemSelected(1),
                ),
                _TabletIconItem(
                  icon: Icons.calendar_today_outlined,
                  activeIcon: Icons.calendar_today,
                  tooltip: 'Attendance',
                  isSelected: selectedIndex == 2,
                  onTap: () => onItemSelected(2),
                ),
                _TabletIconItem(
                  icon: Icons.description_outlined,
                  activeIcon: Icons.description,
                  tooltip: 'Leave Requests',
                  hasBadge: leaveBadgeCount > 0,
                  isSelected: selectedIndex == 3,
                  onTap: () => onItemSelected(3),
                ),
                _TabletIconItem(
                  icon: Icons.schedule_outlined,
                  activeIcon: Icons.schedule_rounded,
                  tooltip: 'Late Arrivals',
                  hasBadge: lateArrivalBadgeCount > 0,
                  isSelected: selectedIndex == 10,
                  onTap: () => onItemSelected(10),
                ),
                _TabletIconItem(
                  icon: Icons.check_circle_outline,
                  activeIcon: Icons.check_circle,
                  tooltip: 'Tasks',
                  isSelected: selectedIndex == 4,
                  onTap: () => onItemSelected(4),
                ),
                _TabletIconItem(
                  icon: Icons.assignment_outlined,
                  activeIcon: Icons.assignment,
                  tooltip: 'EOD Reports',
                  isSelected: selectedIndex == 5,
                  onTap: () => onItemSelected(5),
                ),
                _TabletIconItem(
                  icon: Icons.chat_bubble_outline_rounded,
                  activeIcon: Icons.chat_bubble_rounded,
                  tooltip: 'Messages',
                  hasBadge: chatBadgeCount > 0,
                  isSelected: selectedIndex == 6,
                  onTap: () => onItemSelected(6),
                ),
                _TabletIconItem(
                  icon: Icons.notifications_none_outlined,
                  activeIcon: Icons.notifications,
                  tooltip: 'Notifications',
                  hasBadge: notificationBadgeCount > 0,
                  isSelected: selectedIndex == 7,
                  onTap: () => onItemSelected(7),
                ),

                const SizedBox(height: 16),
                const Divider(height: 1),
                const SizedBox(height: 16),

                _TabletIconItem(
                  icon: Icons.settings_outlined,
                  activeIcon: Icons.settings,
                  tooltip: 'Settings',
                  isSelected: selectedIndex == 8,
                  onTap: () => onItemSelected(8),
                ),
              ],
            ),
          ),

          // Bottom Admin Profile Icon
          Padding(
            padding: const EdgeInsets.all(12),
            child: Tooltip(
              message: '${currentUser?.name ?? 'Admin'} (${currentUser?.designation ?? 'Super Admin'})',
              child: GestureDetector(
                onTap: () => onItemSelected(9),
                child: Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: selectedIndex == 9 ? AppColors.primaryTint : const Color(0xFF381F0A),
                    borderRadius: AppDimensions.roundedSmall,
                    border: Border.all(
                      color: selectedIndex == 9 ? AppColors.primary : AppColors.primary.withValues(alpha: 0.4),
                      width: selectedIndex == 9 ? 2 : 1,
                    ),
                  ),
                  alignment: Alignment.center,
                  child: EmployeeAvatar(
                    initials: currentUser?.initials ?? 'AD',
                    photoUrl: currentUser?.avatarPath,
                    size: 34,
                    borderRadius: BorderRadius.circular(AppDimensions.radiusSmall - 2),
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

class _TabletIconItem extends StatelessWidget {
  final IconData icon;
  final IconData activeIcon;
  final String tooltip;
  final bool isSelected;
  final bool hasBadge;
  final VoidCallback onTap;

  const _TabletIconItem({
    required this.icon,
    required this.activeIcon,
    required this.tooltip,
    required this.isSelected,
    this.hasBadge = false,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          margin: const EdgeInsets.symmetric(vertical: 4),
          height: 44,
          decoration: BoxDecoration(
            color: isSelected ? AppColors.primaryTint : Colors.transparent,
            borderRadius: AppDimensions.roundedMedium,
            border: Border.all(
              color: isSelected ? AppColors.primaryBorder : Colors.transparent,
              width: 1,
            ),
          ),
          child: Stack(
            alignment: Alignment.center,
            children: [
              Icon(
                isSelected ? activeIcon : icon,
                size: 20,
                color: isSelected ? AppColors.primary : AppColors.darkTextSecondary,
              ),
              if (hasBadge)
                Positioned(
                  top: 8,
                  right: 12,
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
}
