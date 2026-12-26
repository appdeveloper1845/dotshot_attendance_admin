import 'package:get/get.dart';
import '../../../data/repositories/settings_data_repository.dart';
import '../controllers/settings_controller.dart';

/// Dependency binding for the Settings module.
class SettingsBinding extends Bindings {
  final SettingsDataRepository? repositoryOverride;
  final SettingsController? controllerOverride;

  SettingsBinding({
    this.repositoryOverride,
    this.controllerOverride,
  });

  @override
  void dependencies() {
    if (!Get.isRegistered<SettingsDataRepository>()) {
      Get.lazyPut<SettingsDataRepository>(
        () => repositoryOverride ?? SettingsDataRepository(),
        fenix: false,
      );
    }
    if (!Get.isRegistered<SettingsController>()) {
      Get.put<SettingsController>(
        controllerOverride ??
            SettingsController(
              repository: Get.find<SettingsDataRepository>(),
            ),
        permanent: false,
      );
    }
  }

  static void dispose() {
    if (Get.isRegistered<SettingsController>()) {
      Get.delete<SettingsController>(force: true);
    }
    if (Get.isRegistered<SettingsDataRepository>()) {
      Get.delete<SettingsDataRepository>(force: true);
    }
  }
}
