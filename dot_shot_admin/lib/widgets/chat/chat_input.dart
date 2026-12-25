import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../app/theme/app_colors.dart';
import '../../app/theme/app_text_styles.dart';
import '../../models/chat_message_model.dart';

class ChatInput extends StatefulWidget {
  final String placeholder;
  final FutureOr<void> Function(
    String text, {
    String? attachmentName,
    String? attachmentType,
  })
  onSendMessage;
  final bool isEnabled;
  final ChatMessageModel? editingMessage;
  final VoidCallback? onCancelEdit;

  const ChatInput({
    super.key,
    this.placeholder = 'Type your message...',
    required this.onSendMessage,
    this.isEnabled = true,
    this.editingMessage,
    this.onCancelEdit,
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
  String? _pendingAttachmentName;
  String? _pendingAttachmentType;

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
    _focusNode = FocusNode();
    _controller.addListener(_onTextChanged);
  }

  @override
  void didUpdateWidget(covariant ChatInput oldWidget) {
    super.didUpdateWidget(oldWidget);
    final editingMessage = widget.editingMessage;
    if (oldWidget.editingMessage?.id != editingMessage?.id ||
        oldWidget.editingMessage?.message != editingMessage?.message) {
      _pendingAttachmentName = null;
      _pendingAttachmentType = null;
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
    final hasContent =
        _controller.text.trim().isNotEmpty || _pendingAttachmentName != null;
    if (hasContent != _hasText) {
      setState(() {
        _hasText = hasContent;
      });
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
    if ((text.isEmpty && _pendingAttachmentName == null) ||
        !widget.isEnabled ||
        _isSending) {
      return;
    }

    final attachmentName = _pendingAttachmentName;
    final attachmentType = _pendingAttachmentType;

    setState(() {
      _isSending = true;
    });

    try {
      await widget.onSendMessage(
        text,
        attachmentName: attachmentName,
        attachmentType: attachmentType,
      );

      if (mounted) {
        _controller.clear();
        setState(() {
          _pendingAttachmentName = null;
          _pendingAttachmentType = null;
          _hasText = false;
        });
        _focusNode.requestFocus();
      }
    } catch (e) {
      debugPrint('[ChatInput] Send message failed: $e');
    } finally {
      if (mounted) {
        setState(() {
          _isSending = false;
        });
      }
    }
  }

  void _insertCannedResponse(String response) {
    _controller.text = response;
    _controller.selection = TextSelection.fromPosition(
      TextPosition(offset: _controller.text.length),
    );
    _focusNode.requestFocus();
  }

  void _showAttachmentPicker() {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    showModalBottomSheet(
      context: context,
      backgroundColor: isDark ? AppColors.darkCard : AppColors.lightCard,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (context) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Select Attachment to Send',
                  style: AppTextStyles.h3(
                    color: isDark
                        ? AppColors.darkTextPrimary
                        : AppColors.lightTextPrimary,
                  ),
                ),
                const SizedBox(height: 14),
                ListTile(
                  leading: const CircleAvatar(
                    backgroundColor: AppColors.primaryTint,
                    child: Icon(
                      Icons.picture_as_pdf,
                      color: AppColors.primary,
                      size: 20,
                    ),
                  ),
                  title: Text(
                    'attendance_guidelines.pdf',
                    style: AppTextStyles.bodyMedium(),
                  ),
                  subtitle: Text(
                    'Policy Document • 420 KB',
                    style: AppTextStyles.caption(),
                  ),
                  onTap: () {
                    Navigator.pop(context);
                    setState(() {
                      _pendingAttachmentName = 'attendance_guidelines.pdf';
                      _pendingAttachmentType = 'document';
                      _hasText = true;
                    });
                  },
                ),
                ListTile(
                  leading: const CircleAvatar(
                    backgroundColor: AppColors.primaryTint,
                    child: Icon(
                      Icons.image,
                      color: AppColors.primary,
                      size: 20,
                    ),
                  ),
                  title: Text(
                    'punch_in_geofence_map.png',
                    style: AppTextStyles.bodyMedium(),
                  ),
                  subtitle: Text(
                    'Location Map Image • 1.2 MB',
                    style: AppTextStyles.caption(),
                  ),
                  onTap: () {
                    Navigator.pop(context);
                    setState(() {
                      _pendingAttachmentName = 'punch_in_geofence_map.png';
                      _pendingAttachmentType = 'image';
                      _hasText = true;
                    });
                  },
                ),
                ListTile(
                  leading: const CircleAvatar(
                    backgroundColor: AppColors.primaryTint,
                    child: Icon(
                      Icons.description,
                      color: AppColors.primary,
                      size: 20,
                    ),
                  ),
                  title: Text(
                    'eod_template_v2.docx',
                    style: AppTextStyles.bodyMedium(),
                  ),
                  subtitle: Text(
                    'Report Template • 88 KB',
                    style: AppTextStyles.caption(),
                  ),
                  onTap: () {
                    Navigator.pop(context);
                    setState(() {
                      _pendingAttachmentName = 'eod_template_v2.docx';
                      _pendingAttachmentType = 'document';
                      _hasText = true;
                    });
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final canSend = _hasText && widget.isEnabled;
    final isEditing = widget.editingMessage != null;
    final screenWidth = MediaQuery.of(context).size.width;
    final isCompact = screenWidth < 600;

    return Container(
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkCard : AppColors.lightCard,
        border: Border(
          top: BorderSide(
            color: isDark ? const Color(0xFF1E293B) : const Color(0xFFE2E8F0),
            width: 1,
          ),
        ),
        boxShadow: isDark
            ? [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.15),
                  blurRadius: 10,
                  offset: const Offset(0, -2),
                ),
              ]
            : [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.03),
                  blurRadius: 8,
                  offset: const Offset(0, -2),
                ),
              ],
      ),
      child: SafeArea(
        top: false,
        bottom: true,
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            isCompact ? 12.0 : 20.0,
            12.0,
            isCompact ? 12.0 : 20.0,
            12.0,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (isEditing) ...[
                Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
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
                          minWidth: 32,
                          minHeight: 32,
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

              // Pending Attachment Chip
              if (_pendingAttachmentName != null) ...[
                Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.primaryTint,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: AppColors.primaryBorder,
                      width: 1,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.attach_file_rounded,
                        size: 16,
                        color: AppColors.primary,
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          _pendingAttachmentName!,
                          style: AppTextStyles.caption(
                            color: isDark
                                ? AppColors.darkTextPrimary
                                : AppColors.lightTextPrimary,
                            weight: FontWeight.w600,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 10),
                      MouseRegion(
                        cursor: SystemMouseCursors.click,
                        child: GestureDetector(
                          onTap: () {
                            setState(() {
                              _pendingAttachmentName = null;
                              _pendingAttachmentType = null;
                              _hasText = _controller.text.trim().isNotEmpty;
                            });
                          },
                          child: Container(
                            padding: const EdgeInsets.all(2),
                            decoration: BoxDecoration(
                              color: AppColors.primary.withValues(alpha: 0.15),
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.close_rounded,
                              size: 13,
                              color: AppColors.primary,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],

              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  // Attachment button
                  Tooltip(
                    message: 'Attach file or image',
                    child: Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: isDark
                            ? const Color(0xFF131C2E)
                            : const Color(0xFFF1F5F9),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: isDark
                              ? const Color(0xFF1E293B)
                              : const Color(0xFFE2E8F0),
                          width: 1,
                        ),
                      ),
                      child: IconButton(
                        icon: const Icon(Icons.attach_file_rounded, size: 19),
                        color: isDark
                            ? AppColors.darkTextSecondary
                            : AppColors.lightTextSecondary,
                        onPressed: widget.isEnabled && !isEditing
                            ? _showAttachmentPicker
                            : null,
                        padding: EdgeInsets.zero,
                        splashRadius: 18,
                        hoverColor: isDark
                            ? AppColors.darkCardHover
                            : const Color(0xFFE2E8F0),
                        tooltip: '',
                      ),
                    ),
                  ),

                  SizedBox(width: isCompact ? 6 : 8),

                  // Canned quick responses button
                  Tooltip(
                    message: 'Quick canned responses',
                    child: Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: isDark
                            ? const Color(0xFF131C2E)
                            : const Color(0xFFF1F5F9),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: isDark
                              ? const Color(0xFF1E293B)
                              : const Color(0xFFE2E8F0),
                          width: 1,
                        ),
                      ),
                      child: PopupMenuButton<String>(
                        padding: EdgeInsets.zero,
                        tooltip: '',
                        icon: Icon(
                          Icons.bolt_rounded,
                          size: 20,
                          color: isDark
                              ? AppColors.darkTextSecondary
                              : AppColors.lightTextSecondary,
                        ),
                        color: isDark
                            ? const Color(0xFF131C2E)
                            : AppColors.lightCard,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                          side: BorderSide(
                            color: isDark
                                ? const Color(0xFF1E293B)
                                : const Color(0xFFE2E8F0),
                            width: 1,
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
                  ),

                  SizedBox(width: isCompact ? 8 : 12),

                  // Message Input Field
                  Expanded(
                    child: KeyboardListener(
                      focusNode: FocusNode(),
                      onKeyEvent: (event) {
                        if (event is KeyDownEvent &&
                            event.logicalKey == LogicalKeyboardKey.enter &&
                            !HardwareKeyboard.instance.isShiftPressed) {
                          if (canSend && !_isSending) {
                            _sendMessage();
                          }
                        }
                      },
                      child: TextField(
                        controller: _controller,
                        focusNode: _focusNode,
                        enabled: widget.isEnabled && !_isSending,
                        minLines: 1,
                        maxLines: 4,
                        textInputAction: TextInputAction.send,
                        onSubmitted: (_) {
                          if (canSend && !_isSending) {
                            _sendMessage();
                          }
                        },
                        style: AppTextStyles.body(
                          color: isDark
                              ? Colors.white
                              : const Color(0xFF0F172A),
                        ).copyWith(fontSize: 14, height: 1.35),
                        decoration: InputDecoration(
                          hintText: widget.placeholder,
                          hintStyle: AppTextStyles.body(
                            color: isDark
                                ? const Color(0xFF64748B)
                                : const Color(0xFF94A3B8),
                          ).copyWith(fontSize: 14, height: 1.35),
                          isDense: true,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 13,
                          ),
                          filled: true,
                          fillColor: isDark
                              ? const Color(0xFF0C1322)
                              : const Color(0xFFF8FAFC),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide(
                              color: isDark
                                  ? const Color(0xFF1E293B)
                                  : const Color(0xFFE2E8F0),
                              width: 1,
                            ),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide(
                              color: isDark
                                  ? const Color(0xFF1E293B)
                                  : const Color(0xFFE2E8F0),
                              width: 1,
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
                  ),

                  SizedBox(width: isCompact ? 8 : 12),

                  // Animated Send Button with Loading Indicator
                  MouseRegion(
                    cursor: (canSend && !_isSending)
                        ? SystemMouseCursors.click
                        : (_isSending
                              ? SystemMouseCursors.wait
                              : SystemMouseCursors.basic),
                    onEnter: (_) => setState(() => _isSendHovered = true),
                    onExit: (_) => setState(() => _isSendHovered = false),
                    child: Tooltip(
                      message: isEditing ? 'Update message' : 'Send message',
                      child: GestureDetector(
                        onTap: (canSend && !_isSending) ? _sendMessage : null,
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 150),
                          width: isCompact ? 40 : 44,
                          height: isCompact ? 40 : 44,
                          decoration: BoxDecoration(
                            color: (canSend || _isSending)
                                ? (_isSendHovered && !_isSending
                                      ? AppColors.primaryHover
                                      : AppColors.primary)
                                : (isDark
                                      ? const Color(0xFF161F30)
                                      : const Color(0xFFE2E8F0)),
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: (canSend || _isSending)
                                  ? AppColors.primary
                                  : (isDark
                                        ? const Color(0xFF1E293B)
                                        : const Color(0xFFCBD5E1)),
                              width: 1,
                            ),
                            boxShadow: (canSend || _isSending)
                                ? [
                                    BoxShadow(
                                      color: AppColors.primary.withValues(
                                        alpha: _isSendHovered && !_isSending
                                            ? 0.45
                                            : 0.28,
                                      ),
                                      blurRadius: _isSendHovered && !_isSending
                                          ? 12
                                          : 8,
                                      offset: const Offset(0, 2),
                                    ),
                                  ]
                                : null,
                          ),
                          alignment: Alignment.center,
                          child: _isSending
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2.2,
                                    valueColor: AlwaysStoppedAnimation<Color>(
                                      Colors.white,
                                    ),
                                  ),
                                )
                              : AnimatedScale(
                                  scale: _isSendHovered && canSend ? 1.06 : 1.0,
                                  duration: const Duration(milliseconds: 150),
                                  child: Icon(
                                    isEditing
                                        ? Icons.check_rounded
                                        : Icons.send_rounded,
                                    size: 19,
                                    color: canSend
                                        ? Colors.white
                                        : (isDark
                                              ? const Color(0xFF475569)
                                              : const Color(0xFF94A3B8)),
                                  ),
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
