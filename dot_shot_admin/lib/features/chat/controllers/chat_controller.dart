import 'dart:async';
import 'dart:typed_data';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:get/get.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/exceptions/app_exception.dart';
import '../../../core/services/auth_service.dart';
import '../../../core/services/firestore_service.dart';
import '../../../core/services/logger_service.dart';
import '../../../core/utils/string_utils.dart';
import '../../../data/providers/shared_firestore_streams.dart';
import '../../../data/repositories/chat_data_repository.dart';
import '../../../models/chat_conversation_model.dart';
import '../../../models/chat_message_model.dart';
import '../../../models/employee.dart';

/// Pure GetX controller for the Chat/Messaging module.
///
/// - Reuses [SharedFirestoreStreams.usersSnapshot] (no duplicate `users` listener).
/// - Maintains at most ONE active paginated message stream at a time (cancels
///   previous listener immediately when switching conversations).
/// - Enforces admin/manager access and verified sender UID on all mutations.
/// - Prevents duplicate send/edit/delete submissions.
/// - Guards `markAsRead` so messages are never marked read for the wrong thread.
class ChatController extends GetxController {
  final ChatDataRepository repository;
  final SharedFirestoreStreams? sharedStreams;
  final String Function()? currentUserUidProvider;
  final String Function()? currentUserNameProvider;
  final String Function()? currentUserRoleProvider;
  final bool autoStartStreams;

  static const int pageSize = 50;

  ChatController({
    required this.repository,
    this.sharedStreams,
    this.currentUserUidProvider,
    this.currentUserNameProvider,
    this.currentUserRoleProvider,
    this.autoStartStreams = true,
  });

  static ChatController get to => Get.find<ChatController>();

  final RxBool isLoading = true.obs;
  final RxBool isLoadingMessages = false.obs;
  final RxBool isSending = false.obs;
  final RxBool hasMoreMessages = false.obs;
  final RxnString errorMessage = RxnString();
  final RxnString messagesError = RxnString();

  final RxList<ChatConversationModel> allConversations =
      <ChatConversationModel>[].obs;
  final RxList<Employee> employees = <Employee>[].obs;
  final RxnString selectedConversationId = RxnString();
  final RxString searchQuery = ''.obs;
  final RxString filter = 'all'.obs; // 'all', 'unread'
  final Rxn<ChatMessageModel> editingMessage = Rxn<ChatMessageModel>();

  final RxMap<String, List<ChatMessageModel>> _messagesByConversation =
      <String, List<ChatMessageModel>>{}.obs;
  final Map<String, Map<String, dynamic>> _chatSummaryByUid = {};
  final Set<String> _deletingMessageIds = <String>{};

  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _summarySubscription;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _messagesSubscription;
  final List<Worker> _workers = <Worker>[];
  int _currentMessageLimit = pageSize;
  int _messageStreamToken = 0;

  String get _actorUid {
    if (currentUserUidProvider != null) return currentUserUidProvider!();
    if (Get.isRegistered<AuthService>()) {
      return AuthService.to.currentUser?.id ?? '';
    }
    return '';
  }

  String get _actorName {
    if (currentUserNameProvider != null) return currentUserNameProvider!();
    if (Get.isRegistered<AuthService>()) {
      return AuthService.to.currentUser?.name ?? 'DotShot Admin';
    }
    return 'DotShot Admin';
  }

  String get _actorRole {
    if (currentUserRoleProvider != null) return currentUserRoleProvider!();
    if (Get.isRegistered<AuthService>()) {
      return AuthService.to.currentUser?.role ?? AppConstants.roleEmployee;
    }
    return AppConstants.roleEmployee;
  }

  bool get canAccessChats => ChatDataRepository.canAccessChats(_actorRole);

  int get totalUnreadCount =>
      allConversations.fold<int>(0, (total, conv) => total + conv.unreadCount);

