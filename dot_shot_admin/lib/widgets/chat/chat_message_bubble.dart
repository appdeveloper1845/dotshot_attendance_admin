import 'package:flutter/material.dart';
import '../../app/theme/app_colors.dart';
import '../../app/theme/app_dimensions.dart';
import '../../app/theme/app_text_styles.dart';
import '../../models/chat_message_model.dart';

class ChatMessageBubble extends StatefulWidget {
  final ChatMessageModel message;
  final bool showSenderName;
  final VoidCallback? onLongPress;

  const ChatMessageBubble({
    super.key,
    required this.message,
    this.showSenderName = false,
    this.onLongPress,
  });

  @override
  State<ChatMessageBubble> createState() => _ChatMessageBubbleState();
}

class _ChatMessageBubbleState extends State<ChatMessageBubble>
    with SingleTickerProviderStateMixin {
  late final AnimationController _animController;
  late final Animation<double> _fadeAnimation;
  late final Animation<Offset> _slideAnimation;

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 220),
    );
    _fadeAnimation = CurvedAnimation(
      parent: _animController,
      curve: Curves.easeOut,
    );
    _slideAnimation =
        Tween<Offset>(begin: const Offset(0, 0.08), end: Offset.zero).animate(
          CurvedAnimation(parent: _animController, curve: Curves.easeOutCubic),
        );
    _animController.forward();
  }

  @override
  void dispose() {
    _animController.dispose();
    super.dispose();
  }

  Widget _buildStatusIndicator(ChatMessageStatus status) {
    switch (status) {
      case ChatMessageStatus.sending:
        return const Icon(Icons.schedule, size: 13, color: Colors.white70);
      case ChatMessageStatus.sent:
        return const Icon(Icons.check, size: 13, color: Colors.white70);
      case ChatMessageStatus.delivered:
        return const Icon(Icons.done_all, size: 14, color: Colors.white70);
      case ChatMessageStatus.read:
        return const Icon(Icons.done_all, size: 14, color: Colors.white);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.message.deleted) return const SizedBox.shrink();

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isFromAdmin = widget.message.isFromAdmin;

    return GestureDetector(
      onLongPress: widget.onLongPress,
      child: FadeTransition(
        opacity: _fadeAnimation,
        child: SlideTransition(
          position: _slideAnimation,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 8),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final available = constraints.maxWidth.isFinite
                    ? constraints.maxWidth
                    : MediaQuery.sizeOf(context).width;
                final maxBubbleWidth = (available * 0.78).clamp(120.0, 520.0);
                return Row(
                  mainAxisAlignment: isFromAdmin
                      ? MainAxisAlignment.end
                      : MainAxisAlignment.start,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    ConstrainedBox(
                      constraints: BoxConstraints(maxWidth: maxBubbleWidth),
                  child: Container(
                    decoration: BoxDecoration(
                      gradient: isFromAdmin
                          ? const LinearGradient(
                              colors: [AppColors.primary, Color(0xFFFF8B1F)],
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            )
                          : null,
                      color: !isFromAdmin
                          ? (isDark ? AppColors.darkCardHover : Colors.white)
                          : null,
                      borderRadius: BorderRadius.only(
                        topLeft: const Radius.circular(16),
                        topRight: const Radius.circular(16),
                        bottomLeft: Radius.circular(isFromAdmin ? 16 : 4),
                        bottomRight: Radius.circular(isFromAdmin ? 4 : 16),
                      ),
                      border: !isFromAdmin
                          ? Border.all(
                              color: isDark
                                  ? AppColors.darkBorder
                                  : AppColors.lightBorder,
                              width: 1,
                            )
                          : null,
                      boxShadow: [
                        BoxShadow(
                          color: isFromAdmin
                              ? AppColors.primary.withValues(alpha: 0.22)
                              : Colors.black.withValues(
                                  alpha: isDark ? 0.2 : 0.05,
                                ),
                          blurRadius: 8,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    child: Column(
                      crossAxisAlignment: isFromAdmin
                          ? CrossAxisAlignment.end
                          : CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        // Sender label (optional if needed)
                        if (widget.showSenderName && !isFromAdmin)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 4),
                            child: Text(
                              widget.message.senderName,
                              style: AppTextStyles.caption(
                                color: AppColors.primary,
                                weight: FontWeight.w700,
                              ),
                            ),
                          ),

                        // Optional Attachment Preview Card
                        if (widget.message.attachmentName != null) ...[
                          Container(
                            margin: const EdgeInsets.only(bottom: 8),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              color: isFromAdmin
                                  ? Colors.black.withValues(alpha: 0.15)
                                  : (isDark
                                        ? AppColors.darkBackground
                                        : const Color(0xFFF1F5F9)),
                              borderRadius: AppDimensions.roundedSmall,
                              border: Border.all(
                                color: isFromAdmin
                                    ? Colors.white.withValues(alpha: 0.2)
                                    : (isDark
                                          ? AppColors.darkBorder
                                          : AppColors.lightBorder),
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  widget.message.attachmentType == 'image'
                                      ? Icons.image_outlined
                                      : Icons.insert_drive_file_outlined,
                                  size: 18,
                                  color: isFromAdmin
                                      ? Colors.white
                                      : AppColors.primary,
                                ),
                                const SizedBox(width: 8),
                                Flexible(
                                  child: Text(
                                    widget.message.attachmentName!,
                                    style: AppTextStyles.bodySmall(
                                      color: isFromAdmin
                                          ? Colors.white
                                          : (isDark
                                                ? AppColors.darkTextPrimary
                                                : AppColors.lightTextPrimary),
                                      weight: FontWeight.w500,
                                    ),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],

                        // Message Body Text
                        if (widget.message.message.isNotEmpty)
                          Text(
                            widget.message.message,
                            style: AppTextStyles.body(
                              color: isFromAdmin
                                  ? Colors.white
                                  : (isDark
                                        ? AppColors.darkTextPrimary
                                        : AppColors.lightTextPrimary),
                            ).copyWith(height: 1.4),
                          ),

                        const SizedBox(height: 5),

                        // Timestamp & Sent Status
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (widget.message.edited) ...[
                              Text(
                                'edited',
                                style: AppTextStyles.caption(
                                  color: isFromAdmin
                                      ? Colors.white.withValues(alpha: 0.8)
                                      : (isDark
                                            ? AppColors.darkTextMuted
                                            : AppColors.lightTextMuted),
                                ).copyWith(fontSize: 10.5),
                              ),
                              const SizedBox(width: 6),
                            ],
                            Text(
                              widget.message.formattedTime,
                              style: AppTextStyles.caption(
                                color: isFromAdmin
                                    ? Colors.white.withValues(alpha: 0.8)
                                    : (isDark
                                          ? AppColors.darkTextMuted
                                          : AppColors.lightTextMuted),
                              ).copyWith(fontSize: 10.5),
                            ),
                            if (isFromAdmin) ...[
                              const SizedBox(width: 4),
                              _buildStatusIndicator(widget.message.status),
                            ],
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            );
              },
            ),
          ),
        ),
      ),
    );
  }
}
