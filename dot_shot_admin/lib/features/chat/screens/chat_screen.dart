import 'package:flutter/material.dart';
import 'package:get/get.dart' hide ScreenType;
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_dimensions.dart';
import '../../../app/theme/app_text_styles.dart';
import '../../../core/responsive/screen_type.dart';
import '../../../models/chat_message_model.dart';
import '../../../widgets/chat/chat_header.dart';
import '../../../widgets/chat/chat_input.dart';
import '../../../widgets/chat/chat_list.dart';
import '../../../widgets/chat/chat_message_bubble.dart';
import '../../../widgets/common/shimmer_loading.dart';
import '../controllers/chat_controller.dart';

Future<void> _showMessageActions(
  BuildContext context,
  ChatController controller,
  ChatMessageModel message,
) async {
  if (message.deleted) return;

  final canEdit = message.isFromAdmin &&
      message.attachmentName == null &&
      message.message.trim().isNotEmpty;

  final action = await showGeneralDialog<String>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Message actions',
    barrierColor: Colors.black.withValues(alpha: 0.32),
    transitionDuration: const Duration(milliseconds: 160),
    pageBuilder: (dialogContext, animation, secondaryAnimation) {
      final isDark = Theme.of(dialogContext).brightness == Brightness.dark;
      final foreground = isDark
          ? AppColors.darkTextPrimary
          : AppColors.lightTextPrimary;

      return SafeArea(
        child: Dialog(
          backgroundColor: Colors.transparent,
          elevation: 0,
          insetPadding: const EdgeInsets.symmetric(
            horizontal: 20,
            vertical: 24,
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 320),
            child: Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: isDark ? AppColors.darkCard : AppColors.lightCard,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                ),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (canEdit)
                    _MessageActionOption(
                      icon: Icons.edit_outlined,
                      label: 'Edit',
                      iconColor: AppColors.primary,
                      iconBackground: AppColors.primaryTint,
                      foreground: foreground,
                      onTap: () => Navigator.of(dialogContext).pop('edit'),
                    ),
                  _MessageActionOption(
                    icon: Icons.delete_outline_rounded,
                    label: 'Delete',
                    iconColor: AppColors.error,
                    iconBackground: AppColors.errorTint,
                    foreground: AppColors.error,
                    onTap: () => Navigator.of(dialogContext).pop('delete'),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Divider(
                      height: 1,
                      color: isDark
                          ? AppColors.darkBorder
                          : AppColors.lightBorder,
                    ),
                  ),
                  _MessageActionOption(
                    icon: Icons.close_rounded,
                    label: 'Cancel',
                    iconColor: isDark
                        ? AppColors.darkTextSecondary
                        : AppColors.lightTextSecondary,
                    iconBackground: isDark
                        ? AppColors.darkBackground
                        : AppColors.lightCardHover,
                    foreground: foreground,
                    onTap: () => Navigator.of(dialogContext).pop('cancel'),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    },
  );

  if (!context.mounted || action == null || action == 'cancel') return;
  if (action == 'edit') {
    if (canEdit) controller.startEditing(message);
    return;
  }
  if (action != 'delete') return;

  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) {
      final isDark = Theme.of(dialogContext).brightness == Brightness.dark;
      return AlertDialog(
        backgroundColor: isDark ? AppColors.darkCard : AppColors.lightCard,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(
            color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
          ),
        ),
        title: Text(
          'Delete message?',
          style: AppTextStyles.h3(
            color: isDark
                ? AppColors.darkTextPrimary
                : AppColors.lightTextPrimary,
          ),
        ),
        content: Text(
          'Are you sure you want to delete this message?',
          style: AppTextStyles.body(
            color: isDark
                ? AppColors.darkTextSecondary
                : AppColors.lightTextSecondary,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.error,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            icon: const Icon(Icons.delete_outline_rounded, size: 18),
            label: const Text('Delete'),
          ),
        ],
      );
    },
  );

  if (confirmed != true || !context.mounted) return;
  final res = await controller.deleteMessage(message);
  if (context.mounted && !res.ok) {
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(
      SnackBar(
        backgroundColor: AppColors.error,
        content: Text(
          res.message,
          style: AppTextStyles.body(color: Colors.white),
        ),
      ),
    );
  }
}

