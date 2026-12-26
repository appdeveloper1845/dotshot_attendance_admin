import 'package:get/get.dart';
import '../../../data/providers/shared_firestore_streams.dart';
import '../../../data/repositories/attendance_data_repository.dart';
import '../controllers/attendance_controller.dart';
import 'salary_binding.dart';

/// Dependency binding for the Attendance module.
class AttendanceBinding extends Bindings {
  final AttendanceDataRepository? repositoryOverride;
  final AttendanceController? controllerOverride;

  AttendanceBinding({
    this.repositoryOverride,
    this.controllerOverride,
  });

  @override
  void dependencies() {
    final shared = Get.isRegistered<SharedFirestoreStreams>()
        ? SharedFirestoreStreams.to
        : null;

    if (!Get.isRegistered<AttendanceDataRepository>()) {
      Get.lazyPut<AttendanceDataRepository>(
        () => repositoryOverride ??
            AttendanceDataRepository(sharedStreams: shared),
        fenix: false,
      );
    }

    if (!Get.isRegistered<AttendanceController>()) {
      Get.put<AttendanceController>(
        controllerOverride ??
            AttendanceController(
              repository: Get.find<AttendanceDataRepository>(),
              sharedStreams: shared,
            ),
        permanent: false,
      );
    }

    SalaryBinding().dependencies();
  }

  static void dispose() {
    SalaryBinding.dispose();
    if (Get.isRegistered<AttendanceController>()) {
      Get.delete<AttendanceController>(force: true);
    }
    if (Get.isRegistered<AttendanceDataRepository>()) {
      Get.delete<AttendanceDataRepository>(force: true);
    }
  }
}
