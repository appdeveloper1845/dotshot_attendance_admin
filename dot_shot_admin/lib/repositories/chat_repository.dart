import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import '../core/constants/app_constants.dart';
import '../models/chat_conversation_model.dart';
import '../models/chat_message_model.dart';
import '../models/employee.dart';

abstract class ChatRepositoryInterface {
  List<ChatConversationModel> get conversations;
  List<ChatConversationModel> get allConversations;
  ChatConversationModel? get selectedConversation;
  List<ChatMessageModel> get selectedMessages;
  int get totalUnreadCount;
  void selectConversation(String? conversationId);
  void startConversationWithEmployee(Employee emp);
  void setSearchQuery(String query);
  void setFilter(String filter);
  Future<void> sendMessage(
    String conversationId,
    String text, {
    String? attachmentName,
    String? attachmentType,
    String? attachmentUrl,
  });
  Future<void> editMessage(
    String conversationId,
    ChatMessageModel message,
    String text,
  );
  Future<void> deleteMessage(String conversationId, ChatMessageModel message);
  void markAsRead(String conversationId);
}

class ChatRepository extends ChangeNotifier implements ChatRepositoryInterface {
  final FirebaseFirestore? _firestore;
  StreamSubscription? _conversationsSubscription;
  StreamSubscription? _messagesSubscription;

  final Map<String, List<ChatMessageModel>> _messages = {};
  final Set<String> _deletingMessageIds = {};
  List<ChatConversationModel> _conversations = [];
  bool _isLoading = true;
  bool _isLoadingMessages = false;

  String? _selectedConversationId;
  String _searchQuery = '';
  String _filter = 'all'; // 'all', 'unread', 'online'

  ChatRepository({FirebaseFirestore? firestore})
    : _firestore =
          firestore ??
          (Firebase.apps.isNotEmpty ? FirebaseFirestore.instance : null) {
    _initConversationsStream();
  }

  @override
  void dispose() {
    _conversationsSubscription?.cancel();
    _messagesSubscription?.cancel();
    super.dispose();
  }

  // --- Getters ---

  bool get isLoading => _isLoading;
  bool get isLoadingMessages => _isLoadingMessages;
  String? get selectedConversationId => _selectedConversationId;
  String get searchQuery => _searchQuery;
  String get filter => _filter;

  @override
  List<ChatConversationModel> get allConversations =>
      List.unmodifiable(_conversations);

  @override
  int get totalUnreadCount {
    return _conversations.fold<int>(
      0,
      (total, conv) => total + conv.unreadCount,
    );
  }

  @override
  ChatConversationModel? get selectedConversation {
    if (_selectedConversationId == null) return null;
    final index = _conversations.indexWhere(
      (c) => c.id == _selectedConversationId,
    );
    return index != -1 ? _conversations[index] : null;
  }

  @override
  List<ChatMessageModel> get selectedMessages {
    if (_selectedConversationId == null) return [];
    return List.unmodifiable(
      (_messages[_selectedConversationId] ?? [])
          .where((message) => !message.deleted),
    );
  }

  List<ChatMessageModel> getMessages(String conversationId) {
    return List.unmodifiable(
      (_messages[conversationId] ?? []).where((message) => !message.deleted),
    );
  }

  @override
  List<ChatConversationModel> get conversations {
    return _conversations.where((conv) {
      final matchesSearch =
          _searchQuery.isEmpty ||
          conv.employeeName.toLowerCase().contains(
            _searchQuery.toLowerCase(),
          ) ||
          conv.employeeId.toLowerCase().contains(_searchQuery.toLowerCase()) ||
          conv.employeeEmail.toLowerCase().contains(
            _searchQuery.toLowerCase(),
          ) ||
          conv.employeeDepartment.toLowerCase().contains(
            _searchQuery.toLowerCase(),
          );

      if (!matchesSearch) return false;

      if (_filter == 'unread') return conv.unreadCount > 0;
      if (_filter == 'online') return conv.isOnline;
      return true;
    }).toList();
  }

