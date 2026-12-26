import 'package:flutter/material.dart';
import 'package:get/get.dart' hide ScreenType;
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_dimensions.dart';
import '../../../app/theme/app_text_styles.dart';
import '../../../core/responsive/screen_type.dart';
import '../../../models/leave_request.dart';
import '../../../widgets/common/action_button.dart';
import '../../../widgets/common/employee_avatar.dart';
import '../../../widgets/common/empty_state.dart';
import '../../../widgets/common/search_input.dart';
import '../../../widgets/common/shimmer_loading.dart';
import '../../../widgets/common/status_badge.dart';
import '../controllers/leave_controller.dart';
import '../widgets/leave_action_dialog.dart';

/// Pure GetX Leave Requests screen. Contains ZERO legacy ChangeNotifier dependencies.
class LeaveRequestsScreen extends StatelessWidget {
  final LeaveController? controller;

  const LeaveRequestsScreen({super.key, this.controller});

  void _openConfirmDialog(
    BuildContext context,
    LeaveController ctrl,
    LeaveRequest request,
    bool isApprove,
  ) {
    final messenger = ScaffoldMessenger.of(context);
    showDialog(
      context: context,
      builder: (_) => LeaveActionDialog(
        request: request,
        isApprove: isApprove,
        onConfirm: (remarks) async {
          final res = isApprove
              ? await ctrl.approveRequest(request, adminRemarks: remarks)
              : await ctrl.rejectRequest(request, adminRemarks: remarks);

          messenger.showSnackBar(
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
    final ctrl = controller ?? LeaveController.to;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isMobile = ResponsiveBreakpoints.isMobile(context);

    return Obx(() {
      if (ctrl.isLoading.value && ctrl.allRequests.isEmpty) {
        return const LeaveRequestsSkeleton();
      }

      final errorMsg = ctrl.errorMessage.value;
      if (errorMsg != null && ctrl.allRequests.isEmpty) {
        return Center(
          child: Padding(
            padding: const EdgeInsets.all(40),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.error_outline,
                  color: AppColors.error,
                  size: 48,
                ),
                const SizedBox(height: 16),
                Text(
                  'Failed to load leave requests',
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
                  icon: Icons.refresh,
                  text: 'Retry',
                  variant: ButtonVariant.primary,
                  onPressed: ctrl.refreshLeaves,
                ),
              ],
            ),
          ),
        );
      }

      final requests = ctrl.filteredRequests;

      return RefreshIndicator(
        color: AppColors.primary,
        backgroundColor: isDark ? AppColors.darkCard : AppColors.lightCard,
        onRefresh: ctrl.refreshLeaves,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: EdgeInsets.symmetric(
            horizontal: isMobile ? 16 : 28,
            vertical: 16,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildFilterBar(ctrl, isDark, isMobile),
              if (errorMsg != null) ...[
                const SizedBox(height: 12),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.errorTint,
                    borderRadius: AppDimensions.roundedSmall,
                    border: Border.all(
                      color: AppColors.error.withValues(alpha: 0.3),
                    ),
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
                        onPressed: ctrl.refreshLeaves,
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
                ),
              ],
              SizedBox(height: isMobile ? 14 : 16),
              if (requests.isEmpty)
                EmptyState(
                  icon: Icons.description_outlined,
                  title: 'No Leave Requests Found',
                  description: ctrl.allRequests.isEmpty
                      ? 'There are currently no leave requests recorded.'
                      : 'There are no leave requests matching your current filters.',
                  actionText: ctrl.allRequests.isEmpty ? null : 'Reset Filters',
                  onAction: ctrl.allRequests.isEmpty ? null : ctrl.resetFilters,
                )
              else
                ListView.separated(
                  shrinkWrap: true,
                  padding: EdgeInsets.zero,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: requests.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 12),
                  itemBuilder: (context, index) => _buildLeaveCard(
                    context,
                    ctrl,
                    requests[index],
                    isDark,
                  ),
                ),
            ],
          ),
        ),
      );
    });
  }

  Widget _buildFilterBar(
    LeaveController ctrl,
    bool isDark,
    bool isMobile,
  ) {
    final searchField = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          'Search',
          style: AppTextStyles.caption(
            color: isDark
                ? AppColors.darkTextPrimary
                : AppColors.lightTextPrimary,
            weight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 6),
        SearchInput(
          hintText: 'Search employee, ID or reason...',
          initialValue: ctrl.searchQuery.value,
          onChanged: ctrl.setSearchQuery,
        ),
      ],
    );

    final statusDropdown = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          'Leave Status',
          style: AppTextStyles.caption(
            color: isDark
                ? AppColors.darkTextPrimary
                : AppColors.lightTextPrimary,
            weight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 6),
        _buildDropdown(
          isDark,
          width: isMobile ? null : 160,
          value: ctrl.statusFilter.value,
          items: const ['All', 'Pending', 'Approved', 'Rejected'],
          onChanged: (val) {
            if (val != null) ctrl.setStatusFilter(val);
          },
        ),
      ],
    );

    final typeItems = ctrl.availableLeaveTypes;
    final currentType = typeItems.contains(ctrl.typeFilter.value)
        ? ctrl.typeFilter.value
        : 'All';

    final typeDropdown = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          'Leave Type',
          style: AppTextStyles.caption(
            color: isDark
                ? AppColors.darkTextPrimary
                : AppColors.lightTextPrimary,
            weight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 6),
        _buildDropdown(
          isDark,
          width: isMobile ? null : 185,
          value: currentType,
          items: typeItems,
          onChanged: (val) {
            if (val != null) ctrl.setTypeFilter(val);
          },
        ),
      ],
    );

    if (isMobile) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          searchField,
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: statusDropdown),
              const SizedBox(width: 10),
              Expanded(child: typeDropdown),
            ],
          ),
        ],
      );
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: searchField),
        const SizedBox(width: 14),
        statusDropdown,
        const SizedBox(width: 12),
        typeDropdown,
      ],
    );
  }

  Widget _buildDropdown(
    bool isDark, {
    required String value,
    required List<String> items,
    required ValueChanged<String?> onChanged,
    double? width,
  }) {
    final container = Container(
      height: 42,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkCard : AppColors.lightCard,
        borderRadius: AppDimensions.roundedMedium,
        border: Border.all(
          color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
          width: 1,
        ),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: value,
          isExpanded: true,
          icon: Icon(
            Icons.keyboard_arrow_down,
            color: isDark
                ? AppColors.darkTextSecondary
                : AppColors.lightTextSecondary,
          ),
          dropdownColor: isDark ? AppColors.darkCard : AppColors.lightCard,
          style: AppTextStyles.body(
            color: isDark
                ? AppColors.darkTextPrimary
                : AppColors.lightTextPrimary,
          ),
          items: items
              .map(
                (item) => DropdownMenuItem<String>(
                  value: item,
                  child: Text(item, maxLines: 1, overflow: TextOverflow.ellipsis),
                ),
              )
              .toList(),
          onChanged: onChanged,
        ),
      ),
    );

    return width != null ? SizedBox(width: width, child: container) : container;
  }

  Widget _buildLeaveCard(
    BuildContext context,
    LeaveController ctrl,
    LeaveRequest req,
    bool isDark,
  ) {
    final cardBg = isDark ? AppColors.darkCard : AppColors.lightCard;
    final border = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    final isProcessing = ctrl.processingIds.contains(req.id);

    return Container(
      padding: const EdgeInsets.all(AppDimensions.space20),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: AppDimensions.roundedLarge,
        border: Border.all(color: border, width: 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Row(
                  children: [
                    EmployeeAvatar(
                      initials: req.initials,
                      photoUrl: req.photoUrl,
                      size: 40,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            req.employeeName,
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
                            req.employeeId,
                            style: AppTextStyles.caption(
                              color: isDark
                                  ? AppColors.darkTextMuted
                                  : AppColors.lightTextMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              StatusBadge.fromStatus(req.status, style: BadgeStyle.pill),
            ],
          ),
          const SizedBox(height: 14),
          const Divider(height: 1),
          const SizedBox(height: 14),
          Wrap(
            spacing: 24,
            runSpacing: 10,
            children: [
              _buildMetaItem('LEAVE TYPE', req.leaveType, isDark),
              _buildMetaItem('DATES', req.dateRange, isDark),
              _buildMetaItem('DURATION', req.duration, isDark),
              _buildMetaItem('APPLIED', req.appliedTime, isDark),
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
                  'Reason:',
                  style: AppTextStyles.caption(
                    color: isDark
                        ? AppColors.darkTextMuted
                        : AppColors.lightTextMuted,
                    weight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  req.reason,
                  style: AppTextStyles.body(
                    color: isDark
                        ? AppColors.darkTextSecondary
                        : AppColors.lightTextSecondary,
                  ),
                ),
              ],
            ),
          ),
          if (req.adminRemarks != null && req.adminRemarks!.trim().isNotEmpty) ...[
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: req.isApproved
                    ? AppColors.successTint
                    : (req.isRejected
                        ? AppColors.errorTint
                        : (isDark
                            ? AppColors.darkInputFill
                            : AppColors.lightInputFill)),
                borderRadius: AppDimensions.roundedSmall,
                border: Border.all(
                  color: req.isApproved
                      ? AppColors.success.withValues(alpha: 0.25)
                      : (req.isRejected
                          ? AppColors.error.withValues(alpha: 0.25)
                          : border),
                ),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    req.isApproved
                        ? Icons.check_circle_outline
                        : (req.isRejected
                            ? Icons.cancel_outlined
                            : Icons.info_outline),
                    size: 16,
                    color: req.isApproved
                        ? AppColors.success
                        : (req.isRejected
                            ? AppColors.error
                            : AppColors.primary),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Admin remarks: ${req.adminRemarks}',
                      style: AppTextStyles.bodySmall(
                        color: isDark
                            ? AppColors.darkTextSecondary
                            : AppColors.lightTextSecondary,
                        weight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (req.isPending && ctrl.canProcessLeaves) ...[
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                ActionButton(
                  icon: Icons.cancel_outlined,
                  text: isProcessing ? 'Working...' : 'Reject',
                  variant: ButtonVariant.danger,
                  onPressed: isProcessing
                      ? null
                      : () => _openConfirmDialog(context, ctrl, req, false),
                ),
                const SizedBox(width: 12),
                ActionButton(
                  icon: Icons.check_circle_outline,
                  text: isProcessing ? 'Working...' : 'Approve',
                  variant: ButtonVariant.primary,
                  onPressed: isProcessing
                      ? null
                      : () => _openConfirmDialog(context, ctrl, req, true),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildMetaItem(String label, String value, bool isDark) {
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
        const SizedBox(height: 3),
        Text(
          value,
          style: AppTextStyles.bodySmall(
            color: isDark
                ? AppColors.darkTextPrimary
                : AppColors.lightTextPrimary,
            weight: FontWeight.w500,
          ),
        ),
      ],
    );
  }
}
