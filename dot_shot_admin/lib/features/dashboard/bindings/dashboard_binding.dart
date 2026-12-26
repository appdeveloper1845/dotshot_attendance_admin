import 'package:get/get.dart';
import '../../../data/providers/shared_firestore_streams.dart';
import '../../../data/repositories/dashboard_repository.dart';
import '../controllers/dashboard_controller.dart';

/// Dependency binding for the Dashboard module.
class DashboardBinding extends Bindings {
  final DashboardRepository? repositoryOverride;
  final DashboardController? controllerOverride;

  DashboardBinding({
    this.repositoryOverride,
    this.controllerOverride,
  });

  @override
  void dependencies() {
    final shared = Get.isRegistered<SharedFirestoreStreams>()
        ? SharedFirestoreStreams.to
        : null;

    if (!Get.isRegistered<DashboardRepository>()) {
      Get.lazyPut<DashboardRepository>(
        () => repositoryOverride ?? DashboardRepository(sharedStreams: shared),
        fenix: false,
      );
    }

    if (!Get.isRegistered<DashboardController>()) {
      Get.put<DashboardController>(
        controllerOverride ??
            DashboardController(
              repository: Get.find<DashboardRepository>(),
              sharedStreams: shared,
            ),
        permanent: false,
      );
    }
  }

  static void dispose() {
    if (Get.isRegistered<DashboardController>()) {
      Get.delete<DashboardController>(force: true);
    }
    if (Get.isRegistered<DashboardRepository>()) {
      Get.delete<DashboardRepository>(force: true);
    }
  }
}
