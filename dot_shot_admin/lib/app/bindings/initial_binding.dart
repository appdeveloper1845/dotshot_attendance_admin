import 'package:get/get.dart';
import '../../core/services/auth_service.dart';
import '../../core/services/firestore_service.dart';
import '../../core/services/logger_service.dart';
import '../../core/services/push_dispatch_service.dart';
import '../../data/providers/shared_firestore_streams.dart';
import '../theme/theme_controller.dart';

/// Registers permanent core services and controllers once at application startup.
class InitialBinding extends Bindings {
  final AuthService? authServiceOverride;
  final ThemeController? themeControllerOverride;

  InitialBinding({
    this.authServiceOverride,
    this.themeControllerOverride,
  });

  @override
  void dependencies() {
    if (!Get.isRegistered<LoggerService>()) {
      Get.put<LoggerService>(LoggerService.instance, permanent: true);
    }

    if (!Get.isRegistered<ThemeController>()) {
      Get.put<ThemeController>(
        themeControllerOverride ?? ThemeController(),
        permanent: true,
      );
    }

    if (!Get.isRegistered<PushDispatchService>()) {
      Get.put<PushDispatchService>(PushDispatchService(), permanent: true);
    }

    if (!Get.isRegistered<FirestoreService>()) {
      Get.put<FirestoreService>(FirestoreService(), permanent: true);
    }

    if (!Get.isRegistered<SharedFirestoreStreams>()) {
      Get.put<SharedFirestoreStreams>(SharedFirestoreStreams(), permanent: true);
    }

    if (!Get.isRegistered<AuthService>()) {
      Get.put<AuthService>(
        authServiceOverride ?? AuthService(),
        permanent: true,
      );
    }
  }
}
