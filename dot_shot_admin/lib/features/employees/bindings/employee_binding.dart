import 'package:get/get.dart';
import '../../../data/providers/shared_firestore_streams.dart';
import '../../../data/repositories/employee_data_repository.dart';
import '../controllers/employee_controller.dart';

/// Dependency binding for the Employees module.
class EmployeeBinding extends Bindings {
  final EmployeeDataRepository? repositoryOverride;
  final EmployeeController? controllerOverride;

  EmployeeBinding({
    this.repositoryOverride,
    this.controllerOverride,
  });

  @override
  void dependencies() {
    final shared = Get.isRegistered<SharedFirestoreStreams>()
        ? SharedFirestoreStreams.to
        : null;

    if (!Get.isRegistered<EmployeeDataRepository>()) {
      Get.lazyPut<EmployeeDataRepository>(
        () =>
            repositoryOverride ?? EmployeeDataRepository(sharedStreams: shared),
        fenix: false,
      );
    }

    if (!Get.isRegistered<EmployeeController>()) {
      Get.put<EmployeeController>(
        controllerOverride ??
            EmployeeController(
              repository: Get.find<EmployeeDataRepository>(),
              sharedStreams: shared,
            ),
        permanent: false,
      );
    }
  }

  static void dispose() {
    if (Get.isRegistered<EmployeeController>()) {
      Get.delete<EmployeeController>(force: true);
    }
    if (Get.isRegistered<EmployeeDataRepository>()) {
      Get.delete<EmployeeDataRepository>(force: true);
    }
  }
}
