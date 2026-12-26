import 'package:flutter/material.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_dimensions.dart';
import '../../../app/theme/app_text_styles.dart';
import '../../../models/eod_report.dart';
import '../../../widgets/common/action_button.dart';
import '../../../widgets/common/employee_avatar.dart';
import '../../../widgets/common/status_badge.dart';

class EodDetailDialog extends StatefulWidget {
  final EodReport report;
  final bool canReview;
  final Future<({bool ok, String message})> Function()? onReview;

  const EodDetailDialog({
    super.key,
    required this.report,
    this.canReview = false,
    this.onReview,
  });

  @override
  State<EodDetailDialog> createState() => _EodDetailDialogState();
}

class _EodDetailDialogState extends State<EodDetailDialog> {
  bool _reviewing = false;
  String? _error;

  Future<void> _handleReview() async {
    if (_reviewing || widget.onReview == null) return;
    setState(() {
      _reviewing = true;
      _error = null;
    });
    try {
      final result = await widget.onReview!();
      if (!mounted) return;
      if (result.ok) {
        Navigator.of(context).pop(result);
      } else {
        setState(() {
          _reviewing = false;
          _error = result.message;
        });
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _reviewing = false;
        _error = 'Failed to mark report as reviewed: $e';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final screenWidth = MediaQuery.sizeOf(context).width;
    final report = widget.report;

    return Dialog(
      backgroundColor: isDark ? AppColors.darkCard : AppColors.lightCard,
      shape: RoundedRectangleBorder(
        borderRadius: AppDimensions.roundedLarge,
        side: BorderSide(
          color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
          width: 1,
        ),
      ),
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: (screenWidth - 32).clamp(0.0, 540.0),
          maxHeight: MediaQuery.sizeOf(context).height * 0.88,
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  EmployeeAvatar(
                    initials: report.initials,
                    photoUrl: report.photoUrl,
                    size: 42,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          report.employeeName,
                          style: AppTextStyles.h2(
                            color: isDark
                                ? AppColors.darkTextPrimary
                                : AppColors.lightTextPrimary,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${report.employeeId} · ${report.date}',
                          style: AppTextStyles.caption(
                            color: isDark
                                ? AppColors.darkTextMuted
                                : AppColors.lightTextMuted,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  if (report.isReviewed)
                    const StatusBadge(
                      label: 'Reviewed',
                      color: AppColors.info,
                      style: BadgeStyle.pill,
                    )
                  else
                    StatusBadge.fromStatus(report.status),
                ],
              ),
              const SizedBox(height: 16),
              const Divider(height: 1),
              const SizedBox(height: 16),
              if (_error != null) ...[
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppColors.error.withValues(alpha: 0.12),
                    borderRadius: AppDimensions.roundedSmall,
                  ),
                  child: Text(
                    _error!,
                    style: AppTextStyles.caption(
                      color: AppColors.error,
                      weight: FontWeight.w600,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
              ],
              Wrap(
                spacing: 16,
                runSpacing: 12,
                children: [
                  _InfoBlock(
                    label: 'PROJECT',
                    value: report.project,
                    isDark: isDark,
                  ),
                  _InfoBlock(
                    label: 'HOURS WORKED',
                    value: report.hoursWorked,
                    isDark: isDark,
                  ),
                  _InfoBlock(
                    label: 'SUBMITTED AT',
                    value: report.submittedTime,
                    isDark: isDark,
                  ),
                  _InfoBlock(
                    label: 'TASKS',
                    value: '${report.tasksCompleted.length}',
                    isDark: isDark,
                  ),
                ],
              ),
              const SizedBox(height: 16),
              _SectionText(
                label: 'WORK SUMMARY',
                value: report.description,
                isDark: isDark,
              ),
              if (report.tasksCompleted.isNotEmpty) ...[
                const SizedBox(height: 16),
                Text(
                  'COMPLETED TASKS',
                  style: AppTextStyles.caption(
                    color: isDark
                        ? AppColors.darkTextMuted
                        : AppColors.lightTextMuted,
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
                          const Icon(
                            Icons.check_circle,
                            size: 16,
                            color: AppColors.success,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              task,
                              style: AppTextStyles.bodySmall(
                                color: isDark
                                    ? AppColors.darkTextSecondary
                                    : AppColors.lightTextSecondary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  }).toList(),
                ),
              ],
              if (report.remark.trim().isNotEmpty &&
                  report.remark.trim().toLowerCase() != 'none') ...[
                const SizedBox(height: 14),
                _SectionText(
                  label: 'BLOCKERS / REMARKS',
                  value: report.remark,
                  isDark: isDark,
                ),
              ],
              if (report.tomorrow.trim().isNotEmpty &&
                  report.tomorrow.trim().toLowerCase() != 'no plan added') ...[
                const SizedBox(height: 14),
                _SectionText(
                  label: 'PLANS FOR TOMORROW',
                  value: report.tomorrow,
                  isDark: isDark,
                ),
              ],
              if (report.isReviewed) ...[
                const SizedBox(height: 14),
                Text(
                  'Reviewed by ${report.reviewedBy}',
                  style: AppTextStyles.caption(
                    color: AppColors.info,
                    weight: FontWeight.w600,
                  ),
                ),
              ],
              const SizedBox(height: 20),
              Wrap(
                alignment: WrapAlignment.end,
                spacing: 10,
                runSpacing: 8,
                children: [
                  if (widget.canReview &&
                      !report.isReviewed &&
                      widget.onReview != null)
                    ActionButton(
                      text: _reviewing ? 'Reviewing...' : 'Mark as Reviewed',
                      icon: Icons.verified_outlined,
                      onPressed: _reviewing ? null : _handleReview,
                    ),
                  ActionButton(
                    text: 'Close',
                    variant: ButtonVariant.secondary,
                    onPressed:
                        _reviewing ? null : () => Navigator.of(context).pop(),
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

class _SectionText extends StatelessWidget {
  final String label;
  final String value;
  final bool isDark;

  const _SectionText({
    required this.label,
    required this.value,
    required this.isDark,
  });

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
        ),
        const SizedBox(height: 6),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color:
                isDark ? AppColors.darkBackground : const Color(0xFFF1F5F9),
            borderRadius: AppDimensions.roundedSmall,
          ),
          child: Text(
            value,
            style: AppTextStyles.body(
              color: isDark
                  ? AppColors.darkTextPrimary
                  : AppColors.lightTextPrimary,
            ),
          ),
        ),
      ],
    );
  }
}

class _InfoBlock extends StatelessWidget {
  final String label;
  final String value;
  final bool isDark;

  const _InfoBlock({
    required this.label,
    required this.value,
    required this.isDark,
  });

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
            color: isDark
                ? AppColors.darkTextPrimary
                : AppColors.lightTextPrimary,
            weight: FontWeight.w700,
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ],
    );
  }
}
