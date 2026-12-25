import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';
import '../core/services/firestore_service.dart';

enum ChatMessageStatus {
  sending,
  sent,
  delivered,
  read,
}

class ChatMessageModel {
  final String id;
  final String conversationId; // Employee UID
  final String senderId;
  final String senderName;
  final String senderRole; // 'admin' or 'employee'
  final String message;
  final DateTime timestamp;
  final ChatMessageStatus status;
  final String? attachmentName;
  final String? attachmentType; // 'image', 'document', 'location'
  final String? attachmentUrl;
  final bool edited;
  final DateTime? editedAt;
  final bool deleted;
  final DateTime? deletedAt;

  const ChatMessageModel({
    required this.id,
    required this.conversationId,
    required this.senderId,
    required this.senderName,
    required this.senderRole,
    required this.message,
    required this.timestamp,
    this.status = ChatMessageStatus.sent,
    this.attachmentName,
    this.attachmentType,
    this.attachmentUrl,
    this.edited = false,
    this.editedAt,
    this.deleted = false,
    this.deletedAt,
  });

  bool get isFromAdmin =>
      senderRole.toLowerCase() == 'admin' ||
      senderId.toLowerCase() == 'admin' ||
      senderId.toLowerCase().contains('admin');

  String get formattedTime {
    return DateFormat('h:mm a').format(timestamp);
  }

  String get formattedDate {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final messageDate = DateTime(timestamp.year, timestamp.month, timestamp.day);

    if (messageDate == today) {
      return 'Today';
    } else if (messageDate == today.subtract(const Duration(days: 1))) {
      return 'Yesterday';
    } else {
      return DateFormat('dd MMM yyyy').format(timestamp);
    }
  }

  ChatMessageModel copyWith({
    String? id,
    String? conversationId,
    String? senderId,
    String? senderName,
    String? senderRole,
    String? message,
    DateTime? timestamp,
    ChatMessageStatus? status,
    String? attachmentName,
    String? attachmentType,
    String? attachmentUrl,
    bool? edited,
    DateTime? editedAt,
    bool? deleted,
    DateTime? deletedAt,
  }) {
    return ChatMessageModel(
      id: id ?? this.id,
      conversationId: conversationId ?? this.conversationId,
      senderId: senderId ?? this.senderId,
      senderName: senderName ?? this.senderName,
      senderRole: senderRole ?? this.senderRole,
      message: message ?? this.message,
      timestamp: timestamp ?? this.timestamp,
      status: status ?? this.status,
      attachmentName: attachmentName ?? this.attachmentName,
      attachmentType: attachmentType ?? this.attachmentType,
      attachmentUrl: attachmentUrl ?? this.attachmentUrl,
      edited: edited ?? this.edited,
      editedAt: editedAt ?? this.editedAt,
      deleted: deleted ?? this.deleted,
      deletedAt: deletedAt ?? this.deletedAt,
    );
  }

  factory ChatMessageModel.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc,
    String conversationId,
  ) {
    final data = doc.data() ?? {};
    final docId = doc.id;

    final senderId = (data['senderId'] ?? '').toString();
    final senderName = (data['senderName'] ?? (senderId == 'admin' ? 'Admin' : 'Employee')).toString();
    final senderRole = (data['senderRole'] ?? (senderId == 'admin' ? 'admin' : 'employee')).toString();
    final text = (data['text'] ?? data['message'] ?? '').toString();

    final time = FirestoreService.parseDateTime(data['timestamp'] ?? data['createdAt']) ?? DateTime.now();

    final statusStr = data['status']?.toString();
    ChatMessageStatus msgStatus = ChatMessageStatus.sent;
    if (statusStr != null) {
      msgStatus = ChatMessageStatus.values.firstWhere(
        (e) => e.name == statusStr,
        orElse: () => ChatMessageStatus.sent,
      );
    }

    return ChatMessageModel(
      id: docId,
      conversationId: conversationId,
      senderId: senderId,
      senderName: senderName,
      senderRole: senderRole,
      message: text,
      timestamp: time,
      status: msgStatus,
      attachmentName: data['attachmentName']?.toString(),
      attachmentType: data['attachmentType']?.toString(),
      attachmentUrl: data['attachmentUrl']?.toString(),
      edited: data['edited'] == true,
      editedAt: FirestoreService.parseDateTime(data['editedAt']),
      deleted: data['deleted'] == true,
      deletedAt: FirestoreService.parseDateTime(data['deletedAt']),
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'text': message,
      'message': message,
      'senderId': senderId,
      'senderName': senderName,
      'senderRole': senderRole,
      'timestamp': Timestamp.fromDate(timestamp),
      'status': status.name,
      if (attachmentName != null) 'attachmentName': attachmentName,
      if (attachmentType != null) 'attachmentType': attachmentType,
      if (attachmentUrl != null) 'attachmentUrl': attachmentUrl,
      if (edited) 'edited': true,
      if (editedAt != null) 'editedAt': Timestamp.fromDate(editedAt!),
      if (deleted) 'deleted': true,
      if (deletedAt != null) 'deletedAt': Timestamp.fromDate(deletedAt!),
    };
  }

  Map<String, dynamic> toJson() => toFirestore();

  factory ChatMessageModel.fromJson(Map<String, dynamic> json) {
    return ChatMessageModel(
      id: json['id'] as String? ?? 'msg_${DateTime.now().millisecondsSinceEpoch}',
      conversationId: json['conversationId'] as String? ?? '',
      senderId: json['senderId'] as String? ?? 'admin',
      senderName: json['senderName'] as String? ?? 'Admin',
      senderRole: json['senderRole'] as String? ?? 'admin',
      message: (json['message'] ?? json['text'] ?? '') as String,
      timestamp: json['timestamp'] != null
          ? (FirestoreService.parseDateTime(json['timestamp']) ?? DateTime.now())
          : DateTime.now(),
      status: ChatMessageStatus.values.firstWhere(
        (e) => e.name == json['status'],
        orElse: () => ChatMessageStatus.sent,
      ),
      attachmentName: json['attachmentName'] as String?,
      attachmentType: json['attachmentType'] as String?,
      attachmentUrl: json['attachmentUrl'] as String?,
      edited: json['edited'] == true,
      editedAt: FirestoreService.parseDateTime(json['editedAt']),
      deleted: json['deleted'] == true,
      deletedAt: FirestoreService.parseDateTime(json['deletedAt']),
    );
  }
}
