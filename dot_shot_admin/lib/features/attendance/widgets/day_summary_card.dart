import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_dimensions.dart';
import '../../../app/theme/app_text_styles.dart';
import '../../../core/responsive/screen_type.dart';

class DaySummaryCard extends StatelessWidget {
  final DateTime selectedDate;
  final Map<String, int> summary;

  const DaySummaryCard({
    super.key,
    required this.selectedDate,
    required this.summary,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isMobile = ResponsiveBreakpoints.isMobile(context);
    final cardBg = isDark ? AppColors.darkCard : AppColors.lightCard;
    final border = isDark ? AppColors.darkBorder : AppColors.lightBorder;

    final dateText = DateFormat('dd MMM').format(selectedDate);
    final dayOfWeek = DateFormat('EEEE').format(selectedDate);

    return Container(
      padding: EdgeInsets.all(isMobile ? 12 : 14),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: isMobile ? AppDimensions.roundedMedium : AppDimensions.roundedLarge,
        border: Border.all(color: border, width: 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header Row
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Day Summary',
                    style: AppTextStyles.h2(
                      color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    dayOfWeek,
                    style: AppTextStyles.caption(
                      color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
                      weight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
              // Date pill badge
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF162032) : const Color(0xFFEFF6FF),
                  borderRadius: AppDimensions.roundedFull,
                  border: Border.all(
                    color: AppColors.primary.withValues(alpha: 0.3),
                    width: 1,
                  ),
                ),
                child: Text(
                  dateText,
                  style: AppTextStyles.caption(
                    color: AppColors.primary,
                    weight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 10),

          // Summary Rows with 100% dynamic values and zero fallbacks
          _SummaryRow(label: 'Present', count: summary['Present'] ?? 0, color: AppColors.present),
          const Divider(height: 6),
          _SummaryRow(label: 'Half Day', count: summary['Half Day'] ?? 0, color: AppColors.halfDay),
          const Divider(height: 6),
          _SummaryRow(label: 'Leave', count: summary['Leave'] ?? 0, color: AppColors.leave),
          const Divider(height: 6),
          _SummaryRow(label: 'Absent', count: summary['Absent'] ?? 0, color: AppColors.absent),
          const Divider(height: 6),
          _SummaryRow(label: 'Late Check-in', count: summary['Late Check-in'] ?? 0, color: AppColors.warning),
          const Divider(height: 6),
          _SummaryRow(label: 'GPS Violations', count: summary['GPS Violations'] ?? 0, color: AppColors.error),
        ],
      ),
    );
  }
}

class _SummaryRow extends StatelessWidget {
  final String label;
  final int count;
  final Color color;

  const _SummaryRow({
    required this.label,
    required this.count,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2.5),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              Container(
                width: 7,
                height: 7,
                decoration: BoxDecoration(
                  color: color,
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: color.withValues(alpha: 0.5),
                      blurRadius: 4,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Text(
                label,
                style: AppTextStyles.body(
                  color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
                  weight: FontWeight.w500,
                ),
              ),
            ],
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2.5),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF141D30) : const Color(0xFFF1F5F9),
              borderRadius: AppDimensions.roundedSmall,
              border: Border.all(
                color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
              ),
            ),
            child: Text(
              '$count',
              style: AppTextStyles.caption(
                color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
                weight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
