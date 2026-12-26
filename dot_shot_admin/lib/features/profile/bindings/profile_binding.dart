import 'package:get/get.dart';
import '../../../data/repositories/profile_data_repository.dart';
import '../controllers/profile_controller.dart';

/// Dependency binding for the Profile module.
class ProfileBinding extends Bindings {
  final ProfileDataRepository? repositoryOverride;
  final ProfileController? controllerOverride;

  ProfileBinding({
    this.repositoryOverride,
    this.controllerOverride,
  });

  @override
  void dependencies() {
    if (!Get.isRegistered<ProfileDataRepository>()) {
      Get.lazyPut<ProfileDataRepository>(
        () => repositoryOverride ?? ProfileDataRepository(),
        fenix: false,
      );
    }
    if (!Get.isRegistered<ProfileController>()) {
      Get.put<ProfileController>(
        controllerOverride ??
            ProfileController(
              repository: Get.find<ProfileDataRepository>(),
            ),
        permanent: false,
      );
    }
  }

  static void dispose() {
    if (Get.isRegistered<ProfileController>()) {
      Get.delete<ProfileController>(force: true);
    }
    if (Get.isRegistered<ProfileDataRepository>()) {
      Get.delete<ProfileDataRepository>(force: true);
    }
  }
}