  void _initConversationsStream() {
    final fs = _firestore;
    if (Firebase.apps.isEmpty || fs == null) {
      _isLoading = false;
      notifyListeners();
      return;
    }

    // Build conversation list from the users collection (every non-admin employee)
    _conversationsSubscription = fs
        .collection(AppConstants.colUsers)
        .snapshots()
        .listen(
          (usersSnap) {
            _isLoading = false;
            final List<ChatConversationModel> convList = [];

            for (final userDoc in usersSnap.docs) {
              final data = userDoc.data();
              final uid = userDoc.id;
              final role = (data['role'] ?? 'employee')
                  .toString()
                  .toLowerCase();

              // Exclude admin accounts from the conversation list
              if (role == 'admin') continue;

              final name = (data['Username'] ?? data['name'] ?? 'Employee')
                  .toString();
              final email = (data['EmailAddress'] ?? data['email'] ?? '')
                  .toString();
              final dept =
                  (data['Department'] ?? data['department'] ?? 'General')
                      .toString();
              final empId = (data['empId'] ?? data['employeeId'] ?? uid)
                  .toString();

              final rawPhoto =
                  (data['photoUrl'] ??
                          data['photoURL'] ??
                          data['profileImage'] ??
                          data['profile_image'] ??
                          data['profilePicture'] ??
                          data['profile_picture'] ??
                          data['profilePic'] ??
                          data['profilePicUrl'] ??
                          data['avatarPath'] ??
                          data['avatarUrl'] ??
                          data['avatar'] ??
                          data['imageUrl'] ??
                          data['image'] ??
                          data['photo'])
                      ?.toString()
                      .trim();
              final photo = (rawPhoto != null && rawPhoto.isNotEmpty)
                  ? rawPhoto
                  : null;

              convList.add(
                ChatConversationModel(
                  id: uid,
                  employeeId: empId,
                  employeeName: name,
                  employeeEmail: email,
                  employeeDepartment: dept,
                  employeeInitials: Employee.generateInitials(name),
                  photoUrl: photo,
                  isOnline: true,
                  updatedAt: DateTime.now(),
                ),
              );
            }

            _conversations = convList;

            if (_selectedConversationId == null && _conversations.isNotEmpty) {
              selectConversation(_conversations.first.id);
            } else {
              notifyListeners();
            }
          },
          onError: (err) {
            _isLoading = false;
            debugPrint('[ChatRepository] Conversations stream error: $err');
            notifyListeners();
          },
        );
  }

  @override
  void selectConversation(String? conversationId) {
    if (conversationId == null) return;
    _selectedConversationId = conversationId;
    _subscribeToMessages(conversationId);
    markAsRead(conversationId);
    notifyListeners();
  }

  @override
  void startConversationWithEmployee(Employee emp) {
    final targetId = emp.uid.isNotEmpty ? emp.uid : emp.id;
    final exists = _conversations.any((c) => c.id == targetId);
    if (!exists) {
      final newConv = ChatConversationModel(
        id: targetId,
        employeeName: emp.name,
        employeeId: emp.id,
        employeeEmail: emp.email,
        employeeDepartment: emp.department,
        employeeInitials: emp.initials,
        photoUrl: emp.photoUrl,
        unreadCount: 0,
        isOnline: true,
        updatedAt: DateTime.now(),
      );
      _conversations.insert(0, newConv);
    }
    selectConversation(targetId);
  }

