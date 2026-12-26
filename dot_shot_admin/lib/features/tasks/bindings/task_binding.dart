import 'package:get/get.dart';
import '../../../data/providers/shared_firestore_streams.dart';
import '../../../data/repositories/task_data_repository.dart';
import '../controllers/task_controller.dart';

/// Dependency binding for the Tasks module.
class TaskBinding extends Bindings {
  final TaskDataRepository? repositoryOverride;
  final TaskController? controllerOverride;

  TaskBinding({
    this.repositoryOverride,
    this.controllerOverride,
  });

  @override
  void dependencies() {
    final shared = Get.isRegistered<SharedFirestoreStreams>()
        ? SharedFirestoreStreams.to
        : null;

    if (!Get.isRegistered<TaskDataRepository>()) {
      Get.lazyPut<TaskDataRepository>(
        () => repositoryOverride ?? TaskDataRepository(),
        fenix: false,
      );
    }

    if (!Get.isRegistered<TaskController>()) {
      Get.put<TaskController>(
        controllerOverride ??
            TaskController(
              repository: Get.find<TaskDataRepository>(),
              sharedStreams: shared,
            ),
        permanent: false,
      );
    }
  }

  static void dispose() {
    if (Get.isRegistered<TaskController>()) {
      Get.delete<TaskController>(force: true);
    }
    if (Get.isRegistered<TaskDataRepository>()) {
      Get.delete<TaskDataRepository>(force: true);
    }
  }
}