class _MessageActionOption extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color iconColor;
  final Color iconBackground;
  final Color foreground;
  final VoidCallback onTap;

  const _MessageActionOption({
    required this.icon,
    required this.label,
    required this.iconColor,
    required this.iconBackground,
    required this.foreground,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
          child: Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: iconBackground,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, size: 18, color: iconColor),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  label,
                  style: AppTextStyles.bodyMedium(
                    color: foreground,
                    weight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class ChatScreen extends StatelessWidget {
  final ChatController? controller;
  final VoidCallback? onBack;

  const ChatScreen({
    super.key,
    this.controller,
    this.onBack,
  });

  ChatController get _ctrl => controller ?? ChatController.to;

  void _openMobileChat(BuildContext context, ChatController ctrl, String id) {
    ctrl.selectConversation(id);
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (ctx) => Scaffold(
          backgroundColor: Theme.of(ctx).brightness == Brightness.dark
              ? AppColors.darkBackground
              : AppColors.lightBackground,
          body: SafeArea(
            child: _ConversationPane(
              controller: ctrl,
              onBack: () => Navigator.of(ctx).pop(),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final screenType = ResponsiveBreakpoints.getScreenType(context);
    final isMobile = screenType == ScreenType.mobile;
    final isTablet = screenType == ScreenType.tablet;
    final ctrl = _ctrl;

    if (isMobile) {
      return ChatList(
        controller: ctrl,
        onBack: onBack,
        onSelectConversation: (id) => _openMobileChat(context, ctrl, id),
      );
    }

    final leftPanelWidth = isTablet ? 300.0 : 350.0;

    return Row(
      children: [
        SizedBox(
          width: leftPanelWidth,
          child: ChatList(
            controller: ctrl,
            onBack: onBack,
            onSelectConversation: ctrl.selectConversation,
          ),
        ),
        Expanded(
          child: Container(
            color:
                isDark ? AppColors.darkBackground : AppColors.lightBackground,
            child: _ConversationPane(controller: ctrl),
          ),
        ),
      ],
    );
  }
}

class _ConversationPane extends StatefulWidget {
  final ChatController controller;
  final VoidCallback? onBack;

  const _ConversationPane({
    required this.controller,
    this.onBack,
  });

  @override
  State<_ConversationPane> createState() => _ConversationPaneState();
}

class _ConversationPaneState extends State<_ConversationPane> {
  final ScrollController _scrollController = ScrollController();

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scrollController.hasClients) return;
      _scrollController.animateTo(
        _scrollController.position.maxScrollExtent,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOut,
      );
    });
  }

  Future<({bool ok, String message})> _handleSend(String text) async {
    final res = await widget.controller.sendMessage(text);
    if (res.ok) _scrollToBottom();
    return res;
  }

  Widget _buildDateSeparator(String label, bool isDark) {
    return Center(
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 10),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        decoration: BoxDecoration(
          color: isDark ? AppColors.darkCard : const Color(0xFFE2E8F0),
          borderRadius: AppDimensions.roundedFull,
          border: Border.all(
            color: isDark ? AppColors.darkBorder : Colors.transparent,
          ),
        ),
        child: Text(
          label,
          style: AppTextStyles.caption(
            color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
            weight: FontWeight.w600,
          ),
        ),
      ),
    );
  }

  Widget _buildEmptySelection(bool isDark) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 68,
              height: 68,
              decoration: BoxDecoration(
                color: AppColors.primaryTint,
                shape: BoxShape.circle,
                border: Border.all(color: AppColors.primaryBorder, width: 1.5),
              ),
              child: const Icon(
                Icons.chat_bubble_outline_rounded,
                size: 32,
                color: AppColors.primary,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'Select a conversation',
              style: AppTextStyles.h2(
                color: isDark
                    ? AppColors.darkTextPrimary
                    : AppColors.lightTextPrimary,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Choose an employee from the left panel to review messages and send updates.',
              style: AppTextStyles.body(
                color: isDark
                    ? AppColors.darkTextSecondary
                    : AppColors.lightTextSecondary,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final ctrl = widget.controller;

    return Obx(() {
      final selectedConv = ctrl.selectedConversation;
      if (selectedConv == null) {
        return _buildEmptySelection(isDark);
      }

      final messages = ctrl.selectedMessages;
      final isLoadingMsgs = ctrl.isLoadingMessages.value;
      final hasMore = ctrl.hasMoreMessages.value;
      final msgError = ctrl.messagesError.value;
      final editing = ctrl.editingMessage.value;

      return Column(
        children: [
          ChatHeader(
            conversation: selectedConv,
            onBack: widget.onBack,
          ),
          if (msgError != null)
            Container(
              width: double.infinity,
              margin: const EdgeInsets.fromLTRB(12, 10, 12, 0),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: AppColors.error.withValues(alpha: 0.12),
                borderRadius: AppDimensions.roundedMedium,
                border: Border.all(
                  color: AppColors.error.withValues(alpha: 0.35),
                ),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.error_outline_rounded,
                    color: AppColors.error,
                    size: 16,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      msgError,
                      style: AppTextStyles.caption(
                        color: AppColors.error,
                        weight: FontWeight.w600,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: ctrl.refreshConversations,
                    child: const Text(
                      'Retry',
                      style: TextStyle(
                        color: AppColors.primary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          Expanded(
            child: isLoadingMsgs && messages.isEmpty
                ? const ChatMessagesSkeleton()
                : messages.isEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.forum_outlined,
                                size: 38,
                                color: isDark
                                    ? AppColors.darkTextMuted
                                    : AppColors.lightTextMuted,
                              ),
                              const SizedBox(height: 10),
                              Text(
                                'No messages yet in this conversation.',
                                style: AppTextStyles.body(
                                  color: isDark
                                      ? AppColors.darkTextMuted
                                      : AppColors.lightTextMuted,
                                ),
                                textAlign: TextAlign.center,
                              ),
                            ],
                          ),
                        ),
                      )
                    : ListView.builder(
                        controller: _scrollController,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 14,
                        ),
                        itemCount: messages.length + (hasMore ? 1 : 0),
                        itemBuilder: (context, index) {
                          if (hasMore && index == 0) {
                            return Center(
                              child: Padding(
                                padding: const EdgeInsets.only(bottom: 10),
                                child: TextButton.icon(
                                  onPressed: isLoadingMsgs
                                      ? null
                                      : ctrl.loadOlderMessages,
                                  icon: const Icon(
                                    Icons.history_rounded,
                                    size: 16,
                                  ),
                                  label: Text(
                                    isLoadingMsgs
                                        ? 'Loading...'
                                        : 'Load older messages',
                                  ),
                                ),
                              ),
                            );
                          }

                          final msgIndex = hasMore ? index - 1 : index;
                          final msg = messages[msgIndex];
                          final showDateSeparator = msgIndex == 0 ||
                              msg.formattedDate !=
                                  messages[msgIndex - 1].formattedDate;

                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              if (showDateSeparator)
                                _buildDateSeparator(msg.formattedDate, isDark),
                              ChatMessageBubble(
                                message: msg,
                                showSenderName: !msg.isFromAdmin,
                                onLongPress: !msg.deleted
                                    ? () => _showMessageActions(
                                          context,
                                          ctrl,
                                          msg,
                                        )
                                    : null,
                              ),
                            ],
                          );
                        },
                      ),
          ),
          ChatInput(
            placeholder: 'Type a message to ${selectedConv.employeeName}...',
            onSendMessage: _handleSend,
            isEnabled: ctrl.canAccessChats,
            editingMessage:
                editing?.conversationId == selectedConv.id ? editing : null,
            onCancelEdit: ctrl.cancelEditing,
          ),
        ],
      );
    });
  }
}