  ChatConversationModel? get selectedConversation {
    final id = selectedConversationId.value;
    if (id == null) return null;
    return allConversations.firstWhereOrNull((c) => c.id == id);
  }

  List<ChatMessageModel> get selectedMessages {
    final id = selectedConversationId.value;
    if (id == null) return const [];
    final list = _messagesByConversation[id] ?? const <ChatMessageModel>[];
    return list.where((m) => !m.deleted).toList();
  }

  List<ChatConversationModel> get filteredConversations {
    final q = searchQuery.value.trim().toLowerCase();
    final f = filter.value;

    final list = allConversations.where((conv) {
      final matchesSearch = q.isEmpty ||
          conv.employeeName.toLowerCase().contains(q) ||
          conv.employeeId.toLowerCase().contains(q) ||
          conv.employeeEmail.toLowerCase().contains(q) ||
          conv.employeeDepartment.toLowerCase().contains(q);

      if (!matchesSearch) return false;
      if (f == 'unread') return conv.unreadCount > 0;
      return true;
    }).toList();

    list.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    return list;
  }

  @override
  void onInit() {
    super.onInit();
    if (autoStartStreams) {
      if (!canAccessChats) {
        errorMessage.value =
            'Only authorized administrators or managers can access employee conversations.';
        isLoading.value = false;
        return;
      }
      _attachSharedWorkers();
      _subscribeSummaries();
    }
  }

  void _attachSharedWorkers() {
    final shared = sharedStreams;
    if (shared == null) {
      isLoading.value = false;
      return;
    }

    shared.start();
    if (shared.usersSnapshot.value != null) {
      _processUsersSnapshot(shared.usersSnapshot.value!);
    }
    _workers.add(
      ever<QuerySnapshot<Map<String, dynamic>>?>(shared.usersSnapshot, (snap) {
        if (snap != null) _processUsersSnapshot(snap);
      }),
    );
  }

  void _subscribeSummaries() {
    if (!repository.hasFirestore) return;
    _summarySubscription?.cancel();
    _summarySubscription = repository.streamChatSummaries().listen(
      (snapshot) {
        _chatSummaryByUid.clear();
        for (final doc in snapshot.docs) {
          _chatSummaryByUid[doc.id] = doc.data();
        }
        _applySummariesToConversations();
      },
      onError: (Object err) {
        LoggerService.error('ChatController', 'Chat summaries stream error', err);
      },
    );
  }

  void _processUsersSnapshot(QuerySnapshot<Map<String, dynamic>> snap) {
    final convList = <ChatConversationModel>[];
    final empList = <Employee>[];

    for (final doc in snap.docs) {
      final data = doc.data();
      final uid = doc.id;
      final role =
          (data['role'] ?? data['userRole'] ?? AppConstants.roleEmployee)
              .toString()
              .toLowerCase()
              .trim();

      if (role == AppConstants.roleAdmin ||
          role == AppConstants.roleManager ||
          role == 'super_admin' ||
          role == 'administrator') {
        continue;
      }

      final empId = (data['empId'] ?? data['employeeId'] ?? uid).toString().trim();
      final name =
          (data['Username'] ?? data['username'] ?? data['name'] ?? 'Employee')
              .toString()
              .trim();

      if (StringUtils.isExcludedEmployee(
        uid: uid,
        employeeId: empId,
        name: name,
      )) {
        continue;
      }

      final email = (data['EmailAddress'] ?? data['email'] ?? '').toString();
      final dept =
          (data['Department'] ?? data['department'] ?? 'General').toString();
      final emp = Employee.fromFirestore(doc);
      empList.add(emp);

      final existing = allConversations.firstWhereOrNull((c) => c.id == uid);
      final summary = _chatSummaryByUid[uid];
      final summaryUpdated = summary != null
          ? FirestoreService.parseDateTime(summary['updatedAt'])
          : null;
      final summaryUnread = _parseUnreadCount(summary);

      convList.add(
        ChatConversationModel(
          id: uid,
          employeeId: empId,
          employeeName: name,
          employeeEmail: email,
          employeeDepartment: dept,
          employeeInitials: StringUtils.generateInitials(name),
          photoUrl: emp.photoUrl,
          isOnline: data['isOnline'] == true,
          lastMessage: existing?.lastMessage ?? _summaryPreviewMessage(uid, summary),
          unreadCount: existing != null && selectedConversationId.value == uid
              ? 0
              : summaryUnread,
          updatedAt: summaryUpdated ??
              existing?.updatedAt ??
              DateTime.fromMillisecondsSinceEpoch(0),
        ),
      );
    }

    empList.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    employees.assignAll(empList);
    allConversations.assignAll(convList);
    errorMessage.value = null;
    isLoading.value = false;
  }

