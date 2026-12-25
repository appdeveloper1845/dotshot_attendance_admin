import 'package:flutter/material.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_dimensions.dart';
import '../../../app/theme/app_text_styles.dart';
import '../../../models/leave_request.dart';
import '../../../widgets/common/action_button.dart';

class LeaveActionDialog extends StatefulWidget {
  final LeaveRequest request;
  final bool isApprove;
  final void Function(String remarks) onConfirm;

  const LeaveActionDialog({
    super.key,
    required this.request,
    required this.isApprove,
    required this.onConfirm,
  });

  @override
  State<LeaveActionDialog> createState() => _LeaveActionDialogState();
}

class _LeaveActionDialogState extends State<LeaveActionDialog> {
  late final TextEditingController _remarksController;

  @override
  void initState() {
    super.initState();
    _remarksController = TextEditingController(
      text: widget.isApprove ? 'Approved by Admin' : 'Declined by Admin',
    );
  }

  @override
  void dispose() {
    _remarksController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final actionColor = widget.isApprove ? AppColors.success : AppColors.error;
    final actionWord = widget.isApprove ? 'Approve' : 'Reject';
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
        width: (screenWidth - 48).clamp(0.0, 460.0),
        padding: const EdgeInsets.all(AppDimensions.space24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: actionColor.withValues(alpha: 0.15),
                    borderRadius: AppDimensions.roundedMedium,
                  ),
                  child: Icon(
                    widget.isApprove ? Icons.check_circle_outline : Icons.cancel_outlined,
                    color: actionColor,
                    size: 22,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '$actionWord Leave Request',
                        style: AppTextStyles.h2(
                          color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
                        ),
                      ),
                      Text(
                        widget.request.employeeName,
                        style: AppTextStyles.bodySmall(
                          color: isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),

            const SizedBox(height: 18),

            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF141D30) : const Color(0xFFF1F5F9),
                borderRadius: AppDimensions.roundedMedium,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _DetailRow(label: 'Leave Type', value: widget.request.leaveType),
                  const SizedBox(height: 6),
                  _DetailRow(label: 'Duration', value: '${widget.request.dateRange} (${widget.request.duration})'),
                  const SizedBox(height: 6),
                  _DetailRow(label: 'Reason', value: widget.request.reason),
                ],
              ),
            ),

            const SizedBox(height: 16),

            Text(
              'Admin Remarks / Notes:',
              style: AppTextStyles.caption(
                color: isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary,
                weight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 6),
            TextField(
              controller: _remarksController,
              maxLines: 2,
              style: AppTextStyles.bodySmall(
                color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
              ),
              decoration: InputDecoration(
                hintText: 'Enter reason or remarks for employee...',
                hintStyle: AppTextStyles.bodySmall(
                  color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
                ),
                filled: true,
                fillColor: isDark ? AppColors.darkBackground : AppColors.lightBackground,
                contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                border: OutlineInputBorder(
                  borderRadius: AppDimensions.roundedSmall,
                  borderSide: BorderSide(
                    color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                  ),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: AppDimensions.roundedSmall,
                  borderSide: BorderSide(
                    color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                  ),
                ),
              ),
            ),

            const SizedBox(height: 14),

            Text(
              'This decision will be updated in Cloud Firestore, synchronizing the attendance calendar and notifying the employee.',
              style: AppTextStyles.caption(
                color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
              ),
            ),

            const SizedBox(height: 20),

            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                ActionButton(
                  text: 'Cancel',
                  variant: ButtonVariant.ghost,
                  onPressed: () => Navigator.of(context).pop(),
                ),
                const SizedBox(width: 12),
                ActionButton(
                  text: actionWord,
                  variant: widget.isApprove ? ButtonVariant.primary : ButtonVariant.danger,
                  onPressed: () {
                    widget.onConfirm(_remarksController.text.trim());
                    Navigator.of(context).pop();
                  },
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  final String label;
  final String value;

  const _DetailRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 85,
          child: Text(
            label,
            style: AppTextStyles.caption(
              color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
              weight: FontWeight.w600,
            ),
          ),
        ),
        Expanded(
          child: Text(
            value,
            style: AppTextStyles.bodySmall(
              color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
            ),
          ),
        ),
      ],
    );
  }
}
