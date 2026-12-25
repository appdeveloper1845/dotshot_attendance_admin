import 'package:flutter/material.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_dimensions.dart';
import '../../../app/theme/app_text_styles.dart';
import '../../../core/responsive/screen_type.dart';
import '../../../models/chat_conversation_model.dart';
import '../../../models/chat_message_model.dart';
import '../../../repositories/chat_repository.dart';
import '../../../repositories/employee_repository.dart';
import '../../../widgets/chat/chat_header.dart';
import '../../../widgets/chat/chat_input.dart';
import '../../../widgets/chat/chat_list.dart';
import '../../../widgets/chat/chat_message_bubble.dart';
import '../../../widgets/common/shimmer_loading.dart';

Future<void> _showMessageActions(
  BuildContext context,
  ChatRepository chatRepo,
  ChatMessageModel message,
  ValueChanged<ChatMessageModel> onEdit,
) async {
  if (message.deleted) return;

  final canEdit =
      message.isFromAdmin &&
      message.attachmentName == null &&
      message.message.trim().isNotEmpty;
  final action = await showGeneralDialog<String>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Message actions',
    barrierColor: Colors.black.withValues(alpha: 0.32),
    transitionDuration: const Duration(milliseconds: 180),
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
            constraints: BoxConstraints(
              maxWidth: 340,
              maxHeight: MediaQuery.sizeOf(dialogContext).height - 48,
            ),
            child: Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: isDark ? AppColors.darkCard : AppColors.lightCard,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: isDark ? 0.28 : 0.12),
                    blurRadius: 26,
                    offset: const Offset(0, 10),
                  ),
                ],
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
                        ? AppColors.darkCardHover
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
    transitionBuilder: (context, animation, secondaryAnimation, child) {
      final curvedAnimation = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutCubic,
      );
      return FadeTransition(
        opacity: curvedAnimation,
        child: ScaleTransition(
          scale: Tween<double>(begin: 0.96, end: 1).animate(curvedAnimation),
          child: child,
        ),
      );
    },
  );

  if (!context.mounted || action == null || action == 'cancel') return;
  if (action == 'edit') {
    if (canEdit) onEdit(message);
    return;
  }
  if (action != 'delete') return;

  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) {
      final isDark = Theme.of(dialogContext).brightness == Brightness.dark;
      return Dialog(
        backgroundColor: isDark ? AppColors.darkCard : AppColors.lightCard,
        elevation: 12,
        insetPadding:  EdgeInsets.symmetric(horizontal: 24, vertical: 24),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(
            color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
          ),
        ),
        child: ConstrainedBox(
          constraints:  BoxConstraints(maxWidth: 420),
          child: Padding(
            padding:  EdgeInsets.fromLTRB(24, 24, 24, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 42,
                      height: 42,
                      decoration:  BoxDecoration(
                        color: AppColors.errorTint,
                        shape: BoxShape.circle,
                      ),
                      child:  Icon(
                        Icons.delete_outline_rounded,
                        color: AppColors.error,
                        size: 21,
                      ),
                    ),
                     SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'Delete message?',
                        style: AppTextStyles.h3(
                          color: isDark
                              ? AppColors.darkTextPrimary
                              : AppColors.lightTextPrimary,
                          weight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
                 SizedBox(height: 16),
                Text(
                  'Are you sure you want to delete this message?',
                  style: AppTextStyles.body(
                    color: isDark
                        ? AppColors.darkTextSecondary
                        : AppColors.lightTextSecondary,
                  ),
                ),
                 SizedBox(height: 24),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton(
                      style: TextButton.styleFrom(
                        foregroundColor: isDark
                            ? AppColors.darkTextSecondary
                            : AppColors.lightTextSecondary,
                        minimumSize:  Size(88, 44),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      onPressed: () => Navigator.of(dialogContext).pop(false),
                      child: Text(
                        'Cancel',
                        style: AppTextStyles.button(
                          color: isDark
                              ? AppColors.darkTextSecondary
                              : AppColors.lightTextSecondary,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.error,
                        foregroundColor: Colors.white,
                        minimumSize:  Size(104, 44),
                        padding:  EdgeInsets.symmetric(horizontal: 16),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      onPressed: () => Navigator.of(dialogContext).pop(true),
                      icon:  Icon(Icons.delete_outline_rounded, size: 18),
                      label: Text(
                        'Delete',
                        style: AppTextStyles.button(color: Colors.white),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      );
    },
  );
  if (confirmed != true || !context.mounted) return;

  try {
    await chatRepo.deleteMessage(message.conversationId, message);
  } catch (error) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not delete message: $error')),
      );
    }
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
          padding:  EdgeInsets.symmetric(horizontal: 10, vertical: 9),
          child: Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: iconBackground,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, size: 19, color: iconColor),
              ),
               SizedBox(width: 12),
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

class ChatScreen extends StatefulWidget {
  final ChatRepository chatRepo;
  final EmployeeRepository? employeeRepo;
  final VoidCallback? onBack;

  const ChatScreen({
    super.key,
    required this.chatRepo,
    this.employeeRepo,
    this.onBack,
  });

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final ScrollController _scrollController = ScrollController();
  ChatMessageModel? _editingMessage;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _scrollToBottom(animate: false);
    });
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _scrollToBottom({bool animate = true}) {
    if (!_scrollController.hasClients) return;
    final maxScroll = _scrollController.position.maxScrollExtent;
    if (animate) {
      _scrollController.animateTo(
        maxScroll,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
      );
    } else {
      _scrollController.jumpTo(maxScroll);
    }
  }

  Future<void> _handleSendMessage(
    String text, {
    String? attachmentName,
    String? attachmentType,
  }) async {
    final convId = widget.chatRepo.selectedConversationId;
    if (convId == null) return;

    final editingMessage = _editingMessage;
    if (editingMessage != null && editingMessage.conversationId == convId) {
      try {
        await widget.chatRepo.editMessage(convId, editingMessage, text);
        if (mounted) setState(() => _editingMessage = null);
      } catch (error) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Could not update message: $error')),
          );
        }
        rethrow;
      }
      return;
    }

    await widget.chatRepo.sendMessage(
      convId,
      text,
      attachmentName: attachmentName,
      attachmentType: attachmentType,
    );

    Future.delayed(const Duration(milliseconds: 50), () {
      _scrollToBottom();
    });
  }

  Widget _buildDateSeparator(String label, bool isDark) {
    return Center(
      child: Container(
        margin:  EdgeInsets.symmetric(vertical: 12),
        padding:  EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        decoration: BoxDecoration(
          color: isDark ?  Color(0xFF141C2D) :  Color(0xFFE2E8F0),
          borderRadius: AppDimensions.roundedFull,
          border: Border.all(
            color: isDark ? AppColors.darkBorder : Colors.transparent,
            width: 1,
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

  Widget _buildTypingIndicator(String employeeName, bool isDark) {
    return Padding(
      padding:  EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding:  EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: isDark ? AppColors.darkCardHover : Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '$employeeName is typing',
                  style: AppTextStyles.caption(
                    color: AppColors.primary,
                    weight: FontWeight.w600,
                  ),
                ),
                 SizedBox(width: 6),
                 SizedBox(
                  width: 12,
                  height: 12,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    valueColor: AlwaysStoppedAnimation<Color>(
                      AppColors.primary,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState(bool isDark) {
    return Center(
      child: Padding(
        padding:  EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(
                color: AppColors.primaryTint,
                shape: BoxShape.circle,
                border: Border.all(color: AppColors.primaryBorder, width: 1.5),
              ),
              child:  Icon(
                Icons.chat_bubble_outline_rounded,
                size: 34,
                color: AppColors.primary,
              ),
            ),
             SizedBox(height: 18),
            Text(
              'Select a conversation',
              style: AppTextStyles.h2(
                color: isDark
                    ? AppColors.darkTextPrimary
                    : AppColors.lightTextPrimary,
              ),
            ),
             SizedBox(height: 6),
            Text(
              'Choose an employee from the left panel to review attendance messages, share files and send updates.',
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

  Widget _buildChatView(BuildContext context, bool isMobile, bool isDark) {
    final selectedConv = widget.chatRepo.selectedConversation;
    if (selectedConv == null) {
      return _buildEmptyState(isDark);
    }

    final messages = widget.chatRepo.selectedMessages;

    return Column(
      children: [
        // Chat Header
        ChatHeader(conversation: selectedConv),

        // Messages list
        Expanded(
          child: widget.chatRepo.isLoadingMessages && messages.isEmpty
              ?  ChatMessagesSkeleton()
              : messages.isEmpty
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.forum_outlined,
                        size: 40,
                        color: isDark
                            ? AppColors.darkTextMuted
                            : AppColors.lightTextMuted,
                      ),
                       SizedBox(height: 12),
                      Text(
                        'No messages yet in this conversation.',
                        style: AppTextStyles.body(
                          color: isDark
                              ? AppColors.darkTextMuted
                              : AppColors.lightTextMuted,
                        ),
                      ),
                       SizedBox(height: 6),
                      Text(
                        'Send a greeting or punch-in query below to get started.',
                        style: AppTextStyles.caption(
                          color: isDark
                              ? AppColors.darkTextMuted
                              : AppColors.lightTextMuted,
                        ),
                      ),
                    ],
                  ),
                )
              : ListView.builder(
                  controller: _scrollController,
                  padding:  EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 16,
                  ),
                  itemCount: messages.length,
                  itemBuilder: (context, index) {
                    final msg = messages[index];
                    final showDateSeparator =
                        index == 0 ||
                        msg.formattedDate != messages[index - 1].formattedDate;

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
                                  widget.chatRepo,
                                  msg,
                                  (message) =>
                                      setState(() => _editingMessage = message),
                                )
                              : null,
                        ),
                      ],
                    );
                  },
                ),
        ),

        // Typing indicator
        if (selectedConv.isTyping)
          _buildTypingIndicator(selectedConv.employeeName, isDark),

        // Input Bar
        ChatInput(
          placeholder: 'Type a message to ${selectedConv.employeeName}...',
          onSendMessage: _handleSendMessage,
          editingMessage: _editingMessage?.conversationId == selectedConv.id
              ? _editingMessage
              : null,
          onCancelEdit: () => setState(() => _editingMessage = null),
        ),
      ],
    );
  }

  void _openMobileChat(BuildContext context, String conversationId) {
    widget.chatRepo.selectConversation(conversationId);
    ChatConversationModel? initialConv;
    try {
      initialConv = widget.chatRepo.conversations.firstWhere(
        (c) => c.id == conversationId,
      );
    } catch (_) {
      initialConv = widget.chatRepo.selectedConversation;
    }
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (ctx) => _MobileChatViewScreen(
          chatRepo: widget.chatRepo,
          initialConversation: initialConv,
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

    return ListenableBuilder(
      listenable: widget.chatRepo,
      builder: (context, _) {
        // Mobile Layout: Show User List; Clicking user pushes full Chat screen onto Navigator stack
        if (isMobile) {
          return ChatList(
            chatRepo: widget.chatRepo,
            employeeRepo: widget.employeeRepo,
            onBack: widget.onBack,
            onSelectConversation: (id) => _openMobileChat(context, id),
          );
        }

        // Tablet & Desktop Layout: Two-panel
        final leftPanelWidth = isTablet ? 310.0 : 360.0;

        return Row(
          children: [
            // Left Panel: Conversation List
            SizedBox(
              width: leftPanelWidth,
              child: ChatList(
                chatRepo: widget.chatRepo,
                employeeRepo: widget.employeeRepo,
                onBack: widget.onBack,
                onSelectConversation: (id) {
                  setState(() => _editingMessage = null);
                  widget.chatRepo.selectConversation(id);
                },
              ),
            ),

            // Right Panel: Active Chat
            Expanded(
              child: Container(
                color: isDark
                    ? AppColors.darkBackground
                    : AppColors.lightBackground,
                child: _buildChatView(context, false, isDark),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _MobileChatViewScreen extends StatefulWidget {
  final ChatRepository chatRepo;
  final ChatConversationModel? initialConversation;

  const _MobileChatViewScreen({
    required this.chatRepo,
    this.initialConversation,
  });

  @override
  State<_MobileChatViewScreen> createState() => _MobileChatViewScreenState();
}

class _MobileChatViewScreenState extends State<_MobileChatViewScreen> {
  final ScrollController _scrollController = ScrollController();
  ChatMessageModel? _editingMessage;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _scrollToBottom(animate: false);
    });
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _scrollToBottom({bool animate = true}) {
    if (!_scrollController.hasClients) return;
    final maxScroll = _scrollController.position.maxScrollExtent;
    if (animate) {
      _scrollController.animateTo(
        maxScroll,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
      );
    } else {
      _scrollController.jumpTo(maxScroll);
    }
  }

  Future<void> _handleSendMessage(
    String text, {
    String? attachmentName,
    String? attachmentType,
  }) async {
    final convId = widget.chatRepo.selectedConversationId;
    if (convId == null) return;

    final editingMessage = _editingMessage;
    if (editingMessage != null && editingMessage.conversationId == convId) {
      try {
        await widget.chatRepo.editMessage(convId, editingMessage, text);
        if (mounted) setState(() => _editingMessage = null);
      } catch (error) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Could not update message: $error')),
          );
        }
        rethrow;
      }
      return;
    }

    await widget.chatRepo.sendMessage(
      convId,
      text,
      attachmentName: attachmentName,
      attachmentType: attachmentType,
    );

    Future.delayed(const Duration(milliseconds: 50), () {
      _scrollToBottom();
    });
  }

  Widget _buildDateSeparator(String label, bool isDark) {
    return Center(
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 12),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF141C2D) : const Color(0xFFE2E8F0),
          borderRadius: AppDimensions.roundedFull,
          border: Border.all(
            color: isDark ? AppColors.darkBorder : Colors.transparent,
            width: 1,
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

  Widget _buildTypingIndicator(String employeeName, bool isDark) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: isDark ? AppColors.darkCardHover : Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '$employeeName is typing',
                  style: AppTextStyles.caption(
                    color: AppColors.primary,
                    weight: FontWeight.w600,
                  ),
                ),
                const SizedBox(width: 6),
                const SizedBox(
                  width: 12,
                  height: 12,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    valueColor: AlwaysStoppedAnimation<Color>(
                      AppColors.primary,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return ListenableBuilder(
      listenable: widget.chatRepo,
      builder: (context, _) {
        final selectedConv =
            widget.chatRepo.selectedConversation ?? widget.initialConversation;
        if (selectedConv == null) {
          return Scaffold(
            backgroundColor: isDark
                ? AppColors.darkBackground
                : AppColors.lightBackground,
            appBar: AppBar(
              backgroundColor: isDark
                  ? AppColors.darkCard
                  : AppColors.lightCard,
              leading: IconButton(
                icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 16),
                onPressed: () => Navigator.of(context).pop(),
              ),
              title: const Text('Conversation'),
            ),
            body: const Center(child: Text('No conversation selected')),
          );
        }

        final messages = widget.chatRepo.selectedMessages;

        return Scaffold(
          backgroundColor: isDark
              ? AppColors.darkBackground
              : AppColors.lightBackground,
          body: SafeArea(
            child: Column(
              children: [
                // Chat Header with dedicated pop action
                ChatHeader(
                  conversation: selectedConv,
                  onBack: () => Navigator.of(context).pop(),
                ),

                // Messages list
                Expanded(
                  child: messages.isEmpty
                      ? Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.forum_outlined,
                                size: 40,
                                color: isDark
                                    ? AppColors.darkTextMuted
                                    : AppColors.lightTextMuted,
                              ),
                              const SizedBox(height: 12),
                              Text(
                                'No messages yet in this conversation.',
                                style: AppTextStyles.body(
                                  color: isDark
                                      ? AppColors.darkTextMuted
                                      : AppColors.lightTextMuted,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                'Send a greeting or punch-in query below to get started.',
                                style: AppTextStyles.caption(
                                  color: isDark
                                      ? AppColors.darkTextMuted
                                      : AppColors.lightTextMuted,
                                ),
                              ),
                            ],
                          ),
                        )
                      : ListView.builder(
                          controller: _scrollController,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 16,
                          ),
                          itemCount: messages.length,
                          itemBuilder: (context, index) {
                            final msg = messages[index];
                            final showDateSeparator =
                                index == 0 ||
                                msg.formattedDate !=
                                    messages[index - 1].formattedDate;

                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                if (showDateSeparator)
                                  _buildDateSeparator(
                                    msg.formattedDate,
                                    isDark,
                                  ),
                                ChatMessageBubble(
                                  message: msg,
                                  showSenderName: !msg.isFromAdmin,
                                  onLongPress: !msg.deleted
                                      ? () => _showMessageActions(
                                          context,
                                          widget.chatRepo,
                                          msg,
                                          (message) => setState(
                                            () => _editingMessage = message,
                                          ),
                                        )
                                      : null,
                                ),
                              ],
                            );
                          },
                        ),
                ),

                // Typing indicator
                if (selectedConv.isTyping)
                  _buildTypingIndicator(selectedConv.employeeName, isDark),

                // Input Bar
                ChatInput(
                  placeholder:
                      'Type a message to ${selectedConv.employeeName}...',
                  onSendMessage: _handleSendMessage,
                  editingMessage:
                      _editingMessage?.conversationId == selectedConv.id
                      ? _editingMessage
                      : null,
                  onCancelEdit: () => setState(() => _editingMessage = null),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