  void _applySummariesToConversations() {
    if (allConversations.isEmpty) return;
    final updated = allConversations.map((conv) {
      final summary = _chatSummaryByUid[conv.id];
      if (summary == null) return conv;
      final updatedAt = FirestoreService.parseDateTime(summary['updatedAt']);
      final unread = selectedConversationId.value == conv.id
          ? 0
          : _parseUnreadCount(summary);
      return conv.copyWith(
        lastMessage:
            conv.lastMessage ?? _summaryPreviewMessage(conv.id, summary),
        unreadCount: unread,
        updatedAt: updatedAt ?? conv.updatedAt,
      );
    }).toList();
    allConversations.assignAll(updated);
  }

  int _parseUnreadCount(Map<String, dynamic>? summary) {
    if (summary == null) return 0;
    final raw = summary['adminUnreadCount'] ?? summary['unreadCount'];
    if (raw is int) return raw < 0 ? 0 : raw;
    if (raw is num) return raw.toInt().clamp(0, 9999);
    return 0;
  }

  ChatMessageModel? _summaryPreviewMessage(
    String conversationId,
    Map<String, dynamic>? summary,
  ) {
    if (summary == null) return null;
    final text = (summary['lastMessage'] ?? '').toString().trim();
    if (text.isEmpty) return null;
    final sender = (summary['lastSenderUid'] ?? summary['lastSender'] ?? '')
        .toString()
        .trim();
    final senderRole = (summary['lastSenderRole'] ??
            (sender == 'admin' ? 'admin' : 'employee'))
        .toString()
        .trim();
    final ts = FirestoreService.parseDateTime(summary['updatedAt']) ??
        DateTime.fromMillisecondsSinceEpoch(0);
    return ChatMessageModel(
      id: 'preview_$conversationId',
      conversationId: conversationId,
      senderId: sender,
      senderName: senderRole == 'admin' ? 'DotShot Admin' : 'Employee',
      senderRole: senderRole,
      isAdmin: senderRole == 'admin' ||
          senderRole == 'manager' ||
          sender == 'admin',
      message: text,
      timestamp: ts,
    );
  }

  void setSearchQuery(String query) => searchQuery.value = query;
  void setFilter(String value) => filter.value = value;

  void startEditing(ChatMessageModel message) {
    if (message.deleted ||
        !message.isFromAdmin ||
        message.attachmentName != null) {
      return;
    }
    editingMessage.value = message;
  }

  void cancelEditing() {
    editingMessage.value = null;
  }

  /// Selects a conversation, cancels any previous message listener, subscribes
  /// to the new bounded message stream, and marks only that thread as read.
  void selectConversation(String? conversationId) {
    if (conversationId == null || conversationId.trim().isEmpty) return;
    final cleanId = conversationId.trim();
    if (!canAccessChats) return;

    final changed = selectedConversationId.value != cleanId;
    selectedConversationId.value = cleanId;
    if (changed) {
      editingMessage.value = null;
      _currentMessageLimit = pageSize;
      hasMoreMessages.value = false;
      messagesError.value = null;
      _subscribeMessages(cleanId, limit: _currentMessageLimit);
    }
    unawaited(markAsRead(cleanId));
  }

