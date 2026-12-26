import 'package:get/get.dart';
import '../../../data/repositories/salary_data_repository.dart';
import '../controllers/attendance_controller.dart';
import '../controllers/salary_controller.dart';

/// Dependency binding for the Monthly Salary Calculator inside Attendance.
class SalaryBinding extends Bindings {
  final SalaryDataRepository? repositoryOverride;
  final SalaryController? controllerOverride;

  SalaryBinding({
    this.repositoryOverride,
    this.controllerOverride,
  });

  @override
  void dependencies() {
    if (!Get.isRegistered<SalaryDataRepository>()) {
      Get.lazyPut<SalaryDataRepository>(
        () => repositoryOverride ?? SalaryDataRepository(),
        fenix: false,
      );
    }

    if (!Get.isRegistered<SalaryController>()) {
      Get.put<SalaryController>(
        controllerOverride ??
            SalaryController(
              repository: Get.find<SalaryDataRepository>(),
              attendanceController: Get.isRegistered<AttendanceController>()
                  ? AttendanceController.to
                  : null,
            ),
        permanent: false,
      );
    }
  }

  static void dispose() {
    if (Get.isRegistered<SalaryController>()) {
      Get.delete<SalaryController>(force: true);
    }
    if (Get.isRegistered<SalaryDataRepository>()) {
      Get.delete<SalaryDataRepository>(force: true);
    }
  }
}