  void _subscribeToMessages(String conversationId) {
    _messagesSubscription?.cancel();
    _isLoadingMessages = true;
    final fs = _firestore;
    if (Firebase.apps.isEmpty || fs == null) {
      _isLoadingMessages = false;
      notifyListeners();
      return;
    }

    _messagesSubscription = fs
        .collection(AppConstants.colChats)
        .doc(conversationId)
        .collection(AppConstants.colMessages)
        .orderBy('timestamp', descending: false)
        .snapshots()
        .listen(
          (snapshot) {
            _isLoadingMessages = false;
            final msgs = snapshot.docs
                .map(
                  (doc) => ChatMessageModel.fromFirestore(doc, conversationId),
                )
                .toList();

            _messages[conversationId] = msgs;

            final lastMsg = _lastVisibleMessage(msgs);
            final convIndex = _conversations.indexWhere(
              (c) => c.id == conversationId,
            );
            if (convIndex != -1) {
              _conversations[convIndex] = _conversations[convIndex].copyWith(
                lastMessage: lastMsg,
                clearLastMessage: lastMsg == null,
                updatedAt:
                    lastMsg?.timestamp ?? _conversations[convIndex].updatedAt,
              );
            }

            notifyListeners();
          },
          onError: (err) {
            _isLoadingMessages = false;
            debugPrint('[ChatRepository] Messages stream error: $err');
            notifyListeners();
          },
        );
  }

  @override
  void setSearchQuery(String query) {
    _searchQuery = query;
    notifyListeners();
  }

  @override
  void setFilter(String filter) {
    _filter = filter;
    notifyListeners();
  }

