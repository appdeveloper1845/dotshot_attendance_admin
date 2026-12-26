import 'dart:async';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:dot_shot_admin/core/exceptions/app_exception.dart';
import 'package:dot_shot_admin/data/repositories/chat_data_repository.dart';
import 'package:dot_shot_admin/features/chat/bindings/chat_binding.dart';
import 'package:dot_shot_admin/features/chat/controllers/chat_controller.dart';
import 'package:dot_shot_admin/features/chat/screens/chat_screen.dart';
import 'package:dot_shot_admin/features/shell/controllers/shell_controller.dart';
import 'package:dot_shot_admin/models/app_notification.dart';
import 'package:dot_shot_admin/models/chat_conversation_model.dart';
import 'package:dot_shot_admin/models/chat_message_model.dart';
import 'package:dot_shot_admin/widgets/chat/chat_input.dart';

class _FakeChatDataRepository extends ChatDataRepository {
  final List<ChatMessageModel> sent = [];
  final List<({String convId, List<String> msgIds})> markedRead = [];
  Completer<void>? gate;
  bool shouldFailSend = false;
  bool denyStorageUpload = false;

  @override
  bool get hasFirestore => false;

  @override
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
    if (!ChatDataRepository.canAccessChats(actorRole)) {
      throw AppException.permissionDenied('Unauthorized');
    }
    if (actorUid.trim().isEmpty) {
      throw AppException.unauthenticated('Missing sender UID');
    }
    if (shouldFailSend) {
      throw AppException.network('Send failed');
    }
    if (gate != null) await gate!.future;

    final msg = ChatMessageModel(
      id: 'm_${sent.length + 1}',
      conversationId: conversationId,
      senderId: actorUid,
      senderUid: actorUid,
      senderName: actorName,
      senderRole: actorRole,
      isAdmin: true,
      message: text.trim(),
      timestamp: DateTime(2026, 12, 25, 10, 30),
      status: ChatMessageStatus.sent,
    );
    sent.add(msg);
    return msg;
  }

  @override
  Future<String> uploadAttachment({
    required String employeeUid,
    required String fileName,
    required Uint8List bytes,
    required String contentType,
    required String actorRole,
  }) async {
    final err = ChatDataRepository.validateAttachment(
      fileName: fileName,
      bytes: bytes,
      contentType: contentType,
    );
    if (err != null) throw AppException.validation(err);
    if (denyStorageUpload) {
      throw AppException.permissionDenied(
        'Chat attachment uploads are blocked by Firebase Storage security rules.',
      );
    }
    return 'https://example.invalid/uploaded/$fileName';
  }

  @override
  Future<void> markMessagesRead({
    required String conversationId,
    required List<ChatMessageModel> unreadMessages,
    required String actorRole,
  }) async {
    markedRead.add((
      convId: conversationId,
      msgIds: unreadMessages.map((m) => m.id).toList(),
    ));
  }
}

ChatConversationModel _conv({
  required String id,
  required String name,
  int unread = 0,
}) =>
    ChatConversationModel(
      id: id,
      employeeId: 'DD_$id',
      employeeName: name,
      employeeEmail: '$id@dotshot.in',
      employeeDepartment: 'Engineering',
      employeeInitials: name.substring(0, 2).toUpperCase(),
      unreadCount: unread,
      updatedAt: DateTime(2026, 12, 25, 10, 0),
    );

ChatMessageModel _msg({
  required String id,
  required String convId,
  required String senderId,
  required String text,
  String senderRole = 'employee',
  bool isAdmin = false,
  ChatMessageStatus status = ChatMessageStatus.sent,
}) =>
    ChatMessageModel(
      id: id,
      conversationId: convId,
      senderId: senderId,
      senderName: isAdmin ? 'Admin' : 'Employee',
      senderRole: senderRole,
      isAdmin: isAdmin,
      message: text,
      timestamp: DateTime(2026, 12, 25, 9, 0),
      status: status,
    );

