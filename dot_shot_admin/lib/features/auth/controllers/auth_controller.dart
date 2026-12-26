import 'package:get/get.dart';
import '../../../core/services/auth_service.dart';

enum AuthView { login, forgotPassword }

/// GetX controller driving the invite-only Authentication UI flows
/// (login and password reset). Public admin self-signup is intentionally absent.
class AuthController extends GetxController {
  final AuthService authService;

  AuthController({AuthService? authService})
      : authService = authService ?? AuthService.to;

  final Rx<AuthView> currentView = AuthView.login.obs;
  final RxBool obscurePassword = true.obs;
  final RxBool isSubmitting = false.obs;
  final RxnString errorMessage = RxnString();
  final RxBool resetEmailSent = false.obs;
  final RxnString resetSentEmail = RxnString();

  void togglePasswordVisibility() {
    obscurePassword.value = !obscurePassword.value;
  }

  void clearError() {
    errorMessage.value = null;
  }

  void showLogin() {
    clearError();
    resetEmailSent.value = false;
    resetSentEmail.value = null;
    currentView.value = AuthView.login;
  }

  void showForgotPassword() {
    clearError();
    resetEmailSent.value = false;
    resetSentEmail.value = null;
    currentView.value = AuthView.forgotPassword;
  }

  /// Signs in an authorized administrator/manager. Prevents duplicate taps.
  Future<bool> submitLogin({
    required String email,
    required String password,
  }) async {
    if (isSubmitting.value) return false;

    isSubmitting.value = true;
    errorMessage.value = null;

    try {
      final success = await authService.login(
        email: email.trim(),
        password: password,
      );
      if (!success) {
        errorMessage.value = authService.errorMessage ??
            'Invalid email or password. Please try again.';
      }
      return success;
    } catch (e) {
      errorMessage.value = e.toString().replaceFirst('Exception: ', '');
      return false;
    } finally {
      isSubmitting.value = false;
    }
  }

  /// Requests a Firebase password-reset email link. Prevents duplicate taps.
  Future<bool> submitPasswordReset({required String email}) async {
    if (isSubmitting.value) return false;

    final normalized = email.trim().toLowerCase();
    isSubmitting.value = true;
    errorMessage.value = null;

    try {
      final sent = await authService.resetPassword(normalized);
      if (sent) {
        resetSentEmail.value = normalized;
        resetEmailSent.value = true;
      }
      return sent;
    } catch (e) {
      errorMessage.value = e.toString().replaceFirst('Exception: ', '');
      return false;
    } finally {
      isSubmitting.value = false;
    }
  }
}
