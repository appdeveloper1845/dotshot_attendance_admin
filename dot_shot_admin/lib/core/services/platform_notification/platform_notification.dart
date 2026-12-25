import 'platform_notification_stub.dart'
    if (dart.library.html) 'platform_notification_web.dart' as platform_impl;

Future<bool> requestBrowserNotificationPermission() =>
    platform_impl.requestBrowserNotificationPermission();

bool isTabHidden() => platform_impl.isTabHidden();

void showBrowserNotification(
  String title,
  String body, {
  String? targetPage,
  String? icon,
}) => platform_impl.showBrowserNotification(
  title,
  body,
  targetPage: targetPage,
  icon: icon,
);
