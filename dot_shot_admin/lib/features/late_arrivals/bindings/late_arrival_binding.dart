import 'package:get/get.dart';
import '../../../data/providers/shared_firestore_streams.dart';
import '../../../data/repositories/late_arrival_data_repository.dart';
import '../controllers/late_arrival_controller.dart';

/// Dependency binding for the Late Arrival Messages module.
class LateArrivalBinding extends Bindings {
  final LateArrivalDataRepository? repositoryOverride;
  final LateArrivalController? controllerOverride;

  LateArrivalBinding({
    this.repositoryOverride,
    this.controllerOverride,
  });

  @override
  void dependencies() {
    final shared = Get.isRegistered<SharedFirestoreStreams>()
        ? SharedFirestoreStreams.to
        : null;

    if (!Get.isRegistered<LateArrivalDataRepository>()) {
      Get.lazyPut<LateArrivalDataRepository>(
        () =>
            repositoryOverride ??
            LateArrivalDataRepository(sharedStreams: shared),
        fenix: false,
      );
    }

    if (!Get.isRegistered<LateArrivalController>()) {
      Get.put<LateArrivalController>(
        controllerOverride ??
            LateArrivalController(
              repository: Get.find<LateArrivalDataRepository>(),
              sharedStreams: shared,
            ),
        permanent: false,
      );
    }
  }

  static void dispose() {
    if (Get.isRegistered<LateArrivalController>()) {
      Get.delete<LateArrivalController>(force: true);
    }
    if (Get.isRegistered<LateArrivalDataRepository>()) {
      Get.delete<LateArrivalDataRepository>(force: true);
    }
  }
}
