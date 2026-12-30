import 'package:flutter/material.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_dimensions.dart';
import '../../../app/theme/app_text_styles.dart';
import '../../../models/late_arrival_notice.dart';
import '../../../widgets/common/action_button.dart';

/// Confirmation dialog for approving (optional response) or rejecting
/// (mandatory non-whitespace reason) a pending employee late-arrival message.
class LateArrivalActionDialog extends StatefulWidget {
  final LateArrivalNotice notice;
  final bool isApprove;
  final Future<void> Function(String response) onConfirm;

  const LateArrivalActionDialog({
    super.key,
    required this.notice,
    required this.isApprove,
    required this.onConfirm,
  });

  @override
  State<LateArrivalActionDialog> createState() =>
      _LateArrivalActionDialogState();
}

class _LateArrivalActionDialogState extends State<LateArrivalActionDialog> {
  late final TextEditingController _responseController;
  String? _validationError;
  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();
    _responseController = TextEditingController();
  }

  @override
  void dispose() {
    _responseController.dispose();
    super.dispose();
  }

  Future<void> _handleConfirm() async {
    if (_isSubmitting) return;

    final decision = widget.isApprove
        ? LateArrivalStatus.approved
        : LateArrivalStatus.rejected;
    final raw = _responseController.text;
    final err = LateArrivalNotice.validateAdminResponse(
      decision: decision,
      response: raw,
    );
    if (err != null) {
      setState(() => _validationError = err);
      return;
    }

    setState(() {
      _validationError = null;
      _isSubmitting = true;
    });

    try {
      await widget.onConfirm(raw.trim());
      if (mounted) {
        Navigator.of(context).pop();
      }
    } catch (_) {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final actionColor = widget.isApprove ? AppColors.success : AppColors.error;
    final actionWord = widget.isApprove ? 'Approve' : 'Reject';
    final screenWidth = MediaQuery.sizeOf(context).width;

    return PopScope(
      canPop: !_isSubmitting,
      child: Dialog(
        backgroundColor: isDark ? AppColors.darkCard : AppColors.lightCard,
        shape: RoundedRectangleBorder(
          borderRadius: AppDimensions.roundedLarge,
          side: BorderSide(
            color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
          ),
        ),
        child: SingleChildScrollView(
          child: Container(
            width: (screenWidth - 48).clamp(0.0, 480.0),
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
                        widget.isApprove
                            ? Icons.check_circle_outline_rounded
                            : Icons.cancel_outlined,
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
                            '$actionWord Late Arrival Message',
                            style: AppTextStyles.h2(
                              color: isDark
                                  ? AppColors.darkTextPrimary
                                  : AppColors.lightTextPrimary,
                            ),
                          ),
                          Text(
                            '${widget.notice.cleanEmployeeName} (${widget.notice.employeeId})',
                            style: AppTextStyles.bodySmall(
                              color: isDark
                                  ? AppColors.darkTextSecondary
                                  : AppColors.lightTextSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: isDark
                        ? AppColors.darkInputFill
                        : const Color(0xFFF1F5F9),
                    borderRadius: AppDimensions.roundedMedium,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _DetailRow(
                        label: 'Late Date',
                        value: widget.notice.formattedDateKey,
                      ),
                      const SizedBox(height: 6),
                      _DetailRow(
                        label: 'Submitted',
                        value: widget.notice.formattedSubmittedAt,
                      ),
                      const SizedBox(height: 6),
                      _DetailRow(
                        label: 'Message',
                        value: widget.notice.message,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Text(
                      widget.isApprove
                          ? 'Admin Response (Optional)'
                          : 'Rejection Reason *',
                      style: AppTextStyles.caption(
                        color: isDark
                            ? AppColors.darkTextSecondary
                            : AppColors.lightTextSecondary,
                        weight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                TextField(
                  controller: _responseController,
                  enabled: !_isSubmitting,
                  maxLines: 3,
                  maxLength: LateArrivalNotice.maxAdminResponseChars,
                  onChanged: (_) {
                    if (_validationError != null) {
                      setState(() => _validationError = null);
                    }
                  },
                  style: AppTextStyles.bodySmall(
                    color: isDark
                        ? AppColors.darkTextPrimary
                        : AppColors.lightTextPrimary,
                  ),
                  decoration: InputDecoration(
                    hintText: widget.isApprove
                        ? 'Add an optional note for the employee...'
                        : 'Enter mandatory reason for rejecting this message...',
                    hintStyle: AppTextStyles.bodySmall(
                      color: isDark
                          ? AppColors.darkTextMuted
                          : AppColors.lightTextMuted,
                    ),
                    errorText: _validationError,
                    filled: true,
                    fillColor: isDark
                        ? AppColors.darkBackground
                        : AppColors.lightBackground,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: AppDimensions.roundedSmall,
                      borderSide: BorderSide(
                        color: isDark
                            ? AppColors.darkBorder
                            : AppColors.lightBorder,
                      ),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: AppDimensions.roundedSmall,
                      borderSide: BorderSide(
                        color: isDark
                            ? AppColors.darkBorder
                            : AppColors.lightBorder,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.info.withValues(alpha: 0.10),
                    borderRadius: AppDimensions.roundedSmall,
                    border: Border.all(
                      color: AppColors.info.withValues(alpha: 0.30),
                    ),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(
                        Icons.info_outline_rounded,
                        size: 16,
                        color: AppColors.info,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'This action is final and only updates the late arrival message status. It does NOT modify attendance records, working hours, leave, or payroll.',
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
                const SizedBox(height: 20),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    ActionButton(
                      text: 'Cancel',
                      variant: ButtonVariant.ghost,
                      onPressed: _isSubmitting
                          ? null
                          : () => Navigator.of(context).pop(),
                    ),
                    const SizedBox(width: 12),
                    ActionButton(
                      text: _isSubmitting ? 'Processing...' : actionWord,
                      icon: widget.isApprove
                          ? Icons.check_rounded
                          : Icons.close_rounded,
                      variant: widget.isApprove
                          ? ButtonVariant.primary
                          : ButtonVariant.danger,
                      isLoading: _isSubmitting,
                      onPressed: _isSubmitting ? null : _handleConfirm,
                    ),
                  ],
                ),
              ],
            ),
          ),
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
          width: 78,
          child: Text(
            label,
            style: AppTextStyles.caption(
              color: isDark
                  ? AppColors.darkTextMuted
                  : AppColors.lightTextMuted,
              weight: FontWeight.w600,
            ),
          ),
        ),
        Expanded(
          child: Text(
            value,
            style: AppTextStyles.bodySmall(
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
