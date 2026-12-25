import 'package:flutter/material.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_dimensions.dart';
import '../../../app/theme/app_text_styles.dart';
import '../../../core/responsive/screen_type.dart';
import '../../../models/leave_request.dart';
import '../../../repositories/leave_repository.dart';
import '../../../widgets/common/action_button.dart';
import '../../../widgets/common/employee_avatar.dart';
import '../../../widgets/common/empty_state.dart';
import '../../../widgets/common/search_input.dart';
import '../../../widgets/common/shimmer_loading.dart';
import '../../../widgets/common/status_badge.dart';
import '../widgets/leave_action_dialog.dart';
import '../../../core/services/auth_service.dart';

class LeaveRequestsScreen extends StatefulWidget {
  final LeaveRepository leaveRepo;
  final AuthService? authService;

  const LeaveRequestsScreen({
    super.key,
    required this.leaveRepo,
    this.authService,
  });

  @override
  State<LeaveRequestsScreen> createState() => _LeaveRequestsScreenState();
}

class _LeaveRequestsScreenState extends State<LeaveRequestsScreen> {
  void _openConfirmDialog(LeaveRequest request, bool isApprove) {
    final currentAdmin = widget.authService?.currentUser;
    final messenger = ScaffoldMessenger.of(context);
    showDialog(
      context: context,
      builder: (context) => LeaveActionDialog(
        request: request,
        isApprove: isApprove,
        onConfirm: (remarks) async {
          try {
            if (isApprove) {
              await widget.leaveRepo.approveRequest(
                request.id,
                adminRemarks: remarks.isNotEmpty ? remarks : 'Approved by Admin',
                adminUid: currentAdmin?.id ?? 'admin',
                adminName: currentAdmin?.name ?? 'Administrator',
              );
            } else {
              await widget.leaveRepo.rejectRequest(
                request.id,
                adminRemarks: remarks.isNotEmpty ? remarks : 'Declined by Admin',
                adminUid: currentAdmin?.id ?? 'admin',
                adminName: currentAdmin?.name ?? 'Administrator',
              );
            }
            messenger.showSnackBar(
              SnackBar(
                backgroundColor: isApprove ? AppColors.success : AppColors.error,
                content: Text(
                  'Leave request for ${request.employeeName} has been ${isApprove ? 'approved' : 'rejected'}.',
                  style: AppTextStyles.body(color: Colors.white),
                ),
              ),
            );
          } catch (e) {
            messenger.showSnackBar(
              SnackBar(
                backgroundColor: AppColors.error,
                content: Text(
                  'Failed to process leave: $e',
                  style: AppTextStyles.body(color: Colors.white),
                ),
              ),
            );
          }
        },
      ),
    );
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        widget.leaveRepo.initStream();
      }
    });
  }

  @override
  void didUpdateWidget(covariant LeaveRequestsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.leaveRepo != widget.leaveRepo) {
      widget.leaveRepo.initStream();
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isMobile = ResponsiveBreakpoints.isMobile(context);
    final repo = widget.leaveRepo;

    return ListenableBuilder(
      listenable: repo,
      builder: (context, _) {
        if (repo.isLoading && repo.allRequests.isEmpty) {
          return const LeaveRequestsSkeleton();
        }

        if (repo.errorMessage != null && repo.allRequests.isEmpty) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(40),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.error_outline, color: AppColors.error, size: 48),
                  const SizedBox(height: 16),
                  Text(
                    'Failed to load leave requests',
                    style: AppTextStyles.h3(
                      color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    repo.errorMessage!,
                    textAlign: TextAlign.center,
                    style: AppTextStyles.body(color: AppColors.error),
                  ),
                  const SizedBox(height: 20),
                  ActionButton(
                    icon: Icons.refresh,
                    text: 'Retry',
                    variant: ButtonVariant.primary,
                    onPressed: () => repo.refresh(),
                  ),
                ],
              ),
            ),
          );
        }

        final requests = repo.requests;

        return SingleChildScrollView(
          padding: EdgeInsets.symmetric(
            horizontal: isMobile ? 16 : 28,
            vertical: 16,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildFilterBar(context, isDark, isMobile),
              if (repo.errorMessage != null) ...[
                const SizedBox(height: 12),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  decoration: BoxDecoration(
                    color: AppColors.error.withValues(alpha: 0.12),
                    borderRadius: AppDimensions.roundedSmall,
                    border: Border.all(color: AppColors.error.withValues(alpha: 0.3)),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.warning_amber_rounded, color: AppColors.error, size: 20),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          repo.errorMessage!,
                          style: AppTextStyles.caption(color: AppColors.error),
                        ),
                      ),
                      TextButton(
                        onPressed: () => repo.refresh(),
                        child: Text('Retry', style: AppTextStyles.caption(color: AppColors.error, weight: FontWeight.bold)),
                      ),
                    ],
                  ),
                ),
              ],

              SizedBox(height: isMobile ? 14 : 16),

              // Content: List of cards or Empty State
              if (requests.isEmpty)
                EmptyState(
                  icon: Icons.description_outlined,
                  title: 'No Leave Requests Found',
                  description: repo.allRequests.isEmpty
                      ? 'There are currently no leave requests recorded in Firestore.'
                      : 'There are no leave requests matching your current filters.',
                  actionText: repo.allRequests.isEmpty ? null : 'Reset Filters',
                  onAction: repo.allRequests.isEmpty
                      ? null
                      : () {
                          repo.setSearchQuery('');
                          repo.setStatusFilter('All');
                          repo.setTypeFilter('All');
                        },
                )
              else
                ListView.separated(
                  shrinkWrap: true,
                  padding: EdgeInsets.zero,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: requests.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 12),
                  itemBuilder: (context, index) {
                    final req = requests[index];
                    return _buildLeaveCard(context, req, isDark, isMobile);
                  },
                ),
            ],
          ),
        );
      },
    );
  }



  Widget _buildFilterBar(BuildContext context, bool isDark, bool isMobile) {
    final repo = widget.leaveRepo;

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
          initialValue: repo.searchQuery,
          onChanged: repo.setSearchQuery,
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
          context,
          isDark,
          width: isMobile ? null : 160,
          value: repo.statusFilter,
          items: const ['All', 'Pending', 'Approved', 'Rejected'],
          onChanged: (val) {
            if (val != null) repo.setStatusFilter(val);
          },
        ),
      ],
    );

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
          context,
          isDark,
          width: isMobile ? null : 180,
          value: repo.typeFilter,
          items: const [
            'All',
            'Personal Work',
            'Medical Leave',
            'Casual Leave',
            'Vacation',
          ],
          onChanged: (val) {
            if (val != null) repo.setTypeFilter(val);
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
    BuildContext context,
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
            color: isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary,
          ),
          dropdownColor: isDark ? AppColors.darkCard : AppColors.lightCard,
          style: AppTextStyles.body(
            color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
          ),
          items: items.map((item) {
            return DropdownMenuItem<String>(
              value: item,
              child: Text(item),
            );
          }).toList(),
          onChanged: onChanged,
        ),
      ),
    );

    if (width != null) {
      return SizedBox(width: width, child: container);
    }
    return container;
  }

  Widget _buildLeaveCard(
    BuildContext context,
    LeaveRequest req,
    bool isDark,
    bool isMobile,
  ) {
    final cardBg = isDark ? AppColors.darkCard : AppColors.lightCard;
    final border = isDark ? AppColors.darkBorder : AppColors.lightBorder;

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
          // Header: Employee, ID, Status
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  EmployeeAvatar(initials: req.initials, size: 40),
                  const SizedBox(width: 12),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        req.employeeName,
                        style: AppTextStyles.bodyMedium(
                          color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
                          weight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        req.employeeId,
                        style: AppTextStyles.caption(
                          color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              StatusBadge.fromStatus(req.status, style: BadgeStyle.pill),
            ],
          ),

          const SizedBox(height: 14),
          const Divider(height: 1),
          const SizedBox(height: 14),

          // Details Grid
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

          // Reason Box
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF131A29) : const Color(0xFFF1F5F9),
              borderRadius: AppDimensions.roundedSmall,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Reason:',
                  style: AppTextStyles.caption(
                    color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
                    weight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  req.reason,
                  style: AppTextStyles.body(
                    color: isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary,
                  ),
                ),
              ],
            ),
          ),

          // Admin remarks if available
          if (req.adminRemarks != null && req.adminRemarks!.trim().isNotEmpty) ...[
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: req.isApproved
                    ? AppColors.success.withValues(alpha: 0.08)
                    : (req.isRejected
                        ? AppColors.error.withValues(alpha: 0.08)
                        : (isDark ? const Color(0xFF131A29) : const Color(0xFFF1F5F9))),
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
                        : (req.isRejected ? Icons.cancel_outlined : Icons.info_outline),
                    size: 16,
                    color: req.isApproved
                        ? AppColors.success
                        : (req.isRejected ? AppColors.error : AppColors.primary),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Admin remarks: ${req.adminRemarks}',
                      style: AppTextStyles.bodySmall(
                        color: isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary,
                        weight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],

          // Action buttons if status is Pending
          if (req.isPending) ...[
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                ActionButton(
                  icon: Icons.cancel_outlined,
                  text: 'Reject',
                  variant: ButtonVariant.danger,
                  onPressed: () => _openConfirmDialog(req, false),
                ),
                const SizedBox(width: 12),
                ActionButton(
                  icon: Icons.check_circle_outline,
                  text: 'Approve',
                  variant: ButtonVariant.primary,
                  onPressed: () => _openConfirmDialog(req, true),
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
            color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
            weight: FontWeight.w500,
          ),
        ),
      ],
    );
  }
}
