import 'package:flutter/material.dart';
import '../../app/theme/app_colors.dart';
import '../../app/theme/app_dimensions.dart';
import '../../app/theme/app_text_styles.dart';
import '../../models/chat_conversation_model.dart';
import '../../models/chat_message_model.dart';
import '../common/employee_avatar.dart';

class ChatListItem extends StatefulWidget {
  final ChatConversationModel conversation;
  final bool isSelected;
  final VoidCallback onTap;

  const ChatListItem({
    super.key,
    required this.conversation,
    required this.isSelected,
    required this.onTap,
  });

  @override
  State<ChatListItem> createState() => _ChatListItemState();
}

class _ChatListItemState extends State<ChatListItem> {
  bool _isHovered = false;

  Widget _buildCheckStatus(ChatMessageStatus? status) {
    if (status == null) return const SizedBox.shrink();
    switch (status) {
      case ChatMessageStatus.sending:
        return const Icon(Icons.schedule_rounded, size: 12, color: AppColors.primary);
      case ChatMessageStatus.sent:
        return const Icon(Icons.check_rounded, size: 13, color: AppColors.darkTextMuted);
      case ChatMessageStatus.delivered:
        return const Icon(Icons.done_all_rounded, size: 13, color: AppColors.darkTextMuted);
      case ChatMessageStatus.read:
        return const Icon(Icons.done_all_rounded, size: 13, color: AppColors.primary);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final conv = widget.conversation;
    final hasUnread = conv.unreadCount > 0;
    final lastMsg = conv.lastMessage;
    final isFromAdmin = lastMsg?.isFromAdmin ?? false;

    final selectedBg = isDark ? const Color(0xFF1E293B) : const Color(0xFFFFF7ED);
    final hoveredBg = isDark ? const Color(0xFF161F30) : const Color(0xFFF8FAFC);
    final defaultBorder = isDark ? const Color(0xFF1E293B) : const Color(0xFFE2E8F0);

    Color cardBg = Colors.transparent;
    Border border = Border.all(color: Colors.transparent, width: 1);

    if (widget.isSelected) {
      cardBg = selectedBg;
      border = Border.all(
        color: AppColors.primary.withValues(alpha: isDark ? 0.6 : 0.4),
        width: 1.2,
      );
    } else if (_isHovered) {
      cardBg = hoveredBg;
      border = Border.all(color: defaultBorder, width: 1);
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _isHovered = true),
        onExit: (_) => setState(() => _isHovered = false),
        child: GestureDetector(
          onTap: widget.onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: BorderRadius.circular(12),
              border: border,
              boxShadow: widget.isSelected
                  ? [
                      BoxShadow(
                        color: AppColors.primary.withValues(alpha: isDark ? 0.2 : 0.08),
                        blurRadius: 8,
                        offset: const Offset(0, 2),
                      ),
                    ]
                  : null,
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                // Prominent Avatar
                Hero(
                  tag: 'chat_avatar_${conv.id}',
                  child: Material(
                    type: MaterialType.transparency,
                    child: EmployeeAvatar(
                      initials: conv.employeeInitials,
                      photoUrl: conv.photoUrl,
                      size: 46,
                      isCircle: true,
                    ),
                  ),
                ),

                const SizedBox(width: 12),

                // Conversation text details
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // Name and Timestamp
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              conv.employeeName,
                              style: AppTextStyles.bodyMedium(
                                color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
                                weight: hasUnread || widget.isSelected
                                    ? FontWeight.w700
                                    : FontWeight.w600,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            conv.formattedLastMessageTime,
                            style: AppTextStyles.caption(
                              color: hasUnread
                                  ? AppColors.primary
                                  : (isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted),
                              weight: hasUnread ? FontWeight.w700 : FontWeight.w500,
                            ).copyWith(fontSize: 11),
                          ),
                        ],
                      ),

                      const SizedBox(height: 2),

                      // Email or Department / ID
                      Text(
                        conv.employeeEmail.isNotEmpty
                            ? conv.employeeEmail
                            : '${conv.employeeDepartment} · ${conv.employeeId}',
                        style: AppTextStyles.caption(
                          color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
                          weight: FontWeight.w400,
                        ).copyWith(fontSize: 11.5),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),

                      const SizedBox(height: 4),

                      // Last message preview & unread badge
                      Row(
                        children: [
                          if (isFromAdmin && !conv.isTyping) ...[
                            _buildCheckStatus(lastMsg?.status),
                            const SizedBox(width: 4),
                            Text(
                              'You: ',
                              style: AppTextStyles.caption(
                                color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
                                weight: FontWeight.w600,
                              ).copyWith(fontSize: 12),
                            ),
                          ],
                          Expanded(
                            child: Text(
                              conv.lastMessagePreview,
                              style: AppTextStyles.bodySmall(
                                color: conv.isTyping
                                    ? AppColors.primary
                                    : (hasUnread
                                        ? (isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary)
                                        : (isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary)),
                                weight: hasUnread ? FontWeight.w600 : FontWeight.w400,
                              ).copyWith(
                                fontSize: 12,
                                fontStyle: conv.isTyping ? FontStyle.italic : FontStyle.normal,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          if (hasUnread) ...[
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                              decoration: BoxDecoration(
                                color: AppColors.primary,
                                borderRadius: AppDimensions.roundedFull,
                                boxShadow: [
                                  BoxShadow(
                                    color: AppColors.primary.withValues(alpha: 0.45),
                                    blurRadius: 6,
                                    offset: const Offset(0, 1),
                                  ),
                                ],
                              ),
                              child: Text(
                                '${conv.unreadCount}',
                                style: AppTextStyles.caption(
                                  color: Colors.white,
                                  weight: FontWeight.w800,
                                ).copyWith(fontSize: 10.5),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
