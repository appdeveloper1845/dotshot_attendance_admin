import 'package:flutter/material.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_dimensions.dart';
import '../../../app/theme/app_text_styles.dart';
import '../../../models/eod_report.dart';
import '../../../widgets/common/action_button.dart';
import '../../../widgets/common/employee_avatar.dart';
import '../../../widgets/common/status_badge.dart';

class EodDetailDialog extends StatelessWidget {
  final EodReport report;

  const EodDetailDialog({super.key, required this.report});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final screenWidth = MediaQuery.sizeOf(context).width;

    return Dialog(
      backgroundColor: isDark ? AppColors.darkCard : AppColors.lightCard,
      shape: RoundedRectangleBorder(
        borderRadius: AppDimensions.roundedLarge,
        side: BorderSide(
          color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
          width: 1,
        ),
      ),
      child: Container(
        width: (screenWidth - 48).clamp(0.0, 520.0),
        padding: const EdgeInsets.all(AppDimensions.space24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                EmployeeAvatar(initials: report.initials, size: 40),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        report.employeeName,
                        style: AppTextStyles.h2(
                          color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${report.employeeId} · ${report.date}',
                        style: AppTextStyles.caption(
                          color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                StatusBadge.fromStatus(report.status),
              ],
            ),

            const SizedBox(height: 18),
            const Divider(height: 1),
            const SizedBox(height: 16),

            // Summary Info
            Row(
              children: [
                Expanded(
                  child: _InfoBlock(label: 'HOURS WORKED', value: report.hoursWorked, isDark: isDark),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: _InfoBlock(label: 'SUBMITTED AT', value: report.submittedTime, isDark: isDark),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: _InfoBlock(
                    label: 'TASKS COMPLETED',
                    value: '${report.tasksCompleted.length}',
                    isDark: isDark,
                  ),
                ),
              ],
            ),

            const SizedBox(height: 16),

            // Work Summary
            Text(
              'WORK SUMMARY',
              style: AppTextStyles.caption(
                color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
                uppercase: true,
                weight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 6),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF141D30) : const Color(0xFFF1F5F9),
                borderRadius: AppDimensions.roundedSmall,
              ),
              child: Text(
                report.description,
                style: AppTextStyles.body(
                  color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
                ),
              ),
            ),

            if (report.tasksCompleted.isNotEmpty) ...[
              const SizedBox(height: 16),
              Text(
                'COMPLETED TASKS',
                style: AppTextStyles.caption(
                  color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
                  uppercase: true,
                  weight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 6),
              Column(
                children: report.tasksCompleted.map((task) {
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 3),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(Icons.check_circle, size: 16, color: AppColors.success),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            task,
                            style: AppTextStyles.bodySmall(
                              color: isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                }).toList(),
              ),
            ],

            const SizedBox(height: 24),

            // Close
            Align(
              alignment: Alignment.centerRight,
              child: ActionButton(
                text: 'Close',
                variant: ButtonVariant.secondary,
                onPressed: () => Navigator.of(context).pop(),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _InfoBlock extends StatelessWidget {
  final String label;
  final String value;
  final bool isDark;

  const _InfoBlock({required this.label, required this.value, required this.isDark});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: AppTextStyles.caption(
            color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
            uppercase: true,
            weight: FontWeight.w600,
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: AppTextStyles.bodySmall(
            color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
            weight: FontWeight.w700,
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ],
    );
  }
}
