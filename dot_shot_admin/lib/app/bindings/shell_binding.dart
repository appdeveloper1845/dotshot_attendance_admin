import 'package:get/get.dart';
import '../../core/services/notification_service.dart';
import '../../data/providers/shared_firestore_streams.dart';
import '../../features/attendance/bindings/attendance_binding.dart';
import '../../features/auth/controllers/auth_controller.dart';
import '../../features/chat/bindings/chat_binding.dart';
import '../../features/dashboard/bindings/dashboard_binding.dart';
import '../../features/employees/bindings/employee_binding.dart';
import '../../features/eod_reports/bindings/eod_report_binding.dart';
import '../../features/late_arrivals/bindings/late_arrival_binding.dart';
import '../../features/leave_requests/bindings/leave_binding.dart';
import '../../features/notifications/bindings/notification_binding.dart';
import '../../features/profile/bindings/profile_binding.dart';
import '../../features/settings/bindings/settings_binding.dart';
import '../../features/shell/controllers/shell_controller.dart';
import '../../features/tasks/bindings/task_binding.dart';

/// Lifecycle container for all authenticated admin shell GetX dependencies.
/// Starts [SharedFirestoreStreams], registers all 12 feature bindings, and
/// disposes every controller, repository, and stream subscription cleanly on logout.
class ShellBinding extends Bindings {
  @override
  void dependencies() {
    if (Get.isRegistered<AuthController>()) {
      Get.delete<AuthController>(force: true);
    }

    if (Get.isRegistered<SharedFirestoreStreams>()) {
      SharedFirestoreStreams.to.start();
    }

    if (!Get.isRegistered<ShellController>()) {
      Get.put<ShellController>(ShellController(), permanent: false);
    }

    DashboardBinding().dependencies();
    EmployeeBinding().dependencies();
    AttendanceBinding().dependencies();
    LeaveBinding().dependencies();
    LateArrivalBinding().dependencies();
    TaskBinding().dependencies();
    EodReportBinding().dependencies();
    ChatBinding().dependencies();
    NotificationBinding().dependencies();
    SettingsBinding().dependencies();
    ProfileBinding().dependencies();

    AdminNotificationService().init();
  }

  /// Disposes all session-scoped dependencies cleanly on logout.
  static void disposeSession() {
    if (Get.isRegistered<SharedFirestoreStreams>()) {
      SharedFirestoreStreams.to.stop();
    }
    DashboardBinding.dispose();
    EmployeeBinding.dispose();
    AttendanceBinding.dispose();
    LeaveBinding.dispose();
    LateArrivalBinding.dispose();
    TaskBinding.dispose();
    EodReportBinding.dispose();
    ChatBinding.dispose();
    NotificationBinding.dispose();
    SettingsBinding.dispose();
    ProfileBinding.dispose();

    if (Get.isRegistered<ShellController>()) {
      Get.delete<ShellController>(force: true);
    }
  }
}
