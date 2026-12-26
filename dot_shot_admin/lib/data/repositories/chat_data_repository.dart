import 'dart:typed_data';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import '../../core/constants/app_constants.dart';
import '../../core/exceptions/app_exception.dart';
import '../../core/services/logger_service.dart';
import '../../core/services/storage_service.dart';
import '../../core/utils/batch_utils.dart';
import '../../models/chat_message_model.dart';

/// Stateless Firestore + Storage repository for the Chat/Messaging module.
///
/// Enforces admin/manager access, prevents sender impersonation by requiring a
/// verified `actorUid`, bounds/paginates message queries, preserves companion
/// employee-app chat schema (`chats/{uid}/messages/{id}`), and validates
/// attachments honestly without base64 Firestore fallbacks.
class ChatDataRepository {
  final FirebaseFirestore? _firestoreOverride;
  final StorageService? _storageOverride;

  static const int maxAttachmentBytes = 5 * 1024 * 1024; // 5 MB
  static const Set<String> allowedAttachmentMimeTypes = {
    'image/jpeg',
    'image/png',
    'image/webp',
    'application/pdf',
    'text/plain',
    'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
  };

  ChatDataRepository({
    FirebaseFirestore? firestore,
    StorageService? storageService,
  })  : _firestoreOverride = firestore,
        _storageOverride = storageService;

  FirebaseFirestore? get _firestore =>
      _firestoreOverride ??
      (Firebase.apps.isNotEmpty ? FirebaseFirestore.instance : null);

  StorageService get _storage => _storageOverride ?? StorageService();

  bool get hasFirestore => _firestore != null;

  static bool canAccessChats(String? role) {
    final r = (role ?? '').toLowerCase().trim();
    return r == AppConstants.roleAdmin ||
        r == AppConstants.roleManager ||
        r == 'super_admin';
  }

  void _requireAdminAccess(String actorRole) {
    if (!canAccessChats(actorRole)) {
      throw AppException.permissionDenied(
        'Only authorized administrators or managers can access employee chats.',
      );
    }
  }

  void _validateConversationId(String conversationId) {
    if (conversationId.trim().isEmpty) {
      throw AppException.validation('Invalid conversation ID.');
    }
  }

  void _validateSender(String actorUid, String actorRole) {
    _requireAdminAccess(actorRole);
    if (actorUid.trim().isEmpty) {
      throw AppException.unauthenticated(
        'Cannot send message without a verified sender UID.',
      );
    }
  }

  /// Validates an attachment strictly before attempting Storage upload.
  static String? validateAttachment({
    required String fileName,
    required Uint8List bytes,
    required String contentType,
  }) {
    final cleanName = fileName.trim();
    if (cleanName.isEmpty) {
      return 'Attachment file name is missing.';
    }
    if (bytes.isEmpty) {
      return 'Attachment file is empty.';
    }
    if (bytes.length > maxAttachmentBytes) {
      return 'Attachment exceeds the 5 MB size limit.';
    }
    final mime = contentType.toLowerCase().trim();
    if (!allowedAttachmentMimeTypes.contains(mime)) {
      return 'Unsupported file type ($mime). Allowed: JPEG, PNG, WebP, PDF, TXT, DOCX.';
    }
    return null;
  }

  /// Uploads a validated chat attachment to Firebase Storage without any base64 fallback.
  /// Surfaces honest permission errors if Storage rules deny `chat_attachments/*`.
  Future<String> uploadAttachment({
    required String employeeUid,
    required String fileName,
    required Uint8List bytes,
    required String contentType,
    required String actorRole,
  }) async {
    _requireAdminAccess(actorRole);
    _validateConversationId(employeeUid);

    final validationError = validateAttachment(
      fileName: fileName,
      bytes: bytes,
      contentType: contentType,
    );
    if (validationError != null) {
      throw AppException.validation(validationError);
    }

    try {
      final url = await _storage.uploadChatAttachment(
        employeeUid: employeeUid.trim(),
        fileName: fileName.trim(),
        bytes: bytes,
        contentType: contentType.trim(),
      );
      if (url == null || url.trim().isEmpty) {
        throw AppException.network(
          'Storage upload unavailable. Check Firebase Storage configuration.',
        );
      }
      return url;
    } on AppException {
      rethrow;
    } on FirebaseException catch (e) {
      LoggerService.error('ChatRepo', 'Storage upload failed: ${e.code}', e);
      if (e.code == 'unauthorized' || e.code == 'permission-denied') {
        throw AppException.permissionDenied(
          'Chat attachment uploads are blocked by Firebase Storage security rules. '
          'An administrator must update and approve Storage rules before uploads can work.',
        );
      }
      throw AppException.network('Attachment upload failed: ${e.message ?? e.code}');
    } catch (e) {
      LoggerService.error('ChatRepo', 'Unexpected upload error', e);
      throw AppException.network('Attachment upload failed: $e');
    }
  }

