import 'package:get/get.dart';
import '../../../data/providers/shared_firestore_streams.dart';
import '../../../data/repositories/eod_data_repository.dart';
import '../controllers/eod_report_controller.dart';

/// Dependency binding for the EOD Reports module.
class EodReportBinding extends Bindings {
  final EodDataRepository? repositoryOverride;
  final EodReportController? controllerOverride;

  EodReportBinding({
    this.repositoryOverride,
    this.controllerOverride,
  });

  @override
  void dependencies() {
    final shared = Get.isRegistered<SharedFirestoreStreams>()
        ? SharedFirestoreStreams.to
        : null;

    if (!Get.isRegistered<EodDataRepository>()) {
      Get.lazyPut<EodDataRepository>(
        () => repositoryOverride ?? EodDataRepository(),
        fenix: false,
      );
    }

    if (!Get.isRegistered<EodReportController>()) {
      Get.put<EodReportController>(
        controllerOverride ??
            EodReportController(
              repository: Get.find<EodDataRepository>(),
              sharedStreams: shared,
            ),
        permanent: false,
      );
    }
  }

  static void dispose() {
    if (Get.isRegistered<EodReportController>()) {
      Get.delete<EodReportController>(force: true);
    }
    if (Get.isRegistered<EodDataRepository>()) {
      Get.delete<EodDataRepository>(force: true);
    }
  }
}
