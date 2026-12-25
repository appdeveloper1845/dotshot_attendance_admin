import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

/// Handles notification permissions for Android 13+ and iOS
class NotificationPermissionHandler {
  static final NotificationPermissionHandler _instance =
      NotificationPermissionHandler._internal();

  factory NotificationPermissionHandler() => _instance;

  NotificationPermissionHandler._internal();

  final FlutterLocalNotificationsPlugin _localNotifications =
      FlutterLocalNotificationsPlugin();

  /// Request all necessary notification permissions
  Future<bool> requestAllPermissions() async {
    try {
      // 1. Request Firebase Messaging permissions (iOS mainly)
      final fcmPermission = await _requestFCMPermission();
      debugPrint('[PERMISSION] FCM Permission: $fcmPermission');

      // 2. Request Android 13+ POST_NOTIFICATIONS permission
      if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
        final androidPermission = await _requestAndroidNotificationPermission();
        debugPrint('[PERMISSION] Android POST_NOTIFICATIONS: $androidPermission');
        return fcmPermission && androidPermission;
      }

      return fcmPermission;
    } catch (e) {
      debugPrint('[PERMISSION] Error requesting permissions: $e');
      return false;
    }
  }

  /// Request Firebase Cloud Messaging permission
  Future<bool> _requestFCMPermission() async {
    try {
      final messaging = FirebaseMessaging.instance;
      final settings = await messaging.requestPermission(
        alert: true,
        announcement: false,
        badge: true,
        carPlay: false,
        criticalAlert: false,
        provisional: false,
        sound: true,
      );

      return settings.authorizationStatus == AuthorizationStatus.authorized ||
          settings.authorizationStatus == AuthorizationStatus.provisional;
    } catch (e) {
      debugPrint('[PERMISSION] FCM permission error: $e');
      return false;
    }
  }

  /// Request Android 13+ POST_NOTIFICATIONS runtime permission
  Future<bool> _requestAndroidNotificationPermission() async {
    try {
      final androidPlugin = _localNotifications
          .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>();

      if (androidPlugin == null) {
        debugPrint('[PERMISSION] Android plugin not available');
        return false;
      }

      // Check if already granted
      final alreadyGranted = await androidPlugin.areNotificationsEnabled();
      if (alreadyGranted == true) {
        debugPrint('[PERMISSION] Android notifications already enabled');
        return true;
      }

      // Request permission
      final granted = await androidPlugin.requestNotificationsPermission();
      debugPrint('[PERMISSION] Android notification permission granted: $granted');

      return granted ?? false;
    } catch (e) {
      debugPrint('[PERMISSION] Android notification permission error: $e');
      return false;
    }
  }

  /// Check if notifications are currently enabled
  Future<bool> areNotificationsEnabled() async {
    try {
      if (kIsWeb) return true;

      if (defaultTargetPlatform == TargetPlatform.android) {
        final androidPlugin = _localNotifications
            .resolvePlatformSpecificImplementation<
                AndroidFlutterLocalNotificationsPlugin>();
        final enabled = await androidPlugin?.areNotificationsEnabled();
        return enabled ?? false;
      }

      // For iOS
      final messaging = FirebaseMessaging.instance;
      final settings = await messaging.getNotificationSettings();
      return settings.authorizationStatus == AuthorizationStatus.authorized;
    } catch (e) {
      debugPrint('[PERMISSION] Error checking notification status: $e');
      return false;
    }
  }

  /// Show dialog to user explaining why permissions are needed
  Future<bool> showPermissionDialog(BuildContext context) async {
    return await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        title: const Text('Enable Notifications'),
        content: const Text(
          'This app needs notification permissions to:\n\n'
          '• Receive attendance alerts\n'
          '• Get admin updates\n'
          '• Stay informed about important events\n\n'
          'Please grant notification permission to continue.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Not Now'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(context).pop(true),
            child:  Text('Enable'),
          ),
        ],
      ),
    ) ?? false;
  }
}