  void startConversationWithEmployee(Employee emp) {
    if (!canAccessChats) return;
    final targetId = emp.uid.trim().isNotEmpty ? emp.uid.trim() : emp.id.trim();
    if (targetId.isEmpty) return;

    final exists = allConversations.any((c) => c.id == targetId);
    if (!exists) {
      allConversations.insert(
        0,
        ChatConversationModel(
          id: targetId,
          employeeId: emp.id,
          employeeName: emp.name,
          employeeEmail: emp.email,
          employeeDepartment: emp.department,
          employeeInitials: emp.initials,
          photoUrl: emp.photoUrl,
          unreadCount: 0,
          isOnline: false,
          updatedAt: DateTime.now(),
        ),
      );
    }
    selectConversation(targetId);
  }

  void loadOlderMessages() {
    final convId = selectedConversationId.value;
    if (convId == null || !hasMoreMessages.value || isLoadingMessages.value) {
      return;
    }
    _currentMessageLimit += pageSize;
    _subscribeMessages(convId, limit: _currentMessageLimit);
  }

  Future<void> refreshConversations() async {
    errorMessage.value = null;
    messagesError.value = null;
    if (!canAccessChats) {
      errorMessage.value =
          'Only authorized administrators or managers can access employee conversations.';
      return;
    }
    final shared = sharedStreams;
    if (shared != null && !shared.isActive.value) {
      shared.start();
    }
    if (repository.hasFirestore) {
      _subscribeSummaries();
      final activeId = selectedConversationId.value;
      if (activeId != null) {
        _subscribeMessages(activeId, limit: _currentMessageLimit);
      }
    }
  }

  void _subscribeMessages(String conversationId, {required int limit}) {
    _messagesSubscription?.cancel();
    final token = ++_messageStreamToken;

    if (!repository.hasFirestore) {
      isLoadingMessages.value = false;
      hasMoreMessages.value = false;
      return;
    }

    isLoadingMessages.value = true;
    messagesError.value = null;

    _messagesSubscription =
        repository.streamMessages(conversationId, limit: limit).listen(
      (snapshot) {
        // Ignore stale snapshot emissions after switching threads.
        if (token != _messageStreamToken ||
            selectedConversationId.value != conversationId) {
          return;
        }

        final msgs = snapshot.docs
            .map((doc) => ChatMessageModel.fromFirestore(doc, conversationId))
            .toList()
            .reversed
            .toList();

        _messagesByConversation[conversationId] = msgs;
        _messagesByConversation.refresh();
        hasMoreMessages.value = snapshot.docs.length >= limit;
        isLoadingMessages.value = false;
        messagesError.value = null;

        _updateConversationPreview(conversationId, msgs);
        unawaited(markAsRead(conversationId));
      },
      onError: (Object err) {
        if (token != _messageStreamToken) return;
        LoggerService.error('ChatController', 'Messages stream error', err);
        messagesError.value = 'Failed to load messages. Please try again.';
        isLoadingMessages.value = false;
      },
    );
  }

  void _updateConversationPreview(
    String conversationId,
    List<ChatMessageModel> msgs,
  ) {
    ChatMessageModel? lastVisible;
    for (final m in msgs.reversed) {
      if (!m.deleted) {
        lastVisible = m;
        break;
      }
    }

    final idx = allConversations.indexWhere((c) => c.id == conversationId);
    if (idx == -1) return;

    final unreadCount = selectedConversationId.value == conversationId
        ? 0
        : msgs
            .where(
              (m) =>
                  !m.deleted &&
                  !m.isFromAdmin &&
                  m.status != ChatMessageStatus.read,
            )
            .length;

    allConversations[idx] = allConversations[idx].copyWith(
      lastMessage: lastVisible,
      clearLastMessage: lastVisible == null,
      unreadCount: unreadCount,
      updatedAt: lastVisible?.timestamp ?? allConversations[idx].updatedAt,
    );
  }

