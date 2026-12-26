import 'package:flutter/material.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_dimensions.dart';
import '../../../app/theme/app_text_styles.dart';
import '../../../widgets/common/action_button.dart';

class SendNotificationDialog extends StatefulWidget {
  final Future<({bool ok, String message})> Function({
    required String title,
    required String message,
    required String category,
  }) onSend;

  const SendNotificationDialog({super.key, required this.onSend});

  @override
  State<SendNotificationDialog> createState() => _SendNotificationDialogState();
}

class _SendNotificationDialogState extends State<SendNotificationDialog> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _descController = TextEditingController();
  String _category = 'system';
  bool _isSending = false;
  String? _inlineError;

  @override
  void dispose() {
    _titleController.dispose();
    _descController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_isSending) return;
    setState(() => _inlineError = null);
    if (!(_formKey.currentState?.validate() ?? false)) return;

    setState(() => _isSending = true);
    try {
      final result = await widget.onSend(
        title: _titleController.text.trim(),
        message: _descController.text.trim(),
        category: _category,
      );
      if (!mounted) return;
      if (result.ok) {
        Navigator.of(context).pop(result);
      } else {
        setState(() {
          _isSending = false;
          _inlineError = result.message;
        });
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isSending = false;
        _inlineError = 'Failed to send notification: $e';
      });
    }
  }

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
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: (screenWidth - 32).clamp(0.0, 460.0),
          maxHeight: MediaQuery.sizeOf(context).height * 0.88,
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        'Broadcast Notification',
                        style: AppTextStyles.h2(
                          color: isDark
                              ? AppColors.darkTextPrimary
                              : AppColors.lightTextPrimary,
                        ),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close, size: 20),
                      color: isDark
                          ? AppColors.darkTextMuted
                          : AppColors.lightTextMuted,
                      onPressed:
                          _isSending ? null : () => Navigator.of(context).pop(),
                    ),
                  ],
                ),
                Text(
                  'Send announcement or system alert to team members.',
                  style: AppTextStyles.bodySmall(
                    color: isDark
                        ? AppColors.darkTextSecondary
                        : AppColors.lightTextSecondary,
                  ),
                ),
                if (_inlineError != null) ...[
                  const SizedBox(height: 12),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AppColors.error.withValues(alpha: 0.12),
                      borderRadius: AppDimensions.roundedSmall,
                      border: Border.all(
                        color: AppColors.error.withValues(alpha: 0.4),
                      ),
                    ),
                    child: Text(
                      _inlineError!,
                      style: AppTextStyles.caption(
                        color: AppColors.error,
                        weight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                Text(
                  'Title',
                  style: AppTextStyles.caption(weight: FontWeight.w600),
                ),
                const SizedBox(height: 6),
                TextFormField(
                  controller: _titleController,
                  validator: (val) =>
                      val == null || val.trim().isEmpty
                          ? 'Title is required'
                          : null,
                  decoration: const InputDecoration(
                    hintText: 'e.g. Scheduled Maintenance Window',
                    prefixIcon: Icon(Icons.notifications_outlined, size: 18),
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  'Category',
                  style: AppTextStyles.caption(weight: FontWeight.w600),
                ),
                const SizedBox(height: 6),
                DropdownButtonFormField<String>(
                  initialValue: _category,
                  decoration: const InputDecoration(),
                  dropdownColor:
                      isDark ? AppColors.darkCard : AppColors.lightCard,
                  items: const [
                    DropdownMenuItem(
                      value: 'system',
                      child: Text('System Alert'),
                    ),
                    DropdownMenuItem(
                      value: 'attendance',
                      child: Text('Attendance Notice'),
                    ),
                    DropdownMenuItem(
                      value: 'leave',
                      child: Text('Leave Policy'),
                    ),
                    DropdownMenuItem(
                      value: 'task',
                      child: Text('Task Reminder'),
                    ),
                  ],
                  onChanged: (val) {
                    if (val != null) setState(() => _category = val);
                  },
                ),
                const SizedBox(height: 14),
                Text(
                  'Message',
                  style: AppTextStyles.caption(weight: FontWeight.w600),
                ),
                const SizedBox(height: 6),
                TextFormField(
                  controller: _descController,
                  maxLines: 3,
                  validator: (val) =>
                      val == null || val.trim().isEmpty
                          ? 'Message is required'
                          : null,
                  decoration: const InputDecoration(
                    hintText: 'Enter complete notification details...',
                  ),
                ),
                const SizedBox(height: 20),
                Wrap(
                  alignment: WrapAlignment.end,
                  spacing: 10,
                  runSpacing: 8,
                  children: [
                    ActionButton(
                      text: 'Cancel',
                      variant: ButtonVariant.ghost,
                      onPressed:
                          _isSending ? null : () => Navigator.of(context).pop(),
                    ),
                    ActionButton(
                      text: _isSending ? 'Sending...' : 'Send Alert',
                      variant: ButtonVariant.primary,
                      onPressed: _isSending ? null : _submit,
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
