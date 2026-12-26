import 'package:get/get.dart';
import '../../../data/providers/shared_firestore_streams.dart';
import '../../../data/repositories/chat_data_repository.dart';
import '../controllers/chat_controller.dart';

/// Dependency binding for the Chat/Messaging module.
class ChatBinding extends Bindings {
  final ChatDataRepository? repositoryOverride;
  final ChatController? controllerOverride;

  ChatBinding({
    this.repositoryOverride,
    this.controllerOverride,
  });

  @override
  void dependencies() {
    final shared = Get.isRegistered<SharedFirestoreStreams>()
        ? SharedFirestoreStreams.to
        : null;

    if (!Get.isRegistered<ChatDataRepository>()) {
      Get.lazyPut<ChatDataRepository>(
        () => repositoryOverride ?? ChatDataRepository(),
        fenix: false,
      );
    }

    if (!Get.isRegistered<ChatController>()) {
      Get.put<ChatController>(
        controllerOverride ??
            ChatController(
              repository: Get.find<ChatDataRepository>(),
              sharedStreams: shared,
            ),
        permanent: false,
      );
    }
  }

  static void dispose() {
    if (Get.isRegistered<ChatController>()) {
      Get.delete<ChatController>(force: true);
    }
    if (Get.isRegistered<ChatDataRepository>()) {
      Get.delete<ChatDataRepository>(force: true);
    }
  }
}
