import 'dart:async';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import '../../../app/routes/app_routes.dart';
import '../../../core/services/notification_service.dart';
import '../../../features/chat/controllers/chat_controller.dart';
import '../../../models/app_notification.dart';

/// Dedicated GetX controller coordinating shell navigation, history stack,
/// page metadata, notification deep-link routing, and foreground toast overlay.
class ShellController extends GetxController {
  final Stream<AppNotification>? _toastStreamOverride;
  final void Function(String routeName)? onOpenModalRoute;
  final DateTime Function() _nowProvider;

  ShellController({
    Stream<AppNotification>? toastStream,
    this.onOpenModalRoute,
    DateTime Function()? nowProvider,
  })  : _toastStreamOverride = toastStream,
        _nowProvider = nowProvider ?? DateTime.now;

  static ShellController get to => Get.find<ShellController>();

  final RxInt selectedIndex = 0.obs;
  final RxList<int> navigationHistory = <int>[].obs;
  final Rxn<AppNotification> activeToast = Rxn<AppNotification>();

  StreamSubscription<AppNotification>? _toastSub;

  @override
  void onInit() {
    super.onInit();
    final stream = _toastStreamOverride ??
        AdminNotificationService().onForegroundNotification;
    _toastSub = stream.listen((notification) {
      activeToast.value = notification;
    });

    if (_toastStreamOverride == null) {
      AdminNotificationService().onNotificationTapped = routeNotification;
    }
  }

  String get currentRoute => AppRoutes.forIndex(selectedIndex.value);

  bool get canPopToPrevious =>
      selectedIndex.value != 0 || navigationHistory.isNotEmpty;

  bool get shouldShowBackButton {
    final idx = selectedIndex.value;
    if (idx == 7) return true;
    return navigationHistory.isNotEmpty &&
        !(idx == 0 || idx == 1 || idx == 2 || idx == 4 || idx == 9);
  }

  String get pageTitle {
    switch (selectedIndex.value) {
      case 0:
        return 'Dashboard';
      case 1:
        return 'Employees';
      case 2:
        return 'Attendance';
      case 3:
        return 'Leave Requests';
      case 4:
        return 'Tasks';
      case 5:
        return 'EOD Reports';
      case 6:
        return 'Messages';
      case 7:
        return 'Notifications';
      case 8:
        return 'Settings';
      case 9:
        return 'Profile';
      case 10:
        return 'Late Arrivals';
      default:
        return 'Dashboard';
    }
  }

  String get pageSubtitle {
    switch (selectedIndex.value) {
      case 0:
        return 'Attendance overview and team activity for today';
      case 1:
        return 'Manage employee profiles, face registration and status';
      case 2:
        return 'Team monthly attendance records and calendar summary';
      case 3:
        return 'Review, approve and manage team leave applications';
      case 4:
        return 'Track deliverables and employee project assignments';
      case 5:
        return 'Daily end-of-day submissions and developer progress logs';
      case 6:
        return 'Direct employee messaging, attendance support and instant updates';
      case 7:
        return 'Attendance, leave, task and system alerts';
      case 8:
        return 'General system configuration, appearance and rules';
      case 9:
        return 'Administrator credentials, employment details and profile management';
      case 10:
        return 'Review, approve and respond to employee late-arrival messages';
      default:
        return '';
    }
  }

  String get mobileSubtitle {
    switch (selectedIndex.value) {
      case 0:
        return 'Overview & Real-time Stats';
      case 1:
        return 'Directory & Face ID';
      case 2:
        return '${DateFormat('MMMM yyyy').format(_nowProvider())} Records';
      case 3:
        return 'Team Applications';
      case 4:
        return 'Sprint Deliverables';
      case 5:
        return 'Daily Submissions';
      case 6:
        return 'Staff Direct Chat';
      case 7:
        return 'System & Alerts';
      case 8:
        return 'System Configuration';
      case 9:
        return 'Administrator Account';
      case 10:
        return 'Late Arrival Messages';
      default:
        return 'DOTSHOT Admin';
    }
  }

  void selectIndex(int index) {
    final target = index.clamp(0, 10);
    if (target == 6) {
      openRoute(AppRoutes.chat);
      return;
    }
    if (selectedIndex.value != target) {
      navigationHistory.add(selectedIndex.value);
      selectedIndex.value = target;
    }
  }

  void openRoute(String routeName) {
    final opener = onOpenModalRoute;
    if (opener != null) {
      opener(routeName);
      return;
    }
    Get.toNamed(routeName);
  }

  void openSectionFromProfile(int index) {
    switch (index) {
      case 3:
        openRoute(AppRoutes.leaves);
        break;
      case 10:
        openRoute(AppRoutes.lateArrivals);
        break;
      case 5:
        openRoute(AppRoutes.eodReports);
        break;
      case 6:
        openRoute(AppRoutes.chat);
        break;
      case 7:
        openRoute(AppRoutes.notifications);
        break;
      case 8:
        openRoute(AppRoutes.settings);
        break;
      default:
        selectIndex(index);
    }
  }

  void handleBack() {
    if (navigationHistory.isNotEmpty) {
      selectedIndex.value = navigationHistory.removeLast();
    } else if (selectedIndex.value != 0) {
      selectedIndex.value = 0;
    }
  }

  void routeNotification(String targetPage, Map<String, dynamic> data) {
    final page = targetPage.toLowerCase();
    int targetIndex = 7;
    if (page.contains('late_arrival') ||
        page.contains('late-arrival') ||
        page.contains('late arrival')) {
      targetIndex = 10;
    } else if (page.contains('attend') ||
        page.contains('check') ||
        page.contains('break')) {
      targetIndex = 2;
    } else if (page.contains('leave')) {
      targetIndex = 3;
    } else if (page.contains('task')) {
      targetIndex = 4;
    } else if (page.contains('eod')) {
      targetIndex = 5;
    } else if (page.contains('chat') || page.contains('message')) {
      final convId = (data['conversationId'] ??
              data['chatId'] ??
              data['senderId'] ??
              data['employeeUid'] ??
              data['userId'])
          ?.toString()
          .trim();
      if (convId != null &&
          convId.isNotEmpty &&
          Get.isRegistered<ChatController>()) {
        ChatController.to.selectConversation(convId);
      }
      targetIndex = 6;
    } else if (page.contains('employ') ||
        page.contains('user') ||
        page.contains('profile')) {
      targetIndex = 1;
    } else if (page.contains('setting')) {
      targetIndex = 8;
    } else if (page.contains('dashboard')) {
      targetIndex = 0;
    }
    selectIndex(targetIndex);
  }

  void handleToastTap() {
    final toast = activeToast.value;
    if (toast == null) return;
    activeToast.value = null;
    routeNotification(toast.targetPage ?? toast.type, {'id': toast.id});
  }

  void dismissToast() {
    activeToast.value = null;
  }

  @override
  void onClose() {
    _toastSub?.cancel();
    _toastSub = null;
    if (_toastStreamOverride == null) {
      AdminNotificationService().onNotificationTapped = null;
    }
    super.onClose();
  }
}
