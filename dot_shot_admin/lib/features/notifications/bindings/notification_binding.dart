import 'package:get/get.dart';
import '../../../data/providers/shared_firestore_streams.dart';
import '../../../data/repositories/notification_data_repository.dart';
import '../controllers/notification_controller.dart';

/// Dependency binding for the Notifications module.
class NotificationBinding extends Bindings {
  final NotificationDataRepository? repositoryOverride;
  final NotificationController? controllerOverride;

  NotificationBinding({
    this.repositoryOverride,
    this.controllerOverride,
  });

  @override
  void dependencies() {
    final shared = Get.isRegistered<SharedFirestoreStreams>()
        ? SharedFirestoreStreams.to
        : null;

    if (!Get.isRegistered<NotificationDataRepository>()) {
      Get.lazyPut<NotificationDataRepository>(
        () => repositoryOverride ?? NotificationDataRepository(),
        fenix: false,
      );
    }

    if (!Get.isRegistered<NotificationController>()) {
      Get.put<NotificationController>(
        controllerOverride ??
            NotificationController(
              repository: Get.find<NotificationDataRepository>(),
              sharedStreams: shared,
            ),
        permanent: false,
      );
    }
  }

  static void dispose() {
    if (Get.isRegistered<NotificationController>()) {
      Get.delete<NotificationController>(force: true);
    }
    if (Get.isRegistered<NotificationDataRepository>()) {
      Get.delete<NotificationDataRepository>(force: true);
    }
  }
}
