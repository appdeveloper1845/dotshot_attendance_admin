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
  final String? senderUid;
  final String senderName;
  final String senderRole; // 'admin', 'manager', or 'employee'
  final bool isAdmin;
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
    this.senderUid,
    required this.senderName,
    required this.senderRole,
    this.isAdmin = false,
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

  /// True only for explicitly flagged admin/manager messages or legacy `'admin'` senderId.
  /// Removed loose `senderId.contains('admin')` check to prevent sender spoofing.
  bool get isFromAdmin {
    final role = senderRole.toLowerCase().trim();
    return isAdmin ||
        role == 'admin' ||
        role == 'manager' ||
        role == 'super_admin' ||
        senderId.toLowerCase().trim() == 'admin';
  }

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
    String? senderUid,
    String? senderName,
    String? senderRole,
    bool? isAdmin,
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
      senderUid: senderUid ?? this.senderUid,
      senderName: senderName ?? this.senderName,
      senderRole: senderRole ?? this.senderRole,
      isAdmin: isAdmin ?? this.isAdmin,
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

    final senderId = (data['senderId'] ?? '').toString().trim();
    final senderUid = (data['senderUid'] ?? '').toString().trim();
    final senderRole = (data['senderRole'] ?? (senderId == 'admin' ? 'admin' : 'employee'))
        .toString()
        .trim();
    final isAdminFlag = data['isAdmin'] == true ||
        senderRole.toLowerCase() == 'admin' ||
        senderRole.toLowerCase() == 'manager' ||
        senderRole.toLowerCase() == 'super_admin' ||
        senderId.toLowerCase() == 'admin';
    final senderName = (data['senderName'] ?? (isAdminFlag ? 'Admin' : 'Employee'))
        .toString();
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
      senderUid: senderUid.isNotEmpty ? senderUid : null,
      senderName: senderName,
      senderRole: senderRole,
      isAdmin: isAdminFlag,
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
      if (senderUid != null && senderUid!.isNotEmpty) 'senderUid': senderUid,
      'senderName': senderName,
      'senderRole': senderRole,
      'isAdmin': isFromAdmin,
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
      senderId: json['senderId'] as String? ?? '',
      senderUid: json['senderUid'] as String?,
      senderName: json['senderName'] as String? ?? 'Employee',
      senderRole: json['senderRole'] as String? ?? 'employee',
      isAdmin: json['isAdmin'] == true,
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
