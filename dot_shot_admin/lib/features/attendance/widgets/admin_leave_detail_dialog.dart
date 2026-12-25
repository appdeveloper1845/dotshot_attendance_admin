import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_dimensions.dart';
import '../../../app/theme/app_text_styles.dart';
import '../../../core/responsive/screen_type.dart';
import '../../../models/admin_leave.dart';
import '../../../models/user_model.dart';
import '../../../repositories/admin_leave_repository.dart';
import 'admin_leave_dialog.dart';

class AdminLeaveDetailDialog extends StatelessWidget {
  final AdminLeave leave;
  final AdminLeaveRepository adminLeaveRepo;
  final UserModel? currentUser;
  final VoidCallback? onUpdated;

  const AdminLeaveDetailDialog({
    super.key,
    required this.leave,
    required this.adminLeaveRepo,
    this.currentUser,
    this.onUpdated,
  });

  static Future<void> show(
    BuildContext context, {
    required AdminLeave leave,
    required AdminLeaveRepository adminLeaveRepo,
    UserModel? currentUser,
    VoidCallback? onUpdated,
  }) {
    return showDialog(
      context: context,
      builder: (context) => AdminLeaveDetailDialog(
        leave: leave,
        adminLeaveRepo: adminLeaveRepo,
        currentUser: currentUser,
        onUpdated: onUpdated,
      ),
    );
  }

