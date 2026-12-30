import 'package:flutter/material.dart';
import 'package:get/get.dart' hide ScreenType;
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_dimensions.dart';
import '../../../app/theme/app_text_styles.dart';
import '../../../core/responsive/screen_type.dart';
import '../../../models/late_arrival_notice.dart';
import '../../../widgets/common/action_button.dart';
import '../../../widgets/common/employee_avatar.dart';
import '../../../widgets/common/empty_state.dart';
import '../../../widgets/common/search_input.dart';
import '../../../widgets/common/shimmer_loading.dart';
import '../../../widgets/common/status_badge.dart';
import '../controllers/late_arrival_controller.dart';
import '../widgets/late_arrival_action_dialog.dart';

/// Pure GetX screen for reviewing employee late-arrival messages.
class LateArrivalNoticesScreen extends StatelessWidget {
  final LateArrivalController? controller;

  const LateArrivalNoticesScreen({super.key, this.controller});

  void _openActionDialog(
    BuildContext context,
    LateArrivalController ctrl,
    LateArrivalNotice notice, {
    required bool isApprove,
  }) {
    final messenger = ScaffoldMessenger.maybeOf(context);
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => LateArrivalActionDialog(
        notice: notice,
        isApprove: isApprove,
        onConfirm: (response) async {
          final res = isApprove
              ? await ctrl.approveNotice(notice, adminResponse: response)
              : await ctrl.rejectNotice(notice, reason: response);

          messenger?.showSnackBar(
            SnackBar(
              backgroundColor: res.ok
                  ? (isApprove ? AppColors.success : AppColors.error)
                  : AppColors.error,
              content: Text(
                res.message,
                style: AppTextStyles.body(color: Colors.white),
              ),
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = controller ?? LateArrivalController.to;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isMobile = ResponsiveBreakpoints.isMobile(context);

    return Obx(() {
      if (ctrl.isLoading.value && ctrl.allNotices.isEmpty) {
        return const LeaveRequestsSkeleton();
      }

      final errorMsg = ctrl.errorMessage.value;
      if (errorMsg != null && ctrl.allNotices.isEmpty) {
        return Center(
          child: Padding(
            padding: const EdgeInsets.all(40),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.error_outline_rounded,
                  color: AppColors.error,
                  size: 48,
                ),
                const SizedBox(height: 16),
                Text(
                  'Failed to load late arrival messages',
                  textAlign: TextAlign.center,
                  style: AppTextStyles.h3(
                    color: isDark
                        ? AppColors.darkTextPrimary
                        : AppColors.lightTextPrimary,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  errorMsg,
                  textAlign: TextAlign.center,
                  style: AppTextStyles.body(color: AppColors.error),
                ),
                const SizedBox(height: 20),
                ActionButton(
                  icon: Icons.refresh_rounded,
                  text: 'Retry',
                  variant: ButtonVariant.primary,
                  onPressed: ctrl.refreshNotices,
                ),
              ],
            ),
          ),
        );
      }

      final notices = ctrl.filteredNotices;
      final pendingCount = ctrl.pendingCount;

      return RefreshIndicator(
        color: AppColors.primary,
        backgroundColor: isDark ? AppColors.darkCard : AppColors.lightCard,
        onRefresh: ctrl.refreshNotices,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: EdgeInsets.symmetric(
            horizontal: isMobile ? 16 : 28,
            vertical: 16,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildPolicyBanner(isDark, pendingCount, ctrl),
              const SizedBox(height: 14),
              _buildFilterBar(ctrl, isDark, isMobile),
              if (errorMsg != null) ...[
                const SizedBox(height: 12),
                _buildInlineErrorBanner(errorMsg, ctrl.refreshNotices),
              ],
              SizedBox(height: isMobile ? 14 : 16),
              if (notices.isEmpty)
                EmptyState(
                  icon: Icons.schedule_outlined,
                  title: 'No Late Arrival Messages Found',
                  description: ctrl.allNotices.isEmpty
                      ? 'Employees have not submitted any late arrival messages yet.'
                      : 'There are no late arrival messages matching your current filter.',
                  actionText: ctrl.allNotices.isEmpty ? null : 'Reset Filters',
                  onAction: ctrl.allNotices.isEmpty ? null : ctrl.resetFilters,
                )
              else
                ListView.separated(
                  shrinkWrap: true,
                  padding: EdgeInsets.zero,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: notices.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 12),
                  itemBuilder: (context, index) => _buildNoticeCard(
                    context,
                    ctrl,
                    notices[index],
                    isDark,
                    isMobile,
                  ),
                ),
            ],
          ),
        ),
      );
    });
  }

  Widget _buildPolicyBanner(
    bool isDark,
    int pendingCount,
    LateArrivalController ctrl,
  ) {
    final hasPending = pendingCount > 0;
    final accent = hasPending ? AppColors.warning : AppColors.info;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: isDark ? 0.12 : 0.08),
        borderRadius: AppDimensions.roundedMedium,
        border: Border.all(color: accent.withValues(alpha: 0.35)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            hasPending ? Icons.pending_actions_rounded : Icons.info_outline_rounded,
            size: 20,
            color: accent,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  hasPending
                      ? '$pendingCount late arrival ${pendingCount == 1 ? 'message' : 'messages'} awaiting review'
                      : 'Approvals do not modify attendance records',
                  style: AppTextStyles.bodySmall(
                    color: isDark
                        ? AppColors.darkTextPrimary
                        : AppColors.lightTextPrimary,
                    weight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Approving a message only acknowledges the employee notice. Check-in, check-out, attendance status, working hours, leave, and payroll remain unchanged.',
                  style: AppTextStyles.caption(
                    color: isDark
                        ? AppColors.darkTextSecondary
                        : AppColors.lightTextSecondary,
                  ),
                ),
              ],
            ),
          ),
          if (hasPending && ctrl.selectedFilter.value != LateArrivalFilter.pending)
            TextButton(
              onPressed: () => ctrl.setFilter(LateArrivalFilter.pending),
              child: Text(
                'View Pending',
                style: AppTextStyles.caption(
                  color: AppColors.primary,
                  weight: FontWeight.w700,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildInlineErrorBanner(String errorMsg, VoidCallback onRetry) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.errorTint,
        borderRadius: AppDimensions.roundedSmall,
        border: Border.all(color: AppColors.error.withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.warning_amber_rounded,
            color: AppColors.error,
            size: 20,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              errorMsg,
              style: AppTextStyles.caption(color: AppColors.error),
            ),
          ),
          TextButton(
            onPressed: onRetry,
            child: Text(
              'Retry',
              style: AppTextStyles.caption(
                color: AppColors.primary,
                weight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterBar(
    LateArrivalController ctrl,
    bool isDark,
    bool isMobile,
  ) {
    final searchField = SearchInput(
      hintText: 'Search employee name, ID, date or message...',
      initialValue: ctrl.searchQuery.value,
      onChanged: ctrl.setSearchQuery,
    );

    final chips = SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final filter in LateArrivalFilter.options) ...[
            _FilterPill(
              label: filter == LateArrivalFilter.today ? "Today's messages" : filter,
              count: ctrl.countForFilter(filter),
              isSelected: ctrl.selectedFilter.value == filter,
              highlightCount: filter == LateArrivalFilter.pending,
              isDark: isDark,
              onTap: () => ctrl.setFilter(filter),
            ),
            const SizedBox(width: 8),
          ],
        ],
      ),
    );

    if (isMobile) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          searchField,
          const SizedBox(height: 10),
          chips,
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        searchField,
        const SizedBox(height: 12),
        chips,
      ],
    );
  }

  Widget _buildNoticeCard(
    BuildContext context,
    LateArrivalController ctrl,
    LateArrivalNotice notice,
    bool isDark,
    bool isMobile,
  ) {
    final cardBg = isDark ? AppColors.darkCard : AppColors.lightCard;
    final border = notice.isPending
        ? AppColors.warning.withValues(alpha: 0.45)
        : (isDark ? AppColors.darkBorder : AppColors.lightBorder);
    final isProcessing = ctrl.processingIds.contains(notice.id);
    final authCheck = ctrl.reviewAuthorizationFor(notice);
    final canAct = notice.isPending && authCheck.allowed;

    return Container(
      padding: const EdgeInsets.all(AppDimensions.space20),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: AppDimensions.roundedLarge,
        border: Border.all(color: border, width: notice.isPending ? 1.2 : 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              EmployeeAvatar(
                initials: notice.initials,
                photoUrl: notice.profileImageUrl,
                size: 42,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      notice.cleanEmployeeName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.bodyMedium(
                        color: isDark
                            ? AppColors.darkTextPrimary
                            : AppColors.lightTextPrimary,
                        weight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      notice.employeeId.isNotEmpty
                          ? notice.employeeId
                          : 'No Employee ID',
                      style: AppTextStyles.caption(
                        color: isDark
                            ? AppColors.darkTextMuted
                            : AppColors.lightTextMuted,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              StatusBadge.fromStatus(notice.status, style: BadgeStyle.pill),
            ],
          ),
          const SizedBox(height: 14),
          const Divider(height: 1),
          const SizedBox(height: 14),
          Wrap(
            spacing: 24,
            runSpacing: 10,
            children: [
              _buildMetaItem('LATE ARRIVAL DATE', notice.formattedDateKey, isDark),
              _buildMetaItem(
                'SUBMITTED (IST)',
                notice.formattedSubmittedAt,
                isDark,
              ),
              if (notice.monthKey.isNotEmpty)
                _buildMetaItem('MONTH', notice.monthKey, isDark),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: isDark ? AppColors.darkInputFill : AppColors.lightInputFill,
              borderRadius: AppDimensions.roundedSmall,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'EMPLOYEE MESSAGE',
                  style: AppTextStyles.caption(
                    color: isDark
                        ? AppColors.darkTextMuted
                        : AppColors.lightTextMuted,
                    weight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  notice.message,
                  style: AppTextStyles.bodySmall(
                    color: isDark
                        ? AppColors.darkTextPrimary
                        : AppColors.lightTextPrimary,
                  ),
                ),
              ],
            ),
          ),
          if (!notice.isPending) ...[
            const SizedBox(height: 12),
            _buildReviewSummary(notice, isDark),
          ] else if (canAct) ...[
            const SizedBox(height: 16),
            _buildPendingActions(context, ctrl, notice, isProcessing, isMobile),
          ] else ...[
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: AppColors.info.withValues(alpha: 0.10),
                borderRadius: AppDimensions.roundedSmall,
                border: Border.all(
                  color: AppColors.info.withValues(alpha: 0.30),
                ),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.lock_outline_rounded,
                    size: 16,
                    color: AppColors.info,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      authCheck.reason ??
                          'Waiting for authorized administrator review.',
                      style: AppTextStyles.caption(
                        color: isDark
                            ? AppColors.darkTextSecondary
                            : AppColors.lightTextSecondary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildPendingActions(
    BuildContext context,
    LateArrivalController ctrl,
    LateArrivalNotice notice,
    bool isProcessing,
    bool isMobile,
  ) {
    final rejectBtn = ActionButton(
      text: 'Reject',
      icon: Icons.close_rounded,
      variant: ButtonVariant.danger,
      isLoading: isProcessing,
      onPressed: isProcessing
          ? null
          : () => _openActionDialog(context, ctrl, notice, isApprove: false),
    );

    final approveBtn = ActionButton(
      text: 'Approve',
      icon: Icons.check_rounded,
      variant: ButtonVariant.primary,
      isLoading: isProcessing,
      onPressed: isProcessing
          ? null
          : () => _openActionDialog(context, ctrl, notice, isApprove: true),
    );

    if (isMobile) {
      return Row(
        children: [
          Expanded(child: rejectBtn),
          const SizedBox(width: 10),
          Expanded(child: approveBtn),
        ],
      );
    }

    return Row(
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        rejectBtn,
        const SizedBox(width: 10),
        approveBtn,
      ],
    );
  }

  Widget _buildReviewSummary(LateArrivalNotice notice, bool isDark) {
    final accent = notice.isApproved ? AppColors.success : AppColors.error;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: isDark ? 0.10 : 0.06),
        borderRadius: AppDimensions.roundedSmall,
        border: Border.all(color: accent.withValues(alpha: 0.30)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 20,
            runSpacing: 8,
            children: [
              _buildMetaItem(
                'DECISION',
                notice.status,
                isDark,
                valueColor: accent,
              ),
              _buildMetaItem(
                'REVIEWED BY',
                notice.reviewerDisplayLabel,
                isDark,
              ),
              _buildMetaItem(
                'REVIEWED (IST)',
                notice.formattedReviewedAt,
                isDark,
              ),
            ],
          ),
          if (notice.hasAdminResponse) ...[
            const SizedBox(height: 10),
            Text(
              notice.isRejected ? 'REJECTION REASON' : 'ADMIN RESPONSE',
              style: AppTextStyles.caption(
                color: accent,
                weight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              notice.adminResponse!,
              style: AppTextStyles.bodySmall(
                color: isDark
                    ? AppColors.darkTextPrimary
                    : AppColors.lightTextPrimary,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildMetaItem(
    String label,
    String value,
    bool isDark, {
    Color? valueColor,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label,
          style: AppTextStyles.caption(
            color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
            weight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: AppTextStyles.bodySmall(
            color: valueColor ??
                (isDark
                    ? AppColors.darkTextPrimary
                    : AppColors.lightTextPrimary),
            weight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}

class _FilterPill extends StatelessWidget {
  final String label;
  final int count;
  final bool isSelected;
  final bool highlightCount;
  final bool isDark;
  final VoidCallback onTap;

  const _FilterPill({
    required this.label,
    required this.count,
    required this.isSelected,
    required this.highlightCount,
    required this.isDark,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: isSelected
              ? AppColors.primary
              : (isDark ? AppColors.darkCard : AppColors.lightCard),
          borderRadius: AppDimensions.roundedFull,
          border: Border.all(
            color: isSelected
                ? AppColors.primary
                : (isDark ? AppColors.darkBorder : AppColors.lightBorder),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: AppTextStyles.caption(
                color: isSelected
                    ? Colors.white
                    : (isDark
                        ? AppColors.darkTextSecondary
                        : AppColors.lightTextSecondary),
                weight: isSelected ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
            if (count > 0) ...[
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                decoration: BoxDecoration(
                  color: isSelected
                      ? Colors.white.withValues(alpha: 0.25)
                      : (highlightCount
                          ? AppColors.warning.withValues(alpha: 0.18)
                          : (isDark
                              ? AppColors.darkBackground
                              : const Color(0xFFE2E8F0))),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  '$count',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    color: isSelected
                        ? Colors.white
                        : (highlightCount
                            ? AppColors.warning
                            : (isDark
                                ? AppColors.darkTextSecondary
                                : AppColors.lightTextSecondary)),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
