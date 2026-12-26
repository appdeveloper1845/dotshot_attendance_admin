import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../app/theme/app_colors.dart';
import '../../app/theme/app_text_styles.dart';
import '../../models/chat_message_model.dart';

class ChatInput extends StatefulWidget {
  final String placeholder;
  final Future<({bool ok, String message})> Function(String text) onSendMessage;
  final bool isEnabled;
  final ChatMessageModel? editingMessage;
  final VoidCallback? onCancelEdit;
  final VoidCallback? onAttachmentUnavailableTap;

  const ChatInput({
    super.key,
    this.placeholder = 'Type your message...',
    required this.onSendMessage,
    this.isEnabled = true,
    this.editingMessage,
    this.onCancelEdit,
    this.onAttachmentUnavailableTap,
  });

  @override
  State<ChatInput> createState() => _ChatInputState();
}

class _ChatInputState extends State<ChatInput> {
  late final TextEditingController _controller;
  late final FocusNode _focusNode;
  bool _hasText = false;
  bool _isSendHovered = false;
  bool _isSending = false;

  static const List<String> _cannedResponses = [
    'Attendance verified successfully. Have a productive day!',
    'Please remember to submit your daily EOD report before leaving.',
    'Your leave application has been approved by admin.',
    'Face ID scan has been verified and registered.',
    'Please ensure you are within the 50m office geofence when punching in.',
    'Task assignments for today have been updated in your dashboard.',
  ];

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController();
    _focusNode = FocusNode(onKeyEvent: _handleKeyEvent);
    _controller.addListener(_onTextChanged);
  }

  KeyEventResult _handleKeyEvent(FocusNode node, KeyEvent event) {
    if (event is KeyDownEvent &&
        event.logicalKey == LogicalKeyboardKey.enter &&
        !HardwareKeyboard.instance.isShiftPressed) {
      if (_hasText && widget.isEnabled && !_isSending) {
        _sendMessage();
        return KeyEventResult.handled;
      }
    }
    return KeyEventResult.ignored;
  }

  @override
  void didUpdateWidget(covariant ChatInput oldWidget) {
    super.didUpdateWidget(oldWidget);
    final editingMessage = widget.editingMessage;
    if (oldWidget.editingMessage?.id != editingMessage?.id ||
        oldWidget.editingMessage?.message != editingMessage?.message) {
      final text = editingMessage?.message ?? '';
      _hasText = text.trim().isNotEmpty;
      _controller.value = TextEditingValue(
        text: text,
        selection: TextSelection.collapsed(offset: text.length),
      );
      if (editingMessage != null) {
        final messageId = editingMessage.id;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && widget.editingMessage?.id == messageId) {
            _focusNode.requestFocus();
          }
        });
      }
    }
  }

  void _onTextChanged() {
    final hasContent = _controller.text.trim().isNotEmpty;
    if (hasContent != _hasText) {
      setState(() => _hasText = hasContent);
    }
  }

  @override
  void dispose() {
    _controller.removeListener(_onTextChanged);
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  Future<void> _sendMessage() async {
    final text = _controller.text.trim();
    if (text.isEmpty || !widget.isEnabled || _isSending) return;

    setState(() => _isSending = true);
    try {
      final res = await widget.onSendMessage(text);
      if (!mounted) return;
      if (res.ok) {
        _controller.clear();
        setState(() => _hasText = false);
        _focusNode.requestFocus();
      } else {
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
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(
          SnackBar(
            backgroundColor: AppColors.error,
            content: Text(
              'Failed to send message: $e',
              style: AppTextStyles.body(color: Colors.white),
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isSending = false);
    }
  }

  void _insertCannedResponse(String response) {
    _controller.text = response;
    _controller.selection = TextSelection.fromPosition(
      TextPosition(offset: _controller.text.length),
    );
    _focusNode.requestFocus();
  }

  void _showAttachmentBlockedNotice() {
    if (widget.onAttachmentUnavailableTap != null) {
      widget.onAttachmentUnavailableTap!();
      return;
    }

    final isDark = Theme.of(context).brightness == Brightness.dark;
    showDialog<void>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        backgroundColor: isDark ? AppColors.darkCard : AppColors.lightCard,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(
            color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
          ),
        ),
        title: Row(
          children: [
            const Icon(Icons.lock_outline_rounded, color: AppColors.warning),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'Attachments Restricted',
                style: AppTextStyles.h3(
                  color: isDark
                      ? AppColors.darkTextPrimary
                      : AppColors.lightTextPrimary,
                ),
              ),
            ),
          ],
        ),
        content: Text(
          'Firebase Storage security rules currently deny uploads to chat_attachments/* '
          '(only profile_images/{uid}.jpg is permitted). '
          'No fake attachments or base64 Firestore fallbacks are allowed. '
          'An administrator must update and approve Storage rules before enabling file uploads.',
          style: AppTextStyles.bodySmall(
            color: isDark
                ? AppColors.darkTextSecondary
                : AppColors.lightTextSecondary,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogCtx).pop(),
            child: Text(
              'OK',
              style: AppTextStyles.button(color: AppColors.primary),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final canSend = _hasText && widget.isEnabled;
    final isEditing = widget.editingMessage != null;
    final screenWidth = MediaQuery.sizeOf(context).width;
    final isCompact = screenWidth < 600;

    return Container(
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkCard : AppColors.lightCard,
        border: Border(
          top: BorderSide(
            color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
            width: 1,
          ),
        ),
      ),
      child: SafeArea(
        top: false,
        bottom: true,
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: isCompact ? 10 : 16,
            vertical: 10,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (isEditing) ...[
                Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.primaryTint,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: AppColors.primaryBorder),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.edit_outlined,
                        size: 16,
                        color: AppColors.primary,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Editing message',
                          style: AppTextStyles.caption(
                            color: isDark
                                ? AppColors.darkTextPrimary
                                : AppColors.lightTextPrimary,
                            weight: FontWeight.w600,
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Cancel editing',
                        onPressed: widget.onCancelEdit,
                        constraints: const BoxConstraints(
                          minWidth: 30,
                          minHeight: 30,
                        ),
                        padding: EdgeInsets.zero,
                        visualDensity: VisualDensity.compact,
                        icon: const Icon(
                          Icons.close_rounded,
                          size: 18,
                          color: AppColors.primary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: isDark
                          ? AppColors.darkBackground
                          : const Color(0xFFF1F5F9),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: isDark
                            ? AppColors.darkBorder
                            : AppColors.lightBorder,
                      ),
                    ),
                    child: IconButton(
                      tooltip: 'Attachment permissions info',
                      icon: const Icon(Icons.attach_file_rounded, size: 18),
                      color: isDark
                          ? AppColors.darkTextSecondary
                          : AppColors.lightTextSecondary,
                      onPressed: widget.isEnabled && !isEditing
                          ? _showAttachmentBlockedNotice
                          : null,
                      padding: EdgeInsets.zero,
                    ),
                  ),
                  SizedBox(width: isCompact ? 6 : 8),
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: isDark
                          ? AppColors.darkBackground
                          : const Color(0xFFF1F5F9),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: isDark
                            ? AppColors.darkBorder
                            : AppColors.lightBorder,
                      ),
                    ),
                    child: PopupMenuButton<String>(
                      padding: EdgeInsets.zero,
                      tooltip: 'Quick canned responses',
                      icon: Icon(
                        Icons.bolt_rounded,
                        size: 19,
                        color: isDark
                            ? AppColors.darkTextSecondary
                            : AppColors.lightTextSecondary,
                      ),
                      color: isDark ? AppColors.darkCard : AppColors.lightCard,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                        side: BorderSide(
                          color: isDark
                              ? AppColors.darkBorder
                              : AppColors.lightBorder,
                        ),
                      ),
                      onSelected: isEditing ? null : _insertCannedResponse,
                      itemBuilder: (context) => _cannedResponses.map((r) {
                        return PopupMenuItem<String>(
                          value: r,
                          child: Text(
                            r,
                            style: AppTextStyles.bodySmall(
                              color: isDark
                                  ? AppColors.darkTextPrimary
                                  : AppColors.lightTextPrimary,
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                  SizedBox(width: isCompact ? 6 : 10),
                  Expanded(
                    child: TextField(
                      controller: _controller,
                      focusNode: _focusNode,
                      enabled: widget.isEnabled && !_isSending,
                      minLines: 1,
                      maxLines: 4,
                      textInputAction: TextInputAction.send,
                      onSubmitted: (_) {
                        if (canSend && !_isSending) _sendMessage();
                      },
                      style: AppTextStyles.body(
                        color: isDark
                            ? AppColors.darkTextPrimary
                            : AppColors.lightTextPrimary,
                      ).copyWith(fontSize: 14, height: 1.35),
                      decoration: InputDecoration(
                        hintText: widget.placeholder,
                        hintStyle: AppTextStyles.body(
                          color: isDark
                              ? AppColors.darkTextMuted
                              : AppColors.lightTextMuted,
                        ).copyWith(fontSize: 14, height: 1.35),
                        isDense: true,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                        filled: true,
                        fillColor: isDark
                            ? AppColors.darkBackground
                            : const Color(0xFFF8FAFC),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide(
                            color: isDark
                                ? AppColors.darkBorder
                                : AppColors.lightBorder,
                          ),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide(
                            color: isDark
                                ? AppColors.darkBorder
                                : AppColors.lightBorder,
                          ),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: const BorderSide(
                            color: AppColors.primary,
                            width: 1.5,
                          ),
                        ),
                      ),
                    ),
                  ),
                  SizedBox(width: isCompact ? 6 : 10),
                  MouseRegion(
                    cursor: (canSend && !_isSending)
                        ? SystemMouseCursors.click
                        : SystemMouseCursors.basic,
                    onEnter: (_) => setState(() => _isSendHovered = true),
                    onExit: (_) => setState(() => _isSendHovered = false),
                    child: Tooltip(
                      message: isEditing ? 'Update message' : 'Send message',
                      child: GestureDetector(
                        onTap: (canSend && !_isSending) ? _sendMessage : null,
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 150),
                          width: isCompact ? 40 : 42,
                          height: isCompact ? 40 : 42,
                          decoration: BoxDecoration(
                            color: (canSend || _isSending)
                                ? (_isSendHovered && !_isSending
                                    ? AppColors.primaryHover
                                    : AppColors.primary)
                                : (isDark
                                    ? AppColors.darkBackground
                                    : const Color(0xFFE2E8F0)),
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: (canSend || _isSending)
                                  ? AppColors.primary
                                  : (isDark
                                      ? AppColors.darkBorder
                                      : const Color(0xFFCBD5E1)),
                            ),
                          ),
                          alignment: Alignment.center,
                          child: _isSending
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : Icon(
                                  isEditing
                                      ? Icons.check_rounded
                                      : Icons.send_rounded,
                                  size: 18,
                                  color: canSend
                                      ? Colors.white
                                      : (isDark
                                          ? AppColors.darkTextMuted
                                          : const Color(0xFF94A3B8)),
                                ),
                        ),
                      ),
                    ),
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