  Future<({bool ok, String message})> sendMessage(
    String text, {
    String? attachmentName,
    String? attachmentType,
    String? attachmentUrl,
  }) async {
    final convId = selectedConversationId.value;
    if (convId == null || convId.trim().isEmpty) {
      return (ok: false, message: 'Please select a conversation first.');
    }
    if (isSending.value) {
      return (ok: false, message: 'A message is already being sent.');
    }
    if (!canAccessChats) {
      return (
        ok: false,
        message: 'Only authorized administrators or managers can send messages.',
      );
    }

    final editing = editingMessage.value;
    if (editing != null && editing.conversationId == convId) {
      return editMessage(editing, text);
    }

    isSending.value = true;
    try {
      final sent = await repository.sendMessage(
        conversationId: convId,
        text: text,
        actorUid: _actorUid,
        actorName: _actorName,
        actorRole: _actorRole,
        attachmentName: attachmentName,
        attachmentType: attachmentType,
        attachmentUrl: attachmentUrl,
      );

      if (!repository.hasFirestore) {
        final current =
            List<ChatMessageModel>.from(_messagesByConversation[convId] ?? []);
        current.add(sent);
        _messagesByConversation[convId] = current;
        _messagesByConversation.refresh();
        _updateConversationPreview(convId, current);
      }

      return (ok: true, message: 'Message sent.');
    } on AppException catch (e) {
      return (ok: false, message: e.message);
    } catch (e) {
      return (ok: false, message: 'Failed to send message: $e');
    } finally {
      isSending.value = false;
    }
  }

  Future<({bool ok, String message})> uploadAndSendAttachment({
    required String fileName,
    required Uint8List bytes,
    required String contentType,
    required String attachmentType,
    String caption = '',
  }) async {
    final convId = selectedConversationId.value;
    if (convId == null || convId.trim().isEmpty) {
      return (ok: false, message: 'Please select a conversation first.');
    }
    if (isSending.value) {
      return (ok: false, message: 'Upload already in progress.');
    }
    try {
      final url = await repository.uploadAttachment(
        employeeUid: convId,
        fileName: fileName,
        bytes: bytes,
        contentType: contentType,
        actorRole: _actorRole,
      );
      return await sendMessage(
        caption,
        attachmentName: fileName,
        attachmentType: attachmentType,
        attachmentUrl: url,
      );
    } on AppException catch (e) {
      return (ok: false, message: e.message);
    } catch (e) {
      return (ok: false, message: 'Attachment upload failed: $e');
    }
  }

  Future<({bool ok, String message})> editMessage(
    ChatMessageModel message,
    String newText,
  ) async {
    final convId = selectedConversationId.value;
    if (convId == null || message.conversationId != convId) {
      return (ok: false, message: 'Message does not belong to this thread.');
    }
    if (isSending.value) {
      return (ok: false, message: 'An update is already in progress.');
    }

    isSending.value = true;
    try {
      await repository.editMessage(
        conversationId: convId,
        message: message,
        newText: newText,
        actorUid: _actorUid,
        actorRole: _actorRole,
      );

      if (!repository.hasFirestore) {
        final current =
            List<ChatMessageModel>.from(_messagesByConversation[convId] ?? []);
        final idx = current.indexWhere((m) => m.id == message.id);
        if (idx >= 0) {
          current[idx] = current[idx].copyWith(
            message: newText.trim(),
            edited: true,
            editedAt: DateTime.now(),
          );
          _messagesByConversation[convId] = current;
          _messagesByConversation.refresh();
          _updateConversationPreview(convId, current);
        }
      }

      editingMessage.value = null;
      return (ok: true, message: 'Message updated.');
    } on AppException catch (e) {
      return (ok: false, message: e.message);
    } catch (e) {
      return (ok: false, message: 'Could not update message: $e');
    } finally {
      isSending.value = false;
    }
  }