void main() {
  setUp(Get.reset);
  tearDown(Get.reset);

  group('ChatBinding & Lifecycle', () {
    test('registers and disposes cleanly', () {
      final repo = _FakeChatDataRepository();
      final ctrl = ChatController(repository: repo, autoStartStreams: false);
      ChatBinding(repositoryOverride: repo, controllerOverride: ctrl)
          .dependencies();

      expect(Get.isRegistered<ChatDataRepository>(), isTrue);
      expect(Get.isRegistered<ChatController>(), isTrue);

      ChatBinding.dispose();

      expect(Get.isRegistered<ChatController>(), isFalse);
      expect(Get.isRegistered<ChatDataRepository>(), isFalse);
    });
  });

  group('Chat Security, Sender Validation & Spoof Prevention', () {
    test('isFromAdmin does NOT trust arbitrary senderId containing "admin"', () {
      final spoofed = _msg(
        id: 'm1',
        convId: 'u1',
        senderId: 'bad_admin_impersonator',
        senderRole: 'employee',
        isAdmin: false,
        text: 'Fake admin message',
      );
      expect(spoofed.isFromAdmin, isFalse);

      final legitimate = _msg(
        id: 'm2',
        convId: 'u1',
        senderId: 'real_uid_123',
        senderRole: 'manager',
        isAdmin: true,
        text: 'Legit manager message',
      );
      expect(legitimate.isFromAdmin, isTrue);
    });

    test('blocks employee role from accessing or sending messages', () async {
      final repo = _FakeChatDataRepository();
      final ctrl = ChatController(
        repository: repo,
        autoStartStreams: false,
        currentUserUidProvider: () => 'emp-1',
        currentUserNameProvider: () => 'Worker',
        currentUserRoleProvider: () => 'employee',
      );
      ctrl.onInit();
      ctrl.seedForTesting(
        conversations: [_conv(id: 'u1', name: 'Aarav')],
        selectedId: 'u1',
      );

      expect(ctrl.canAccessChats, isFalse);
      final res = await ctrl.sendMessage('Hello');
      expect(res.ok, isFalse);
      expect(repo.sent, isEmpty);
    });

    test('rejects send when verified actorUid is empty', () async {
      final repo = _FakeChatDataRepository();
      final ctrl = ChatController(
        repository: repo,
        autoStartStreams: false,
        currentUserUidProvider: () => '',
        currentUserNameProvider: () => 'Admin',
        currentUserRoleProvider: () => 'admin',
      );
      ctrl.onInit();
      ctrl.seedForTesting(
        conversations: [_conv(id: 'u1', name: 'Aarav')],
        selectedId: 'u1',
      );

      final res = await ctrl.sendMessage('Hello');
      expect(res.ok, isFalse);
      expect(repo.sent, isEmpty);
    });
  });

  group('Messaging, Duplicate Guard, Read Receipts & Deep Links', () {
    test('sends with verified actorUid, blocks concurrent duplicate, rolls back on error',
        () async {
      final repo = _FakeChatDataRepository()..gate = Completer<void>();
      final ctrl = ChatController(
        repository: repo,
        autoStartStreams: false,
        currentUserUidProvider: () => 'adm-uid-42',
        currentUserNameProvider: () => 'Virendra',
        currentUserRoleProvider: () => 'admin',
      );
      ctrl.onInit();
      ctrl.seedForTesting(
        conversations: [_conv(id: 'u1', name: 'Aarav')],
        selectedId: 'u1',
      );

      final firstFuture = ctrl.sendMessage('Hello team');
      final dupRes = await ctrl.sendMessage('Duplicate tap');
      expect(dupRes.ok, isFalse);

      repo.gate!.complete();
      final firstRes = await firstFuture;
      expect(firstRes.ok, isTrue);
      expect(repo.sent.single.senderUid, 'adm-uid-42');
      expect(repo.sent.single.senderId, 'adm-uid-42');
      expect(ctrl.selectedMessages.length, 1);

      // Failure leaves NO ghost message in selectedMessages
      repo.shouldFailSend = true;
      final failRes = await ctrl.sendMessage('Should fail');
      expect(failRes.ok, isFalse);
      expect(ctrl.selectedMessages.length, 1);
    });

    test('markAsRead never marks messages read for a non-selected conversation',
        () async {
      final repo = _FakeChatDataRepository();
      final ctrl = ChatController(
        repository: repo,
        autoStartStreams: false,
        currentUserUidProvider: () => 'adm-1',
        currentUserNameProvider: () => 'Admin',
        currentUserRoleProvider: () => 'admin',
      );
      ctrl.onInit();
      ctrl.seedForTesting(
        conversations: [
          _conv(id: 'u1', name: 'Aarav', unread: 1),
          _conv(id: 'u2', name: 'Meera', unread: 1),
        ],
        messagesByConversation: {
          'u1': [_msg(id: 'm1', convId: 'u1', senderId: 'u1', text: 'Hi')],
          'u2': [_msg(id: 'm2', convId: 'u2', senderId: 'u2', text: 'Hey')],
        },
        selectedId: 'u1',
      );

      // Attempting to mark u2 while u1 is active MUST be ignored!
      await ctrl.markAsRead('u2');
      expect(repo.markedRead, isEmpty);
      expect(ctrl.allConversations.firstWhere((c) => c.id == 'u2').unreadCount, 1);

      // Marking active u1 succeeds and leaves u2 unread!
      await ctrl.markAsRead('u1');
      expect(repo.markedRead.single.convId, 'u1');
      expect(repo.markedRead.single.msgIds, ['m1']);
      expect(ctrl.allConversations.firstWhere((c) => c.id == 'u1').unreadCount, 0);
      expect(ctrl.allConversations.firstWhere((c) => c.id == 'u2').unreadCount, 1);
      expect(ctrl.totalUnreadCount, 1);
    });

    test('switching conversation clears editing state and marks new thread read',
        () async {
      final repo = _FakeChatDataRepository();
      final ctrl = ChatController(
        repository: repo,
        autoStartStreams: false,
        currentUserUidProvider: () => 'adm-1',
        currentUserNameProvider: () => 'Admin',
        currentUserRoleProvider: () => 'admin',
      );
      ctrl.onInit();
      final adminMsg = _msg(
        id: 'a1',
        convId: 'u1',
        senderId: 'adm-1',
        senderRole: 'admin',
        isAdmin: true,
        text: 'Edit me',
      );
      ctrl.seedForTesting(
        conversations: [
          _conv(id: 'u1', name: 'Aarav'),
          _conv(id: 'u2', name: 'Meera', unread: 1),
        ],
        messagesByConversation: {
          'u1': [adminMsg],
          'u2': [_msg(id: 'm2', convId: 'u2', senderId: 'u2', text: 'New msg')],
        },
        selectedId: 'u1',
      );

      ctrl.startEditing(adminMsg);
      expect(ctrl.editingMessage.value, isNotNull);

      ctrl.selectConversation('u2');
      await Future<void>.delayed(Duration.zero);
      expect(ctrl.editingMessage.value, isNull);
      expect(ctrl.selectedConversationId.value, 'u2');
      expect(repo.markedRead.last.convId, 'u2');
    });

    test('ShellController notification deep link selects target chat conversation',
        () {
      final chatRepo = _FakeChatDataRepository();
      final chatCtrl = ChatController(
        repository: chatRepo,
        autoStartStreams: false,
        currentUserUidProvider: () => 'adm-1',
        currentUserNameProvider: () => 'Admin',
        currentUserRoleProvider: () => 'admin',
      );
      Get.put<ChatController>(chatCtrl);

      final toastStream = StreamController<AppNotification>.broadcast();
      String? openedRoute;
      final shell = ShellController(
        toastStream: toastStream.stream,
        onOpenModalRoute: (r) => openedRoute = r,
      );
      shell.onInit();

      shell.routeNotification('chat', {'conversationId': 'u2'});
      expect(chatCtrl.selectedConversationId.value, 'u2');
      expect(openedRoute, '/admin/chat');

      shell.onClose();
      toastStream.close();
    });
  });

  group('Attachment Validation & Storage Rule Honesty', () {
    test('validates size, emptiness, and MIME type strictly', () {
      expect(
        ChatDataRepository.validateAttachment(
          fileName: '',
          bytes: Uint8List.fromList([1]),
          contentType: 'image/png',
        ),
        isNotNull,
      );
      expect(
        ChatDataRepository.validateAttachment(
          fileName: 'empty.png',
          bytes: Uint8List(0),
          contentType: 'image/png',
        ),
        isNotNull,
      );
      expect(
        ChatDataRepository.validateAttachment(
          fileName: 'huge.pdf',
          bytes: Uint8List(ChatDataRepository.maxAttachmentBytes + 1),
          contentType: 'application/pdf',
        ),
        contains('5 MB'),
      );
      expect(
        ChatDataRepository.validateAttachment(
          fileName: 'script.exe',
          bytes: Uint8List.fromList([1, 2]),
          contentType: 'application/x-msdownload',
        ),
        contains('Unsupported file type'),
      );
      expect(
        ChatDataRepository.validateAttachment(
          fileName: 'photo.jpg',
          bytes: Uint8List.fromList([1, 2, 3]),
          contentType: 'image/jpeg',
        ),
        isNull,
      );
    });

    test('surfaces honest error when Storage rules deny chat_attachments upload',
        () async {
      final repo = _FakeChatDataRepository()..denyStorageUpload = true;
      final ctrl = ChatController(
        repository: repo,
        autoStartStreams: false,
        currentUserUidProvider: () => 'adm-1',
        currentUserNameProvider: () => 'Admin',
        currentUserRoleProvider: () => 'admin',
      );
      ctrl.onInit();
      ctrl.seedForTesting(
        conversations: [_conv(id: 'u1', name: 'Aarav')],
        selectedId: 'u1',
      );

      final res = await ctrl.uploadAndSendAttachment(
        fileName: 'doc.pdf',
        bytes: Uint8List.fromList([1, 2, 3]),
        contentType: 'application/pdf',
        attachmentType: 'document',
      );
      expect(res.ok, isFalse);
      expect(res.message, contains('Storage security rules'));
      expect(repo.sent, isEmpty);
    });
  });

  group('ChatInput & Responsive ChatScreen UI', () {
    testWidgets('ChatInput shows honest Storage restriction notice (no fake files)',
        (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData.dark(),
          home: Scaffold(
            body: ChatInput(
              onSendMessage: (_) async => (ok: true, message: 'ok'),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byIcon(Icons.attach_file_rounded));
      await tester.pumpAndSettle();

      expect(find.text('Attachments Restricted'), findsOneWidget);
      expect(find.text('attendance_guidelines.pdf'), findsNothing);
      expect(find.text('punch_in_geofence_map.png'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    for (final width in [390.0, 800.0, 1920.0]) {
      testWidgets('ChatScreen renders cleanly at ${width.toInt()}px',
          (tester) async {
        tester.view.physicalSize = Size(width, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final ctrl = ChatController(
          repository: _FakeChatDataRepository(),
          autoStartStreams: false,
          currentUserUidProvider: () => 'adm-1',
          currentUserNameProvider: () => 'Admin',
          currentUserRoleProvider: () => 'admin',
        );
        ctrl.onInit();
        ctrl.seedForTesting(
          conversations: [
            _conv(id: 'u1', name: 'Aarav Sharma', unread: 2),
          ],
          messagesByConversation: {
            'u1': [
              _msg(
                id: 'm1',
                convId: 'u1',
                senderId: 'u1',
                text: 'Good morning, I have checked in.',
              ),
            ],
          },
          selectedId: 'u1',
        );

        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeData.dark(),
            home: Scaffold(body: ChatScreen(controller: ctrl)),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Aarav Sharma'), findsWidgets);
        expect(tester.takeException(), isNull);
      });
    }
  });
}
