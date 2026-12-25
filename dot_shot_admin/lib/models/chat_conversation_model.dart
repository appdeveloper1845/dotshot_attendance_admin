import 'package:intl/intl.dart';
import 'chat_message_model.dart';

class ChatConversationModel {
  final String id;
  final String employeeId;
  final String employeeName;
  final String employeeEmail;
  final String employeeDepartment;
  final String employeeInitials;
  final String? photoUrl;
  final bool isOnline;
  final DateTime? lastSeen;
  final ChatMessageModel? lastMessage;
  final int unreadCount;
  final DateTime updatedAt;
  final bool isTyping;

  const ChatConversationModel({
    required this.id,
    required this.employeeId,
    required this.employeeName,
    required this.employeeEmail,
    required this.employeeDepartment,
    required this.employeeInitials,
    this.photoUrl,
    this.isOnline = false,
    this.lastSeen,
    this.lastMessage,
    this.unreadCount = 0,
    required this.updatedAt,
    this.isTyping = false,
  });

  String get formattedLastActive {
    if (isOnline) {
      return 'Active now';
    }
    if (lastSeen == null) {
      return 'Offline';
    }

    final now = DateTime.now();
    final difference = now.difference(lastSeen!);

    if (difference.inMinutes < 1) {
      return 'Active just now';
    } else if (difference.inMinutes < 60) {
      return 'Last seen ${difference.inMinutes}m ago';
    } else if (difference.inHours < 24) {
      return 'Last seen ${difference.inHours}h ago';
    } else if (difference.inDays == 1) {
      return 'Last seen yesterday at ${DateFormat('h:mm a').format(lastSeen!)}';
    } else {
      return 'Last seen ${DateFormat('dd MMM').format(lastSeen!)}';
    }
  }

  String get formattedLastMessageTime {
    if (lastMessage == null) return '';
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final msgDate = DateTime(
      lastMessage!.timestamp.year,
      lastMessage!.timestamp.month,
      lastMessage!.timestamp.day,
    );

    if (msgDate == today) {
      return DateFormat('h:mm a').format(lastMessage!.timestamp);
    } else if (msgDate == today.subtract(const Duration(days: 1))) {
      return 'Yesterday';
    } else {
      return DateFormat('dd MMM').format(lastMessage!.timestamp);
    }
  }

  String get lastMessagePreview {
    if (isTyping) {
      return 'Typing...';
    }
    if (lastMessage == null) {
      return 'Start a conversation';
    }
    if (lastMessage!.attachmentName != null && lastMessage!.message.isEmpty) {
      return '📎 Attachment: ${lastMessage!.attachmentName}';
    }
    return lastMessage!.message;
  }

  ChatConversationModel copyWith({
    String? id,
    String? employeeId,
    String? employeeName,
    String? employeeEmail,
    String? employeeDepartment,
    String? employeeInitials,
    String? photoUrl,
    bool? isOnline,
    DateTime? lastSeen,
    ChatMessageModel? lastMessage,
    int? unreadCount,
    DateTime? updatedAt,
    bool? isTyping,
    bool clearLastMessage = false,
  }) {
    return ChatConversationModel(
      id: id ?? this.id,
      employeeId: employeeId ?? this.employeeId,
      employeeName: employeeName ?? this.employeeName,
      employeeEmail: employeeEmail ?? this.employeeEmail,
      employeeDepartment: employeeDepartment ?? this.employeeDepartment,
      employeeInitials: employeeInitials ?? this.employeeInitials,
      photoUrl: photoUrl ?? this.photoUrl,
      isOnline: isOnline ?? this.isOnline,
      lastSeen: lastSeen ?? this.lastSeen,
      lastMessage: clearLastMessage ? null : lastMessage ?? this.lastMessage,
      unreadCount: unreadCount ?? this.unreadCount,
      updatedAt: updatedAt ?? this.updatedAt,
      isTyping: isTyping ?? this.isTyping,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'employeeId': employeeId,
      'employeeName': employeeName,
      'employeeEmail': employeeEmail,
      'employeeDepartment': employeeDepartment,
      'employeeInitials': employeeInitials,
      'photoUrl': photoUrl,
      'isOnline': isOnline,
      'lastSeen': lastSeen?.toIso8601String(),
      'lastMessage': lastMessage?.toJson(),
      'unreadCount': unreadCount,
      'updatedAt': updatedAt.toIso8601String(),
      'isTyping': isTyping,
    };
  }

  factory ChatConversationModel.fromJson(Map<String, dynamic> json) {
    return ChatConversationModel(
      id: json['id'] as String,
      employeeId: json['employeeId'] as String,
      employeeName: json['employeeName'] as String,
      employeeEmail: json['employeeEmail'] as String,
      employeeDepartment: json['employeeDepartment'] as String,
      employeeInitials: json['employeeInitials'] as String,
      photoUrl: json['photoUrl'] as String?,
      isOnline: json['isOnline'] as bool? ?? false,
      lastSeen: json['lastSeen'] != null
          ? DateTime.parse(json['lastSeen'] as String)
          : null,
      lastMessage: json['lastMessage'] != null
          ? ChatMessageModel.fromJson(
              json['lastMessage'] as Map<String, dynamic>,
            )
          : null,
      unreadCount: json['unreadCount'] as int? ?? 0,
      updatedAt: DateTime.parse(json['updatedAt'] as String),
      isTyping: json['isTyping'] as bool? ?? false,
    );
  }
}