  /// Bounded stream of chat metadata documents (`chats/{uid}`) for previews & unread counts.
  Stream<QuerySnapshot<Map<String, dynamic>>> streamChatSummaries({
    int limit = 200,
  }) {
    final fs = _firestore;
    if (fs == null) return const Stream.empty();
    return fs.collection(AppConstants.colChats).limit(limit).snapshots();
  }

  /// Bounded/paginated stream of messages for a single conversation.
  /// Queries descending by `timestamp` so the newest [limit] messages load first;
  /// controller reverses to chronological order for display.
  Stream<QuerySnapshot<Map<String, dynamic>>> streamMessages(
    String conversationId, {
    int limit = 50,
  }) {
    final fs = _firestore;
    if (fs == null || conversationId.trim().isEmpty) {
      return const Stream.empty();
    }
    return fs
        .collection(AppConstants.colChats)
        .doc(conversationId.trim())
        .collection(AppConstants.colMessages)
        .orderBy('timestamp', descending: true)
        .limit(limit)
        .snapshots();
  }

  /// Sends a message under the verified `actorUid` (no sender impersonation).
  Future<ChatMessageModel> sendMessage({
    required String conversationId,
    required String text,
    required String actorUid,
    required String actorName,
    required String actorRole,
    String? attachmentName,
    String? attachmentType,
    String? attachmentUrl,
  }) async {
    _validateConversationId(conversationId);
    _validateSender(actorUid, actorRole);

    final cleanText = text.trim();
    final hasRealAttachment =
        attachmentName != null &&
        attachmentName.trim().isNotEmpty &&
        attachmentUrl != null &&
        attachmentUrl.trim().isNotEmpty;

    if (attachmentName != null && !hasRealAttachment) {
      throw AppException.validation(
        'Cannot attach file without a verified Storage download URL.',
      );
    }

    if (cleanText.isEmpty && !hasRealAttachment) {
      throw AppException.validation('Message cannot be empty.');
    }

    final cleanConvId = conversationId.trim();
    final cleanUid = actorUid.trim();
    final cleanName =
        actorName.trim().isNotEmpty ? actorName.trim() : 'DotShot Admin';
    final cleanRole = actorRole.toLowerCase().trim();
    final now = DateTime.now();
    final fs = _firestore;

    final docId = fs != null
        ? fs
            .collection(AppConstants.colChats)
            .doc(cleanConvId)
            .collection(AppConstants.colMessages)
            .doc()
            .id
        : 'msg_${now.microsecondsSinceEpoch}';

    final msg = ChatMessageModel(
      id: docId,
      conversationId: cleanConvId,
      senderId: cleanUid,
      senderUid: cleanUid,
      senderName: cleanName,
      senderRole: cleanRole,
      isAdmin: true,
      message: cleanText,
      timestamp: now,
      status: ChatMessageStatus.sent,
      attachmentName: hasRealAttachment ? attachmentName.trim() : null,
      attachmentType: hasRealAttachment ? attachmentType : null,
      attachmentUrl: hasRealAttachment ? attachmentUrl.trim() : null,
    );

    if (fs == null) return msg;

    try {
      final batch = fs.batch();
      final msgRef = fs
          .collection(AppConstants.colChats)
          .doc(cleanConvId)
          .collection(AppConstants.colMessages)
          .doc(docId);
      final chatRef = fs.collection(AppConstants.colChats).doc(cleanConvId);

      batch.set(msgRef, msg.toFirestore());
      batch.set(
        chatRef,
        {
          'lastMessage': cleanText.isNotEmpty
              ? cleanText
              : 'Attachment: ${msg.attachmentName}',
          'lastSender': cleanUid,
          'lastSenderUid': cleanUid,
          'lastSenderRole': cleanRole,
          'updatedAt': FieldValue.serverTimestamp(),
        },
        SetOptions(merge: true),
      );
      await batch.commit();

      LoggerService.info(
        'ChatRepo',
        'Sent message in conversation ${LoggerService.redact(cleanConvId)}.',
      );
      return msg;
    } catch (e) {
      LoggerService.error('ChatRepo', 'Error sending message', e);
      rethrow;
    }
  }

