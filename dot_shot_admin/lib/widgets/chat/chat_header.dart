import 'package:flutter/material.dart';
import '../../app/theme/app_colors.dart';
import '../../app/theme/app_dimensions.dart';
import '../../app/theme/app_text_styles.dart';
import '../../models/chat_conversation_model.dart';
import '../common/employee_avatar.dart';

class ChatHeader extends StatelessWidget {
  final ChatConversationModel conversation;
  final VoidCallback? onBack;
  final VoidCallback? onSimulateReply;
  final VoidCallback? onClearChat;
  final VoidCallback? onToggleAutoReply;
  final bool autoReplyEnabled;

  const ChatHeader({
    super.key,
    required this.conversation,
    this.onBack,
    this.onSimulateReply,
    this.onClearChat,
    this.onToggleAutoReply,
    this.autoReplyEnabled = true,
  });

  void _showEmployeeInfoDialog(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          backgroundColor: isDark ? AppColors.darkCard : AppColors.lightCard,
          shape: RoundedRectangleBorder(
            borderRadius: AppDimensions.roundedLarge,
            side: BorderSide(
              color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
            ),
          ),
          title: Row(
            children: [
              EmployeeAvatar(
                initials: conversation.employeeInitials,
                photoUrl: conversation.photoUrl,
                size: 40,
                isCircle: true,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      conversation.employeeName,
                      style: AppTextStyles.h3(
                        color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
                      ),
                    ),
                    Text(
                      conversation.employeeId,
                      style: AppTextStyles.caption(
                        color: AppColors.primary,
                        weight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _infoRow('Employee ID', conversation.employeeId, isDark),
              const SizedBox(height: 10),
              _infoRow('Department', conversation.employeeDepartment, isDark),
              const SizedBox(height: 10),
              _infoRow(
                'Work Email',
                conversation.employeeEmail.isNotEmpty
                    ? conversation.employeeEmail
                    : 'Not specified',
                isDark,
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(
                'Close',
                style: AppTextStyles.button(color: AppColors.primary),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _infoRow(String label, String value, bool isDark, {Color? statusColor}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: AppTextStyles.caption(
            color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
          ),
        ),
        Text(
          value,
          style: AppTextStyles.bodySmall(
            color: statusColor ?? (isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary),
            weight: FontWeight.w600,
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final screenWidth = MediaQuery.sizeOf(context).width;
    final isCompact = screenWidth < 500;

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: isCompact ? 14 : 20,
        vertical: 12,
      ),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkCard : AppColors.lightCard,
        border: Border(
          bottom: BorderSide(
            color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
            width: 1,
          ),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          // Mobile Back Button with comfortable touch target and margin
          if (onBack != null) ...[
            GestureDetector(
              onTap: onBack,
              child: Container(
                width: 36,
                height: 36,
                margin: const EdgeInsets.only(right: 12),
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF141D30) : const Color(0xFFF1F5F9),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                  ),
                ),
                child: Icon(
                  Icons.arrow_back_ios_new_rounded,
                  size: 15,
                  color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
                ),
              ),
            ),
          ],

          // Profile Avatar
          Hero(
            tag: 'chat_avatar_${conversation.id}',
            child: Material(
              type: MaterialType.transparency,
              child: EmployeeAvatar(
                initials: conversation.employeeInitials,
                photoUrl: conversation.photoUrl,
                size: 44,
                isCircle: true,
              ),
            ),
          ),

          const SizedBox(width: 14),

          // Employee info
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              children: [
                // User Name & Employee ID Badge Row
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Flexible(
                      child: Text(
                        conversation.employeeName,
                        style: AppTextStyles.h3(
                          color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
                        ).copyWith(
                          fontWeight: FontWeight.w700,
                          fontSize: isCompact ? 15 : 16,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                      decoration: BoxDecoration(
                        color: AppColors.primary.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(
                          color: AppColors.primary.withValues(alpha: 0.25),
                          width: 0.8,
                        ),
                      ),
                      child: Text(
                        conversation.employeeId,
                        style: AppTextStyles.caption(
                          color: AppColors.primary,
                          weight: FontWeight.w700,
                        ).copyWith(fontSize: 11),
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 3),

                // Department / Email Subtitle
                Text(
                  conversation.employeeDepartment.isNotEmpty
                      ? conversation.employeeDepartment
                      : (conversation.employeeEmail.isNotEmpty
                          ? conversation.employeeEmail
                          : 'DotShot Employee'),
                  style: AppTextStyles.caption(
                    color: isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary,
                  ).copyWith(fontSize: 12),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),

          const SizedBox(width: 8),

          // Simulate Reply Action Button (Button on Desktop, compact Icon on Mobile)
          if (onSimulateReply != null) ...[
            Tooltip(
              message: 'Simulate incoming message from ${conversation.employeeName}',
              child: screenWidth > 700
                  ? OutlinedButton.icon(
                      onPressed: onSimulateReply,
                      icon: const Icon(Icons.reply, size: 16, color: AppColors.primary),
                      label: Text(
                        'Simulate Reply',
                        style: AppTextStyles.caption(
                          color: AppColors.primary,
                          weight: FontWeight.w700,
                        ),
                      ),
                      style: OutlinedButton.styleFrom(
                        backgroundColor: AppColors.primaryTint,
                        side: const BorderSide(color: AppColors.primaryBorder, width: 1),
                        shape: RoundedRectangleBorder(
                          borderRadius: AppDimensions.roundedMedium,
                        ),
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                    )
                  : IconButton(
                      icon: const Icon(Icons.reply, size: 20, color: AppColors.primary),
                      tooltip: 'Simulate Reply',
                      onPressed: onSimulateReply,
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
                    ),
            ),
            const SizedBox(width: 6),
          ],

          // Info Button (Only shown on wider screens)
          if (screenWidth > 700) ...[
            Tooltip(
              message: 'Employee details',
              child: IconButton(
                icon: const Icon(Icons.info_outline, size: 20),
                color: isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary,
                onPressed: () => _showEmployeeInfoDialog(context),
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
              ),
            ),
            const SizedBox(width: 4),
          ],

          // Options Menu (3-dot menu)
          PopupMenuButton<String>(
            icon: Icon(
              Icons.more_vert,
              color: isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary,
            ),
            color: isDark ? AppColors.darkCard : AppColors.lightCard,
            shape: RoundedRectangleBorder(
              borderRadius: AppDimensions.roundedMedium,
              side: BorderSide(
                color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
              ),
            ),
            onSelected: (val) {
              if (val == 'info') {
                _showEmployeeInfoDialog(context);
              } else if (val == 'clear') {
                onClearChat?.call();
              } else if (val == 'auto_reply') {
                onToggleAutoReply?.call();
              }
            },
            itemBuilder: (context) => [
              PopupMenuItem(
                value: 'info',
                child: Row(
                  children: [
                    const Icon(Icons.info_outline, size: 18, color: AppColors.primary),
                    const SizedBox(width: 10),
                    Text('Employee Details', style: AppTextStyles.bodySmall()),
                  ],
                ),
              ),
              PopupMenuItem(
                value: 'auto_reply',
                child: Row(
                  children: [
                    Icon(
                      autoReplyEnabled ? Icons.check_box : Icons.check_box_outline_blank,
                      size: 18,
                      color: AppColors.primary,
                    ),
                    const SizedBox(width: 10),
                    Text('Auto-reply Simulation', style: AppTextStyles.bodySmall()),
                  ],
                ),
              ),
              PopupMenuItem(
                value: 'clear',
                child: Row(
                  children: [
                    const Icon(Icons.delete_outline, size: 18, color: AppColors.error),
                    const SizedBox(width: 10),
                    Text(
                      'Clear Chat Messages',
                      style: AppTextStyles.bodySmall(color: AppColors.error),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
