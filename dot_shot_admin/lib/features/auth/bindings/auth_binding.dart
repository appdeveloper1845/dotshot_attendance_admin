import 'package:get/get.dart';
import '../../../core/services/auth_service.dart';
import '../controllers/auth_controller.dart';

/// Dependency binding for the Authentication feature.
class AuthBinding extends Bindings {
  final AuthService? authServiceOverride;

  AuthBinding({this.authServiceOverride});

  @override
  void dependencies() {
    if (!Get.isRegistered<AuthController>()) {
      Get.lazyPut<AuthController>(
        () => AuthController(authService: authServiceOverride),
        fenix: false,
      );
    }
  }
}
