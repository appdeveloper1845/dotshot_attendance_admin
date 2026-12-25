// Stub implementation for non-web platforms (Android, Windows, macOS, Linux)

Future<bool> requestBrowserNotificationPermission() async => true;

bool isTabHidden() => false;

void showBrowserNotification(
  String title,
  String body, {
  String? targetPage,
  String? icon,
}) {}