  @override
  Future<void> sendMessage(
    String conversationId,
    String text, {
    String? attachmentName,
    String? attachmentType,
    String? attachmentUrl,
  }) async {
    final cleanText = text.trim();
    if (cleanText.isEmpty && attachmentName == null) return;

    final msgId = 'msg_${DateTime.now().millisecondsSinceEpoch}';
    final now = DateTime.now();

    final newMsg = ChatMessageModel(
      id: msgId,
      conversationId: conversationId,
      senderId: 'admin',
      senderName: 'DotShot Admin',
      senderRole: 'admin',
      message: cleanText,
      timestamp: now,
      status: ChatMessageStatus.sent,
      attachmentName: attachmentName,
      attachmentType: attachmentType,
      attachmentUrl: attachmentUrl,
    );

    // Optimistically update local list
    _messages[conversationId] = [...(_messages[conversationId] ?? []), newMsg];
    notifyListeners();

    final fs = _firestore;
    if (fs == null || Firebase.apps.isEmpty) return;

    try {
      await fs
          .collection(AppConstants.colChats)
          .doc(conversationId)
          .collection(AppConstants.colMessages)
          .doc(msgId)
          .set(newMsg.toFirestore());

      await fs.collection(AppConstants.colChats).doc(conversationId).set({
        'lastMessage': cleanText.isNotEmpty
            ? cleanText
            : 'Attachment: $attachmentName',
        'lastSender': 'admin',
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    } catch (e) {
      debugPrint('[ChatRepository] Error sending message: $e');
    }
  }

  @override
  Future<void> editMessage(
    String conversationId,
    ChatMessageModel message,
    String text,
  ) async {
    final cleanText = text.trim();
    if (cleanText.isEmpty) {
      throw ArgumentError.value(text, 'text', 'Message cannot be empty.');
    }
    if (message.conversationId != conversationId ||
        !message.isFromAdmin ||
        message.deleted ||
        message.attachmentName != null) {
      throw StateError('This message cannot be edited.');
    }

    final fs = _firestore;
    if (fs == null || Firebase.apps.isEmpty) {
      throw StateError(
        'Chat is unavailable because Firestore is not initialized.',
      );
    }

    final messageRef = fs
        .collection(AppConstants.colChats)
        .doc(conversationId)
        .collection(AppConstants.colMessages)
        .doc(message.id);

    await fs.runTransaction((transaction) async {
      final snapshot = await transaction.get(messageRef);
      if (!snapshot.exists) {
        throw StateError('The message no longer exists.');
      }

      final current = ChatMessageModel.fromFirestore(snapshot, conversationId);
      if (!current.isFromAdmin ||
          current.deleted ||
          current.attachmentName != null) {
        throw StateError('This message can no longer be edited.');
      }

      transaction.update(messageRef, {
        'text': cleanText,
        'message': cleanText,
        'edited': true,
        'editedAt': FieldValue.serverTimestamp(),
      });
    });
  }

  @override
  Future<void> deleteMessage(
    String conversationId,
    ChatMessageModel message,
  ) async {
    if (message.conversationId != conversationId) {
      throw StateError('Message does not belong to this conversation.');
    }

    final fs = _firestore;
    if (fs == null || Firebase.apps.isEmpty) {
      throw StateError(
        'Chat is unavailable because Firestore is not initialized.',
      );
    }

    final messageKey = '$conversationId/${message.id}';
    if (!_deletingMessageIds.add(messageKey)) return;

    final messageRef = fs
        .collection(AppConstants.colChats)
        .doc(conversationId)
        .collection(AppConstants.colMessages)
        .doc(message.id);

    final current = _findMessage(conversationId, message.id);
    if (current == null) {
      _deletingMessageIds.remove(messageKey);
      throw StateError('The message no longer exists.');
    }
    if (current.deleted) {
      _deletingMessageIds.remove(messageKey);
      return;
    }

    final optimisticDeletedAt = DateTime.now();
    _replaceMessage(
      conversationId,
      current.copyWith(
        deleted: true,
        deletedAt: optimisticDeletedAt,
      ),
    );

    try {
      await messageRef.update({
        'deleted': true,
        'deletedAt': FieldValue.serverTimestamp(),
      });
    } catch (_) {
      final latest = _findMessage(conversationId, message.id);
      if (latest?.deleted == true) {
        _replaceMessage(conversationId, current);
      }
      rethrow;
    } finally {
      _deletingMessageIds.remove(messageKey);
    }
  }

  ChatMessageModel? _findMessage(String conversationId, String messageId) {
    for (final message
        in _messages[conversationId] ?? const <ChatMessageModel>[]) {
      if (message.id == messageId) return message;
    }
    return null;
  }

  ChatMessageModel? _lastVisibleMessage(List<ChatMessageModel> messages) {
    for (final message in messages.reversed) {
      if (!message.deleted) return message;
    }
    return null;
  }

  void _replaceMessage(String conversationId, ChatMessageModel replacement) {
    final messages = _messages[conversationId];
    if (messages == null) return;

    final index = messages.indexWhere(
      (message) => message.id == replacement.id,
    );
    if (index == -1) return;

    final updatedMessages = List<ChatMessageModel>.of(messages);
    updatedMessages[index] = replacement;
    _messages[conversationId] = updatedMessages;

    final conversationIndex = _conversations.indexWhere(
      (conversation) => conversation.id == conversationId,
    );
    if (conversationIndex != -1) {
      final lastMessage = _lastVisibleMessage(updatedMessages);
      _conversations[conversationIndex] =
          _conversations[conversationIndex].copyWith(
            lastMessage: lastMessage,
            clearLastMessage: lastMessage == null,
          );
    }

    notifyListeners();
  }

  @override
  void markAsRead(String conversationId) {
    final msgs = _messages[conversationId];
    if (msgs == null || msgs.isEmpty) return;

    final unread = msgs
        .where((m) => !m.isFromAdmin && m.status != ChatMessageStatus.read)
        .toList();
    if (unread.isEmpty) return;

    final fs = _firestore;
    if (fs == null || Firebase.apps.isEmpty) {
      final convIndex = _conversations.indexWhere(
        (c) => c.id == conversationId,
      );
      if (convIndex != -1) {
        _conversations[convIndex] = _conversations[convIndex].copyWith(
          unreadCount: 0,
        );
        notifyListeners();
      }
      return;
    }

    for (final m in unread) {
      fs
          .collection(AppConstants.colChats)
          .doc(conversationId)
          .collection(AppConstants.colMessages)
          .doc(m.id)
          .update({'status': 'read'})
          .catchError((_) {});
    }

    final convIndex = _conversations.indexWhere((c) => c.id == conversationId);
    if (convIndex != -1) {
      _conversations[convIndex] = _conversations[convIndex].copyWith(
        unreadCount: 0,
      );
      notifyListeners();
    }
  }
}
