import 'package:flutter/material.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_dimensions.dart';
import '../../../app/theme/app_text_styles.dart';
import '../../../widgets/common/action_button.dart';

class SendNotificationDialog extends StatefulWidget {
  final Future<void> Function({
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

  @override
  void dispose() {
    _titleController.dispose();
    _descController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_formKey.currentState?.validate() ?? false) {
      setState(() => _isSending = true);
      try {
        await widget.onSend(
          title: _titleController.text.trim(),
          message: _descController.text.trim(),
          category: _category,
        );
        if (mounted) Navigator.of(context).pop();
      } catch (e) {
        if (mounted) setState(() => _isSending = false);
      }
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
      child: Container(
        width: (screenWidth - 48).clamp(0.0, 460.0),
        padding: const EdgeInsets.all(AppDimensions.space24),
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Broadcast Notification',
                    style: AppTextStyles.h2(
                      color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close, size: 20),
                    color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              Text(
                'Send announcement or system alert to team members.',
                style: AppTextStyles.bodySmall(
                  color: isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary,
                ),
              ),

              const SizedBox(height: 20),

              // Notification Title
              Text('Title', style: AppTextStyles.caption(weight: FontWeight.w600)),
              const SizedBox(height: 6),
              TextFormField(
                controller: _titleController,
                validator: (val) => val == null || val.isEmpty ? 'Title is required' : null,
                decoration: const InputDecoration(
                  hintText: 'e.g. Scheduled Maintenance Window',
                  prefixIcon: Icon(Icons.notifications_outlined, size: 18),
                ),
              ),

              const SizedBox(height: 14),

              // Category
              Text('Category', style: AppTextStyles.caption(weight: FontWeight.w600)),
              const SizedBox(height: 6),
              DropdownButtonFormField<String>(
                initialValue: _category,
                decoration: const InputDecoration(),
                dropdownColor: isDark ? AppColors.darkCard : AppColors.lightCard,
                items: const [
                  DropdownMenuItem(value: 'system', child: Text('System Alert')),
                  DropdownMenuItem(value: 'attendance', child: Text('Attendance Notice')),
                  DropdownMenuItem(value: 'leave', child: Text('Leave Policy')),
                  DropdownMenuItem(value: 'task', child: Text('Task Reminder')),
                ],
                onChanged: (val) => setState(() => _category = val!),
              ),

              const SizedBox(height: 14),

              // Message Description
              Text('Message', style: AppTextStyles.caption(weight: FontWeight.w600)),
              const SizedBox(height: 6),
              TextFormField(
                controller: _descController,
                maxLines: 3,
                validator: (val) => val == null || val.isEmpty ? 'Message is required' : null,
                decoration: const InputDecoration(
                  hintText: 'Enter complete notification details...',
                ),
              ),

              const SizedBox(height: 24),

              // Actions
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
                    text: _isSending ? 'Sending...' : 'Send Alert',
                    variant: ButtonVariant.primary,
                    onPressed: _isSending ? () {} : _submit,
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