  Future<({bool ok, String message})> deleteMessage(
    ChatMessageModel message,
  ) async {
    final convId = selectedConversationId.value;
    if (convId == null || message.conversationId != convId) {
      return (ok: false, message: 'Message does not belong to this thread.');
    }

    final lockKey = '$convId/${message.id}';
    if (!_deletingMessageIds.add(lockKey)) {
      return (ok: false, message: 'Message deletion already in progress.');
    }

    try {
      await repository.deleteMessage(
        conversationId: convId,
        message: message,
        actorUid: _actorUid,
        actorRole: _actorRole,
      );

      if (!repository.hasFirestore) {
        final current =
            List<ChatMessageModel>.from(_messagesByConversation[convId] ?? []);
        final idx = current.indexWhere((m) => m.id == message.id);
        if (idx >= 0) {
          current[idx] = current[idx].copyWith(
            deleted: true,
            deletedAt: DateTime.now(),
          );
          _messagesByConversation[convId] = current;
          _messagesByConversation.refresh();
          _updateConversationPreview(convId, current);
        }
      }

      if (editingMessage.value?.id == message.id) {
        editingMessage.value = null;
      }
      return (ok: true, message: 'Message deleted.');
    } on AppException catch (e) {
      return (ok: false, message: e.message);
    } catch (e) {
      return (ok: false, message: 'Could not delete message: $e');
    } finally {
      _deletingMessageIds.remove(lockKey);
    }
  }

  /// Marks unread messages as read ONLY if [conversationId] matches the active thread.
  Future<void> markAsRead(String conversationId) async {
    if (!canAccessChats) return;
    if (selectedConversationId.value != conversationId) return;

    final msgs = _messagesByConversation[conversationId] ?? const [];
    final unread = msgs
        .where(
          (m) =>
              m.conversationId == conversationId &&
              !m.deleted &&
              !m.isFromAdmin &&
              m.status != ChatMessageStatus.read,
        )
        .toList();

    if (unread.isEmpty) {
      final idx = allConversations.indexWhere((c) => c.id == conversationId);
      if (idx != -1 && allConversations[idx].unreadCount != 0) {
        allConversations[idx] = allConversations[idx].copyWith(unreadCount: 0);
      }
      return;
    }

    try {
      await repository.markMessagesRead(
        conversationId: conversationId,
        unreadMessages: unread,
        actorRole: _actorRole,
      );

      // Re-verify conversation did not switch mid-flight.
      if (selectedConversationId.value != conversationId) return;

      final current =
          List<ChatMessageModel>.from(_messagesByConversation[conversationId] ?? []);
      for (int i = 0; i < current.length; i++) {
        if (!current[i].isFromAdmin &&
            current[i].status != ChatMessageStatus.read) {
          current[i] = current[i].copyWith(status: ChatMessageStatus.read);
        }
      }
      _messagesByConversation[conversationId] = current;
      _messagesByConversation.refresh();

      final idx = allConversations.indexWhere((c) => c.id == conversationId);
      if (idx != -1) {
        allConversations[idx] = allConversations[idx].copyWith(unreadCount: 0);
      }
    } catch (e) {
      LoggerService.error('ChatController', 'Failed to mark messages read', e);
    }
  }

  void seedForTesting({
    List<ChatConversationModel>? conversations,
    List<Employee>? employeeList,
    Map<String, List<ChatMessageModel>>? messagesByConversation,
    String? selectedId,
    bool loading = false,
    String? error,
  }) {
    if (conversations != null) allConversations.assignAll(conversations);
    if (employeeList != null) employees.assignAll(employeeList);
    if (messagesByConversation != null) {
      _messagesByConversation.assignAll(messagesByConversation);
    }
    if (selectedId != null) selectedConversationId.value = selectedId;
    isLoading.value = loading;
    errorMessage.value = error;
  }

  @override
  void onClose() {
    _summarySubscription?.cancel();
    _messagesSubscription?.cancel();
    for (final w in _workers) {
      w.dispose();
    }
    _workers.clear();
    super.onClose();
  }
}