  /// Edits an admin-sent text message without overwriting unrelated fields.
  Future<void> editMessage({
    required String conversationId,
    required ChatMessageModel message,
    required String newText,
    required String actorUid,
    required String actorRole,
  }) async {
    _validateConversationId(conversationId);
    _validateSender(actorUid, actorRole);

    final cleanText = newText.trim();
    if (cleanText.isEmpty) {
      throw AppException.validation('Message cannot be empty.');
    }
    if (message.conversationId != conversationId ||
        !message.isFromAdmin ||
        message.deleted ||
        message.attachmentName != null) {
      throw AppException.validation('This message cannot be edited.');
    }

    final fs = _firestore;
    if (fs == null) {
      throw AppException.network('Database unavailable. Please try again.');
    }

    final messageRef = fs
        .collection(AppConstants.colChats)
        .doc(conversationId.trim())
        .collection(AppConstants.colMessages)
        .doc(message.id);

    try {
      await fs.runTransaction((tx) async {
        final snap = await tx.get(messageRef);
        if (!snap.exists) {
          throw AppException.notFound('The message no longer exists.');
        }
        final current = ChatMessageModel.fromFirestore(snap, conversationId);
        if (!current.isFromAdmin ||
            current.deleted ||
            current.attachmentName != null) {
          throw AppException.validation('This message can no longer be edited.');
        }
        tx.update(messageRef, {
          'text': cleanText,
          'message': cleanText,
          'edited': true,
          'editedAt': FieldValue.serverTimestamp(),
        });
      });
    } catch (e) {
      LoggerService.error('ChatRepo', 'Error editing message', e);
      rethrow;
    }
  }

  /// Soft-deletes a message belonging to [conversationId] without modifying unrelated fields.
  Future<void> deleteMessage({
    required String conversationId,
    required ChatMessageModel message,
    required String actorUid,
    required String actorRole,
  }) async {
    _validateConversationId(conversationId);
    _validateSender(actorUid, actorRole);

    if (message.conversationId != conversationId) {
      throw AppException.validation(
        'Message does not belong to this conversation.',
      );
    }

    final fs = _firestore;
    if (fs == null) {
      throw AppException.network('Database unavailable. Please try again.');
    }

    try {
      await fs
          .collection(AppConstants.colChats)
          .doc(conversationId.trim())
          .collection(AppConstants.colMessages)
          .doc(message.id)
          .update({
        'deleted': true,
        'deletedAt': FieldValue.serverTimestamp(),
        'deletedByUid': actorUid.trim(),
      });
    } catch (e) {
      LoggerService.error('ChatRepo', 'Error deleting message', e);
      rethrow;
    }
  }

  /// Marks specific unread employee messages in [conversationId] as read in chunked batches.
  Future<void> markMessagesRead({
    required String conversationId,
    required List<ChatMessageModel> unreadMessages,
    required String actorRole,
  }) async {
    _validateConversationId(conversationId);
    _requireAdminAccess(actorRole);

    final validUnread = unreadMessages
        .where(
          (m) =>
              m.conversationId == conversationId &&
              !m.isFromAdmin &&
              m.status != ChatMessageStatus.read,
        )
        .toList();
    if (validUnread.isEmpty) return;

    final fs = _firestore;
    if (fs == null) return;

    try {
      final ops = <void Function(WriteBatch batch)>[
        for (final m in validUnread)
          (batch) => batch.update(
                fs
                    .collection(AppConstants.colChats)
                    .doc(conversationId.trim())
                    .collection(AppConstants.colMessages)
                    .doc(m.id),
                {'status': ChatMessageStatus.read.name},
              ),
        (batch) => batch.set(
              fs.collection(AppConstants.colChats).doc(conversationId.trim()),
              {'adminUnreadCount': 0},
              SetOptions(merge: true),
            ),
      ];
      await BatchUtils.commitChunked(fs, ops);
    } catch (e) {
      LoggerService.error('ChatRepo', 'Error marking messages read', e);
      rethrow;
    }
  }
}
