import 'package:get/get.dart';
import '../../../data/providers/shared_firestore_streams.dart';
import '../../../data/repositories/leave_data_repository.dart';
import '../controllers/leave_controller.dart';

/// Dependency binding for the Leave Requests module.
class LeaveBinding extends Bindings {
  final LeaveDataRepository? repositoryOverride;
  final LeaveController? controllerOverride;

  LeaveBinding({
    this.repositoryOverride,
    this.controllerOverride,
  });

  @override
  void dependencies() {
    final shared = Get.isRegistered<SharedFirestoreStreams>()
        ? SharedFirestoreStreams.to
        : null;

    if (!Get.isRegistered<LeaveDataRepository>()) {
      Get.lazyPut<LeaveDataRepository>(
        () => repositoryOverride ?? LeaveDataRepository(sharedStreams: shared),
        fenix: false,
      );
    }

    if (!Get.isRegistered<LeaveController>()) {
      Get.put<LeaveController>(
        controllerOverride ??
            LeaveController(
              repository: Get.find<LeaveDataRepository>(),
              sharedStreams: shared,
            ),
        permanent: false,
      );
    }
  }

  static void dispose() {
    if (Get.isRegistered<LeaveController>()) {
      Get.delete<LeaveController>(force: true);
    }
    if (Get.isRegistered<LeaveDataRepository>()) {
      Get.delete<LeaveDataRepository>(force: true);
    }
  }
}