  Future<void> _confirmDelete(BuildContext context) async {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: isDark ? AppColors.darkCard : AppColors.lightCard,
        shape: RoundedRectangleBorder(borderRadius: AppDimensions.roundedLarge),
        title: Text(
          'Delete Leave Entry?',
          style: AppTextStyles.h3(
            color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
          ),
        ),
        content: Text(
          'Are you sure you want to delete the "${leave.displayTitle}" leave entry for ${leave.formattedDateRange}? This will revert the date(s) back to standard working day status across the Admin Panel and Employee Attendance App.',
          style: AppTextStyles.body(
            color: isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.error,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Delete Entry'),
          ),
        ],
      ),
    );

    if (confirm == true) {
      try {
        await adminLeaveRepo.deleteAdminLeave(leave);
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              backgroundColor: AppColors.primary,
              content: Text(
                'Leave entry for ${leave.formattedDateRange} deleted successfully.',
                style: AppTextStyles.body(color: Colors.white),
              ),
            ),
          );
          onUpdated?.call();
          Navigator.of(context).pop();
        }
      } catch (e) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              backgroundColor: AppColors.error,
              content: Text(
                'Failed to delete leave: $e',
                style: AppTextStyles.body(color: Colors.white),
              ),
            ),
          );
        }
      }
    }
  }

  void _openEdit(BuildContext context) {
    Navigator.of(context).pop();
    AdminLeaveDialog.show(
      context,
      adminLeaveRepo: adminLeaveRepo,
      existingLeave: leave,
      currentUser: currentUser,
      onSaved: onUpdated,
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isMobile = ResponsiveBreakpoints.isMobile(context);
    final cardBg = isDark ? AppColors.darkCard : AppColors.lightCard;
    final border = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    final color = leave.color;

    return Dialog(
      backgroundColor: cardBg,
      shape: RoundedRectangleBorder(
        borderRadius: AppDimensions.roundedLarge,
        side: BorderSide(color: border, width: 1),
      ),
      insetPadding: EdgeInsets.symmetric(
        horizontal: isMobile ? 16 : 40,
        vertical: 24,
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520),
        child: SingleChildScrollView(
          padding: EdgeInsets.all(isMobile ? 18 : 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              // Header
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: color.withValues(alpha: 0.15),
                      borderRadius: AppDimensions.roundedMedium,
                      border: Border.all(color: color.withValues(alpha: 0.3)),
                    ),
                    child: Icon(leave.icon, color: color, size: 24),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: color.withValues(alpha: 0.15),
                            borderRadius: AppDimensions.roundedSmall,
                          ),
                          child: Text(
                            leave.leaveType.toUpperCase(),
                            style: AppTextStyles.caption(
                              color: color,
                              weight: FontWeight.w700,
                            ).copyWith(fontSize: 10.5),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          leave.displayTitle,
                          style: AppTextStyles.h2(
                            color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
                          ),
                          softWrap: true,
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    color: isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary,
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),

              const SizedBox(height: 16),
              const Divider(height: 1),
              const SizedBox(height: 16),

              // Date Range Info
              Row(
                children: [
                  Icon(Icons.calendar_today_outlined, size: 16, color: color),
                  const SizedBox(width: 8),
                  Text(
                    'Dates (${leave.dates.length}):',
                    style: AppTextStyles.caption(
                      color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
                      weight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      leave.formattedDateRange,
                      style: AppTextStyles.body(
                        color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
                        weight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 12),

              // Dates list as chips
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: leave.dates.map((d) {
                  String formatted;
                  try {
                    formatted = DateFormat('dd MMM yyyy (EEE)').format(DateTime.parse(d));
                  } catch (_) {
                    formatted = d;
                  }
                  return Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(
                      color: isDark ? const Color(0xFF131A29) : const Color(0xFFF1F5F9),
                      borderRadius: AppDimensions.roundedSmall,
                      border: Border.all(color: border),
                    ),
                    child: Text(
                      formatted,
                      style: AppTextStyles.caption(
                        color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
                        weight: FontWeight.w600,
                      ),
                    ),
                  );
                }).toList(),
              ),

              const SizedBox(height: 16),

              // Announcement / Message Card
              Text(
                'ANNOUNCEMENT / REASON',
                style: AppTextStyles.caption(
                  color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
                  weight: FontWeight.w700,
                  uppercase: true,
                ),
              ),
              const SizedBox(height: 6),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF131A29) : const Color(0xFFF8FAFC),
                  borderRadius: AppDimensions.roundedMedium,
                  border: Border.all(color: border),
                ),
                child: Text(
                  leave.message.isNotEmpty
                      ? leave.message
                      : 'No announcement message specified for this leave.',
                  style: AppTextStyles.body(
                    color: leave.message.isNotEmpty
                        ? (isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary)
                        : (isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted),
                  ).copyWith(
                    height: 1.45,
                    fontStyle: leave.message.isNotEmpty ? FontStyle.normal : FontStyle.italic,
                  ),
                ),
              ),

              const SizedBox(height: 14),

              // Absence Policy Badge
              if (leave.doesNotCountAsAbsence) ...[
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: AppColors.success.withValues(alpha: 0.10),
                    borderRadius: AppDimensions.roundedMedium,
                    border: Border.all(color: AppColors.success.withValues(alpha: 0.3)),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Padding(
                        padding: EdgeInsets.only(top: 2),
                        child: Icon(Icons.check_circle_outline, color: AppColors.success, size: 16),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Employees are exempt from attendance on this day and will NOT be marked absent.',
                          style: AppTextStyles.caption(
                            color: AppColors.success,
                            weight: FontWeight.w600,
                          ),
                          softWrap: true,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
              ],

              // Admin Attribution
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      Icon(Icons.person_outline, size: 15, color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted),
                      const SizedBox(width: 6),
                      Text(
                        'Declared by: ${leave.createdByName}',
                        style: AppTextStyles.caption(
                          color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
                        ),
                      ),
                    ],
                  ),
                  Text(
                    DateFormat('dd MMM, hh:mm a').format(leave.createdAt),
                    style: AppTextStyles.caption(
                      color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 20),
              const Divider(height: 1),
              const SizedBox(height: 16),

              // Action Buttons: Responsive Delete, Edit, Close
              if (isMobile)
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: color,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 11),
                              shape: RoundedRectangleBorder(borderRadius: AppDimensions.roundedMedium),
                            ),
                            icon: const Icon(Icons.edit_outlined, size: 16),
                            label: const Text('Edit Details'),
                            onPressed: () => _openEdit(context),
                          ),
                        ),
                        const SizedBox(width: 8),
                        OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary,
                            side: BorderSide(color: border),
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                            shape: RoundedRectangleBorder(borderRadius: AppDimensions.roundedMedium),
                          ),
                          onPressed: () => Navigator.of(context).pop(),
                          child: const Text('Close'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.error,
                        side: BorderSide(color: AppColors.error.withValues(alpha: 0.5)),
                        padding: const EdgeInsets.symmetric(vertical: 11),
                        shape: RoundedRectangleBorder(borderRadius: AppDimensions.roundedMedium),
                      ),
                      icon: const Icon(Icons.delete_outline, size: 16),
                      label: const Text('Delete Leave Entry'),
                      onPressed: () => _confirmDelete(context),
                    ),
                  ],
                )
              else
                Row(
                  children: [
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.error,
                        side: BorderSide(color: AppColors.error.withValues(alpha: 0.5)),
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                        shape: RoundedRectangleBorder(borderRadius: AppDimensions.roundedMedium),
                      ),
                      icon: const Icon(Icons.delete_outline, size: 16),
                      label: const Text('Delete'),
                      onPressed: () => _confirmDelete(context),
                    ),
                    const Spacer(),
                    OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary,
                        side: BorderSide(color: border),
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                        shape: RoundedRectangleBorder(borderRadius: AppDimensions.roundedMedium),
                      ),
                      onPressed: () => Navigator.of(context).pop(),
                      child: const Text('Close'),
                    ),
                    const SizedBox(width: 10),
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: color,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                        shape: RoundedRectangleBorder(borderRadius: AppDimensions.roundedMedium),
                      ),
                      icon: const Icon(Icons.edit_outlined, size: 16),
                      label: const Text('Edit Details'),
                      onPressed: () => _openEdit(context),
                    ),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }
}
