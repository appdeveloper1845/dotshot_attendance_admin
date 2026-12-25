// Web implementation for Browser Notification API & Tab Visibility
// ignore_for_file: avoid_web_libraries_in_flutter, deprecated_member_use
import 'dart:html' as html;
import 'package:flutter/foundation.dart';

Future<bool> requestBrowserNotificationPermission() async {
  try {
    if (html.Notification.supported) {
      final permission = await html.Notification.requestPermission();
      debugPrint('[ADMIN-NOTIFICATION] Notification permission: $permission');
      return permission == 'granted';
    }
  } catch (e) {
    debugPrint(
      '[ADMIN-NOTIFICATION] Error requesting web notification permission: $e',
    );
  }
  return false;
}

bool isTabHidden() {
  try {
    return html.document.hidden ?? false;
  } catch (_) {
    return false;
  }
}

void showBrowserNotification(
  String title,
  String body, {
  String? targetPage,
  String? icon,
}) {
  try {
    if (!html.Notification.supported) return;
    if (html.Notification.permission != 'granted') return;

    final notif = html.Notification(
      title,
      body: body,
      icon: icon ?? '/favicon.png',
      tag: 'admin_${DateTime.now().millisecondsSinceEpoch}',
    );

    notif.onClick.listen((event) {
      try {
        if (targetPage != null && targetPage.isNotEmpty) {
          final url = Uri.parse(html.window.location.href);
          final newParams = Map<String, String>.from(url.queryParameters);
          newParams['targetPage'] = targetPage;
          final newUrl = url.replace(queryParameters: newParams);
          html.window.history.pushState(null, '', newUrl.toString());
        }
      } catch (_) {}
      notif.close();
    });

    debugPrint('[ADMIN-NOTIFICATION] Desktop notification displayed: "$title"');
  } catch (e) {
    debugPrint('[ADMIN-NOTIFICATION] Error showing browser notification: $e');
  }
}
